import Foundation
import AppKit
import Network
import Security
import CryptoKit

/// Everything the iPod design needs beyond what Spotify's AppleScript offers:
/// liked state, queue and repeat mode (Spotify Web API, logged in once with PKCE, token kept in the Keychain),
/// lyrics (LRCLIB, cached on disk) and a colour taken from the cover. Reads happen on its own queue, never on the main thread.
final class SpotifyLive {
    static let clientID = "330ff45e67234834ba892c32f77180de"   // public identifier, not a secret
    static let port: UInt16 = 43821
    static let redirect = "http://127.0.0.1:43821/callback"
    static let scopes = "user-read-playback-state user-read-currently-playing user-library-read user-library-modify user-modify-playback-state"
    private let kcService = "local.notchbox.spotify.cli"
    private let kcLegacyService = "local.notchbox.spotify"   // made by the app itself in earlier builds

    private let q = DispatchQueue(label: "notchbox.spotify.web", qos: .utility)
    private var access: String?
    private var expires = Date.distantPast
    private var listener: NWListener?
    private var verifier = "", stateTok = ""

    /// Called on the main thread whenever `spx` changes.
    var onChange: (([String: Any]) -> Void)?

    // ---- published state (touch only on `q`; `spx` is rebuilt from these) ----
    private(set) var spx: [String: Any] = ["connected": false]
    private var uri = ""
    private var liked = false
    private var shuffle = false
    private var repeatState = "off"
    private var queue: [[String: String]] = []
    private var lyricsState = "loading"            // loading | ok | none
    private var lyricsObj: [String: Any]? = nil
    private var plate = "#2a2d33", acc = "#9aa0aa"
    private var tint: [String: Any] = [:]   // iPod body colour picked from the cover: {key:"silver"|"black"} or {b1,b2,b3}
    private var gen = 0
    private var lastPoll = Date.distantPast
    private var lastPush = Date.distantPast

    init() {
        spx = ["connected": kcGet() != nil]
    }
    var connected: Bool { kcGet() != nil }

    // MARK: - Track changes and polling

    func trackChanged(uri u: String, name: String, artist: String, album: String, dur: Double, art: String) {
        q.async {
            guard u != self.uri, !u.isEmpty else { return }
            self.uri = u; self.gen += 1
            let g = self.gen
            self.liked = false; self.queue = []; self.lyricsObj = nil; self.lyricsState = "loading"
            self.publish()
            // Lyrics and colour need no login.
            let ly = self.fetchLyrics(uri: u, name: name, artist: artist, album: album, dur: dur)
            if g == self.gen { self.lyricsObj = ly; self.lyricsState = ly == nil ? "none" : "ok"; self.publish() }
            if let p = self.palette(art), g == self.gen { self.plate = p.0; self.acc = p.1; self.tint = p.2; self.publish() }
            if self.connected {
                self.pollLiked(u, g)
                self.pollPlayback(g)
            }
        }
    }

    /// Called about once a second while the notch is open; does real work every few seconds.
    func tick() {
        q.async {
            let now = Date()
            if self.connected, !self.uri.isEmpty, now.timeIntervalSince(self.lastPoll) > 6 {
                self.lastPoll = now
                self.pollPlayback(self.gen)
            } else if now.timeIntervalSince(self.lastPush) > 10 {
                self.publish()      // refresh the page in case it loaded after the last push
            }
        }
    }

    private func pollLiked(_ u: String, _ g: Int) {
        let (c, j) = api("GET", "/me/library/contains?uris=" + enc(u))
        if c == 200, let a = j as? [Bool], g == gen { liked = a.first ?? false; publish() }
    }
    private func pollPlayback(_ g: Int) {
        let (c, j) = api("GET", "/me/player")
        if c == 200, let d = j as? [String: Any], g == gen {
            shuffle = d["shuffle_state"] as? Bool ?? shuffle
            repeatState = d["repeat_state"] as? String ?? repeatState
        }
        let (c2, j2) = api("GET", "/me/player/queue")
        if c2 == 200, let d = j2 as? [String: Any], let items = d["queue"] as? [[String: Any]], g == gen {
            queue = items.prefix(8).map { it in
                let artists = (it["artists"] as? [[String: Any]])?.compactMap { $0["name"] as? String }.joined(separator: ", ") ?? ""
                let imgs = ((it["album"] as? [String: Any])?["images"] as? [[String: Any]]) ?? []
                let img = (imgs.last?["url"] as? String) ?? ""
                return ["t": it["name"] as? String ?? "", "a": artists, "img": img]
            }
        }
        publish()
    }

    private func publish() {
        var d: [String: Any] = ["connected": connected, "uri": uri, "liked": liked, "shuffle": shuffle,
                                "repeat": repeatState, "queue": queue, "plate": plate, "acc": acc, "tint": tint, "lyricsState": lyricsState]
        if let l = lyricsObj { d["lyrics"] = l }
        spx = d; lastPush = Date()
        DispatchQueue.main.async { self.onChange?(d) }
    }

    // MARK: - Commands from the page

    /// Returns true if the command was one of ours.
    func handle(_ cmd: String) -> Bool {
        switch cmd {
        case "spconnect": connect(); return true
        case "spdisconnect": disconnect(); return true
        case "like", "unlike":
            q.async {
                guard !self.uri.isEmpty, self.connected else { return }
                let (c, _) = self.api(cmd == "like" ? "PUT" : "DELETE", "/me/library?uris=" + self.enc(self.uri))
                if c == 200 { self.liked = (cmd == "like") }
                self.publish()
            }
            return true
        default:
            if cmd.hasPrefix("repeat:") {
                let s = String(cmd.dropFirst(7))
                q.async {
                    guard self.connected, ["off", "context", "track"].contains(s) else { return }
                    let (c, _) = self.api("PUT", "/me/player/repeat?state=" + s)
                    if c == 200 || c == 204 { self.repeatState = s } else { self.pollPlayback(self.gen) }   // e.g. Spotify locks repeat in some contexts: the page snaps back
                    self.publish()
                }
                return true
            }
            if cmd.hasPrefix("shuffle:") {
                q.async { self.shuffle = cmd.hasSuffix("1"); self.publish() }
                return false    // Sensors flips the real switch through AppleScript
            }
            return false
        }
    }

    // MARK: - Login (PKCE, loopback redirect)

    func connect() {
        q.async {
            self.listener?.cancel()
            self.verifier = self.randomURLSafe(64); self.stateTok = self.randomURLSafe(12)
            let challenge = Data(SHA256.hash(data: Data(self.verifier.utf8))).base64URL
            do {
                let params = NWParameters.tcp
                params.requiredLocalEndpoint = NWEndpoint.hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: Self.port)!)
                let l = try NWListener(using: params)
                l.newConnectionHandler = { [weak self] c in self?.serve(c) }
                l.start(queue: self.q)
                self.listener = l
            } catch { return }
            var c = URLComponents(string: "https://accounts.spotify.com/authorize")!
            c.queryItems = [URLQueryItem(name: "client_id", value: Self.clientID), URLQueryItem(name: "response_type", value: "code"),
                            URLQueryItem(name: "redirect_uri", value: Self.redirect), URLQueryItem(name: "code_challenge_method", value: "S256"),
                            URLQueryItem(name: "code_challenge", value: challenge), URLQueryItem(name: "state", value: self.stateTok),
                            URLQueryItem(name: "scope", value: Self.scopes)]
            if let u = c.url { DispatchQueue.main.async { NSWorkspace.shared.open(u) } }
            self.q.asyncAfter(deadline: .now() + 180) { [weak self] in self?.listener?.cancel(); self?.listener = nil }   // give up if nobody approves
        }
    }

    func disconnect() {
        q.async {
            self.kcSet(nil); self.access = nil; self.expires = .distantPast
            self.liked = false; self.queue = []; self.repeatState = "off"
            self.publish()
        }
    }

    private func serve(_ c: NWConnection) {
        c.start(queue: q)
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self = self, let data = data, let req = String(data: data, encoding: .utf8) else { c.cancel(); return }
            let line = req.components(separatedBy: "\r\n").first ?? ""
            let parts = line.split(separator: " ")
            var ok = false
            if parts.count >= 2, let u = URLComponents(string: "http://127.0.0.1" + parts[1]), u.path == "/callback" {
                let items = Dictionary(uniqueKeysWithValues: (u.queryItems ?? []).compactMap { i in i.value.map { (i.name, $0) } })
                if let code = items["code"], items["state"] == self.stateTok { ok = self.exchange(code) }
            }
            let body = ok ? "NotchBox is connected to Spotify. You can close this tab." : "Spotify login did not complete. Close this tab and try again from NotchBox settings."
            let resp = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nConnection: close\r\n\r\n<html><body style=\"font:16px -apple-system;padding:40px\">\(body)</body></html>"
            c.send(content: Data(resp.utf8), completion: .contentProcessed { _ in c.cancel() })
            if ok {
                self.listener?.cancel(); self.listener = nil
                self.publish()
                if !self.uri.isEmpty { let g = self.gen; self.pollLiked(self.uri, g); self.pollPlayback(g) }
            }
        }
    }

    private func exchange(_ code: String) -> Bool {
        let body = form(["grant_type": "authorization_code", "code": code, "redirect_uri": Self.redirect,
                         "client_id": Self.clientID, "code_verifier": verifier])
        let (c, d) = http("POST", "https://accounts.spotify.com/api/token", body: body, ctype: "application/x-www-form-urlencoded")
        guard c == 200, let d = d, let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let at = j["access_token"] as? String, let rt = j["refresh_token"] as? String else { return false }
        access = at; expires = Date().addingTimeInterval((j["expires_in"] as? Double) ?? 3600)
        kcSet(rt)
        return true
    }

    private func token() -> String? {
        if let a = access, expires > Date().addingTimeInterval(30) { return a }
        guard let rt = kcGet() else { return nil }
        let body = form(["grant_type": "refresh_token", "refresh_token": rt, "client_id": Self.clientID])
        let (c, d) = http("POST", "https://accounts.spotify.com/api/token", body: body, ctype: "application/x-www-form-urlencoded")
        if c == 400 || c == 401 { kcSet(nil); return nil }          // revoked: ask for a new login
        guard c == 200, let d = d, let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let at = j["access_token"] as? String else { return nil }
        access = at; expires = Date().addingTimeInterval((j["expires_in"] as? Double) ?? 3600)
        if let nr = j["refresh_token"] as? String { kcSet(nr) }
        return at
    }

    // MARK: - Lyrics (LRCLIB) and cover colour

    private func fetchLyrics(uri: String, name: String, artist: String, album: String, dur: Double) -> [String: Any]? {
        let dir = (NSString(string: "~/Library/Application Support/NotchBox/lyrics").expandingTildeInPath)
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let file = dir + "/" + uri.replacingOccurrences(of: ":", with: "_") + ".json"
        if let d = FileManager.default.contents(atPath: file), let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            return (j["none"] as? Bool) == true ? nil : j
        }
        var rec: [String: Any]? = nil
        var net = false
        func get(_ path: String, _ items: [URLQueryItem]) -> Any? {
            var c = URLComponents(string: "https://lrclib.net/api/" + path)!
            c.queryItems = items
            guard let u = c.url else { return nil }
            let (code, d) = http("GET", u.absoluteString)
            if code == 200 || code == 404 { net = true }
            guard code == 200, let d = d else { return nil }
            return try? JSONSerialization.jsonObject(with: d)
        }
        var hit = get("get", [URLQueryItem(name: "track_name", value: name), URLQueryItem(name: "artist_name", value: artist),
                              URLQueryItem(name: "album_name", value: album), URLQueryItem(name: "duration", value: String(Int(dur.rounded())))]) as? [String: Any]
        if hit == nil {
            if let arr = get("search", [URLQueryItem(name: "track_name", value: name), URLQueryItem(name: "artist_name", value: artist)]) as? [[String: Any]] {
                let withText = arr.filter { (($0["syncedLyrics"] as? String) ?? "").isEmpty == false || (($0["plainLyrics"] as? String) ?? "").isEmpty == false }
                hit = withText.min(by: { abs((($0["duration"] as? Double) ?? 1e9) - dur) < abs((($1["duration"] as? Double) ?? 1e9) - dur) })
                if let h = hit, abs(((h["duration"] as? Double) ?? 1e9) - dur) > 12 { hit = nil }   // a different version of the song: lines would drift
            }
        }
        if let h = hit {
            if let s = h["syncedLyrics"] as? String, !s.isEmpty {
                let lines = parseLRC(s)
                if !lines.isEmpty { rec = ["synced": true, "lines": lines] }
            }
            if rec == nil, let p = h["plainLyrics"] as? String, !p.isEmpty {
                let lines = p.components(separatedBy: "\n").map { ["t": 0.0, "s": $0] as [String: Any] }
                rec = ["synced": false, "lines": lines]
            }
        }
        if let r = rec, let d = try? JSONSerialization.data(withJSONObject: r) { FileManager.default.createFile(atPath: file, contents: d) }
        else if net, let d = try? JSONSerialization.data(withJSONObject: ["none": true]) { FileManager.default.createFile(atPath: file, contents: d) }   // remember "nothing found", but not network failures
        return rec
    }

    private func parseLRC(_ s: String) -> [[String: Any]] {
        guard let re = try? NSRegularExpression(pattern: "\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]") else { return [] }
        var out: [[String: Any]] = []
        for raw in s.components(separatedBy: "\n") {
            let ns = raw as NSString
            let ms = re.matches(in: raw, range: NSRange(location: 0, length: ns.length))
            guard let last = ms.last else { continue }
            let text = ns.substring(from: last.range.location + last.range.length).trimmingCharacters(in: .whitespaces)
            for m in ms {
                let mm = Double(ns.substring(with: m.range(at: 1))) ?? 0, ss = Double(ns.substring(with: m.range(at: 2))) ?? 0
                out.append(["t": mm * 60 + ss, "s": text])
            }
        }
        return out.sorted { ($0["t"] as! Double) < ($1["t"] as! Double) }
    }

    /// Average colour round the edge of the cover, used as the plate behind it, plus a lighter accent.
    private func palette(_ url: String) -> (String, String, [String: Any])? {
        guard !url.isEmpty else { return nil }
        let (c, d) = http("GET", url)
        guard c == 200, let d = d, let img = NSImage(data: d), let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let w = 32, h = 32
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ok: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h)); return true
        }
        guard ok else { return nil }
        var r = 0, g = 0, b = 0, n = 0
        for y in 0..<h { for x in 0..<w where x < 2 || x >= w - 2 || y < 2 || y >= h - 2 {
            let i = (y * w + x) * 4; r += Int(px[i]); g += Int(px[i + 1]); b += Int(px[i + 2]); n += 1 } }
        guard n > 0 else { return nil }
        r /= n; g /= n; b /= n
        func hex(_ r: Int, _ g: Int, _ b: Int) -> String { String(format: "#%02x%02x%02x", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b))) }
        let mix = { (v: Int) in v + (255 - v) * 35 / 100 }
        return (hex(r, g, b), hex(mix(r), mix(g), mix(b)), pickTint(cg))
    }

    /// The iPod body colour for a cover: the most vivid hue (24 hue buckets, weighted by saturation squared and mid-tone-ness), clamped to the
    /// range of the real nano colours. Mostly grey, black or white covers give "silver" or "black". Same rules as the colour-match test page (page 1).
    private func pickTint(_ cg: CGImage) -> [String: Any] {
        let s = 64
        var px = [UInt8](repeating: 0, count: s * s * 4)
        let ok: Bool = px.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: s, height: s, bitsPerComponent: 8, bytesPerRow: s * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: s, height: s)); return true
        }
        guard ok else { return [:] }
        let N = 24
        var bw = [Double](repeating: 0, count: N), bh = bw, bs = bw, bl = bw
        var grey = 0, lum = 0.0
        for i in 0..<(s * s) {
            let r = Double(px[i * 4]) / 255, g = Double(px[i * 4 + 1]) / 255, b = Double(px[i * 4 + 2]) / 255
            let mx = max(r, g, b), mn = min(r, g, b), l = (mx + mn) / 2, d = mx - mn
            lum += l
            var h = 0.0, sat = 0.0
            if d > 0 {
                sat = d / (1 - abs(2 * l - 1))
                h = mx == r ? ((g - b) / d).truncatingRemainder(dividingBy: 6) : mx == g ? (b - r) / d + 2 : (r - g) / d + 4
                h *= 60; if h < 0 { h += 360 }
            }
            if sat < 0.18 || l < 0.12 || l > 0.92 { grey += 1; continue }
            let w = sat * sat * (1 - abs(2 * l - 1)), k = min(N - 1, Int(h / 360 * Double(N)))
            bw[k] += w; bh[k] += h * w; bs[k] += sat * w; bl[k] += l * w
        }
        let n = Double(s * s)
        guard let k = bw.indices.max(by: { bw[$0] < bw[$1] }), bw[k] > 0, bw[k] / n >= 0.02, Double(grey) / n <= 0.85 else {
            return ["key": lum / n > 0.55 ? "silver" : "black"]
        }
        let h = bh[k] / bw[k], sat = min(0.9, max(0.55, bs[k] / bw[k] * 1.1)), l = min(0.55, max(0.4, bl[k] / bw[k]))
        func rgb(_ h: Double, _ s: Double, _ l: Double) -> String {
            let a = s * min(l, 1 - l)
            func f(_ n: Double) -> Int { let kk = (n + h / 30).truncatingRemainder(dividingBy: 12); return Int((255 * (l - a * max(-1, min(kk - 3, 9 - kk, 1)))).rounded()) }
            return String(format: "#%02x%02x%02x", f(0), f(8), f(4))
        }
        return ["b1": rgb(h, sat, l * 0.58), "b2": rgb(h, sat, l), "b3": rgb(h, min(1, sat * 1.05), min(0.7, l + 0.16))]
    }

    // MARK: - Plumbing

    private func api(_ m: String, _ path: String) -> (Int, Any?) {
        guard let t = token() else { return (0, nil) }
        let (c, d) = http(m, "https://api.spotify.com/v1" + path, bearer: t)
        var j: Any? = nil
        if let d = d, !d.isEmpty { j = try? JSONSerialization.jsonObject(with: d) }
        return (c, j)
    }
    private func http(_ method: String, _ url: String, body: Data? = nil, ctype: String? = nil, bearer: String? = nil) -> (Int, Data?) {
        guard let u = URL(string: url) else { return (0, nil) }
        var r = URLRequest(url: u, timeoutInterval: 10); r.httpMethod = method
        if let b = body { r.httpBody = b } else if method != "GET" { r.httpBody = Data() }
        if let c = ctype { r.setValue(c, forHTTPHeaderField: "Content-Type") }
        if let t = bearer { r.setValue("Bearer " + t, forHTTPHeaderField: "Authorization") }
        r.setValue("NotchBox/1.0", forHTTPHeaderField: "User-Agent")
        var res: (Int, Data?) = (0, nil)
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: r) { d, resp, _ in res = ((resp as? HTTPURLResponse)?.statusCode ?? 0, d); sem.signal() }.resume()
        sem.wait()
        return res
    }
    private func form(_ d: [String: String]) -> Data {
        var c = URLComponents(); c.queryItems = d.map { URLQueryItem(name: $0.key, value: $0.value) }
        return Data((c.percentEncodedQuery ?? "").utf8)
    }
    private func enc(_ s: String) -> String { s.addingPercentEncoding(withAllowedCharacters: CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")) ?? s }
    private func randomURLSafe(_ n: Int) -> String {
        var b = [UInt8](repeating: 0, count: n); _ = SecRandomCopyBytes(kSecRandomDefault, n, &b)
        return Data(b).base64URL
    }

    // Keychain (the refresh token only), through Apple's /usr/bin/security, as Sensors reads the Claude login. NotchBox is
    // signed without an Apple team ID, so an item the app makes itself is approved per build: every rebuild asks for the
    // Mac password again. Items made by the tool don't. The trade-off: other programs of this user can read it via the tool.
    private let kcLock = NSLock()
    private var kcCache: String??                 // nil = not read yet
    private var kcFind: [String] { ["find-generic-password", "-s", kcService, "-a", "refresh", "-w"] }
    private var kcLegacy: [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: kcLegacyService, kSecAttrAccount as String: "refresh"] }
    private func securityTool(_ args: [String], input: String = "") -> (status: Int32, out: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security"); p.arguments = args
        let inp = Pipe(), out = Pipe(); p.standardInput = inp; p.standardOutput = out; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return (-1, "") }
        inp.fileHandleForWriting.write(Data(input.utf8)); try? inp.fileHandleForWriting.close()
        let d = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return (p.terminationStatus, (String(data: d, encoding: .utf8) ?? "").trimmingCharacters(in: .newlines))
    }
    /// Saves the token and reads it back. It goes in on stdin, so it never shows in the process list.
    private func kcStore(_ v: String) -> Bool {
        let hex = v.utf8.map { String(format: "%02x", $0) }.joined()
        _ = securityTool(["-i"], input: "add-generic-password -U -s \(kcService) -a refresh -X \(hex)\n")
        let r = securityTool(kcFind)
        return r.status == 0 && r.out == v
    }
    private func kcGet() -> String? {
        kcLock.lock(); defer { kcLock.unlock() }
        if let c = kcCache { return c }
        let r = securityTool(kcFind)
        if r.status == 0 { kcCache = .some(r.out); return r.out }
        guard r.status == 44 else { return nil }   // anything but "not found": try again next time
        // One-off move of a login saved by earlier builds (asks for the password one last time).
        var q = kcLegacy; q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        let old = SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? (out as? Data).flatMap { String(data: $0, encoding: .utf8) } : nil
        if let v = old, kcStore(v) { SecItemDelete(kcLegacy as CFDictionary) }   // the old copy goes only once the new one reads back
        kcCache = .some(old)
        return old
    }
    private func kcSet(_ v: String?) {
        kcLock.lock(); defer { kcLock.unlock() }
        kcCache = .some(v)
        if let v = v { _ = kcStore(v); return }
        _ = securityTool(["delete-generic-password", "-s", kcService, "-a", "refresh"])
        SecItemDelete(kcLegacy as CFDictionary)
    }
}

private extension Data {
    var base64URL: String { base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
}
