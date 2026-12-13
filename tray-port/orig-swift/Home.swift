import AppKit
import IOKit.ps
import CoreWLAN
import CoreLocation

// MARK: Spotify (AppleScript; never launches Spotify)

enum Spotify {
    static let id = "com.spotify.client"
    static var running: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }
    private static let script: NSAppleScript? = {
        let s = NSAppleScript(source: """
        if application id "com.spotify.client" is running then
            tell application id "com.spotify.client"
                set d to character id 31
                set out to (player state as string) & d & ((player position * 1000) as integer) & d & sound volume & d & shuffling & d & repeating
                try
                    set t to current track
                    set out to out & d & (name of t) & d & (artist of t) & d & (album of t) & d & (duration of t) & d & (artwork url of t)
                end try
                return out
            end tell
        end if
        return ""
        """)
        var e: NSDictionary?
        s?.compileAndReturnError(&e)
        return s
    }()
    static func state() -> JSON {
        guard running, let script = script else { return ["running": false] }
        var err: NSDictionary?
        let out = script.executeAndReturnError(&err).stringValue ?? ""
        if let err {
            let code = err[NSAppleScript.errorNumber] as? Int ?? 0
            return ["running": true, "permission": code == -1743 ? "denied" : "error", "error": code]
        }
        let f = out.components(separatedBy: "\u{1F}")
        guard f.count >= 5 else { return ["running": !out.isEmpty] }
        var s: JSON = ["running": true, "playing": f[0] == "playing", "state": f[0], "position": (Double(f[1]) ?? 0) / 1000,
                       "volume": Int(f[2]) ?? 0, "shuffling": f[3] == "true", "repeating": f[4] == "true"]
        if f.count >= 10 {
            s["track"] = f[5]; s["artist"] = f[6]; s["album"] = f[7]
            s["duration"] = (Double(f[8]) ?? 0) / 1000; s["artwork"] = f[9]
        }
        return s
    }
    @discardableResult static func send(_ command: String) -> Bool {
        guard running else { return false }
        return Shell.appleScript("tell application id \"com.spotify.client\" to \(command)").1 == nil
    }
}

// MARK: Telemetry, network, VPN, devices, servers, AI usage

final class HomeData {
    let wifi = WiFi()
    private let host = mach_host_self()
    private var lastCPU: host_cpu_load_info?
    private var lastNet: [String: (UInt32, UInt32)] = [:]
    private var lastNetTime: TimeInterval = 0
    private var diskCache: (value: JSON, at: Date)?
    private let vpnMonitor = VPNMonitor()
    private let usageMonitor = UsageMonitor()
    private let q = DispatchQueue(label: "notchbox.home", qos: .utility)

    func system() -> JSON {
        var s: JSON = ["cores": ProcessInfo.processInfo.activeProcessorCount, "battery": battery() ?? NSNull(), "disk": disk()]
        if let c = cpu() { s["cpu"] = c }
        if let m = memory() { s["memUsed"] = m.used; s["memTotal"] = m.total }
        return s
    }
    private func cpu() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count) }
        }
        guard kr == KERN_SUCCESS else { return nil }
        defer { lastCPU = info }
        guard let p = lastCPU else { return nil }
        let user = Double(info.cpu_ticks.0 &- p.cpu_ticks.0), sys = Double(info.cpu_ticks.1 &- p.cpu_ticks.1)
        let idle = Double(info.cpu_ticks.2 &- p.cpu_ticks.2), nice = Double(info.cpu_ticks.3 &- p.cpu_ticks.3)
        let total = user + sys + idle + nice
        return total > 0 ? (user + sys + nice) / total * 100 : nil
    }
    /// Activity Monitor's "Memory Used" = App Memory (internal − purgeable) + Wired + Compressed.
    private func memory() -> (used: UInt64, total: UInt64)? {
        var vm = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let kr = withUnsafeMutablePointer(to: &vm) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { host_statistics64(host, HOST_VM_INFO64, $0, &count) }
        }
        guard kr == KERN_SUCCESS else { return nil }
        var page: vm_size_t = 0
        host_page_size(host, &page)
        let app = max(Int64(vm.internal_page_count) - Int64(vm.purgeable_count), 0)
        let used = (UInt64(app) + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)) * UInt64(page)
        return (used, ProcessInfo.processInfo.physicalMemory)
    }
    private func battery() -> JSON? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for source in list {
            guard let d = IOPSGetPowerSourceDescription(blob, source)?.takeUnretainedValue() as? [String: Any],
                  (d[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType else { continue }
            let cur = d[kIOPSCurrentCapacityKey] as? Int ?? 0, maxCap = d[kIOPSMaxCapacityKey] as? Int ?? 100
            let charging = d[kIOPSIsChargingKey] as? Bool ?? false
            let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let minutes = (charging ? d[kIOPSTimeToFullChargeKey] : d[kIOPSTimeToEmptyKey]) as? Int ?? -1
            let pct = maxCap > 0 ? Int((Double(cur) / Double(maxCap) * 100).rounded()) : cur
            return ["pct": pct, "charging": charging, "onAC": onAC, "minutes": minutes]
        }
        return nil
    }
    /// Both "used" definitions travel to the UI; storageUsed in config picks the headline one.
    private func disk() -> JSON {
        if let c = diskCache, Date().timeIntervalSince(c.at) < 10 { return c.value }
        let url = URL(fileURLWithPath: "/System/Volumes/Data")
        guard let r = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey]) else { return [:] }
        let total = Int64(r.volumeTotalCapacity ?? 0), free = Int64(r.volumeAvailableCapacity ?? 0)
        let available = r.volumeAvailableCapacityForImportantUsage ?? free
        let v: JSON = ["total": total, "free": free, "available": available, "purgeable": max(0, available - free), "definition": cfg.storageUsed]
        diskCache = (v, Date())
        return v
    }
    /// Bytes per second across en* interfaces (32-bit counters, so deltas use wrapping subtraction).
    func network() -> JSON {
        var out = wifi.current()
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return out }
        defer { freeifaddrs(ifap) }
        let now = ProcessInfo.processInfo.systemUptime
        var current: [String: (UInt32, UInt32)] = [:]
        var down: UInt64 = 0, up: UInt64 = 0
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let p = ptr {
            ptr = p.pointee.ifa_next
            guard let addr = p.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK), let data = p.pointee.ifa_data else { continue }
            let name = String(cString: p.pointee.ifa_name)
            guard name.hasPrefix("en") else { continue }
            let d = data.assumingMemoryBound(to: if_data.self).pointee
            current[name] = (d.ifi_ibytes, d.ifi_obytes)
            if let last = lastNet[name] { down += UInt64(d.ifi_ibytes &- last.0); up += UInt64(d.ifi_obytes &- last.1) }
        }
        let dt = lastNetTime > 0 ? now - lastNetTime : 0
        lastNet = current
        lastNetTime = now
        out["down"] = dt > 0 ? Double(down) / dt : 0
        out["up"] = dt > 0 ? Double(up) / dt : 0
        return out
    }
    func vpn(_ done: @escaping (JSON) -> Void) { vpnMonitor.status(done) }
    func vpnToggle(connect: Bool, done: @escaping Reply) { vpnMonitor.toggle(connect: connect) { r in DispatchQueue.main.async { done(r) } } }
    func usage(_ done: @escaping (JSON) -> Void) { q.async { let u = self.usageMonitor.snapshot(); DispatchQueue.main.async { done(u) } } }
    func devices(_ done: @escaping ([JSON]) -> Void) { q.async { let d = Devices.list(); DispatchQueue.main.async { done(d) } } }
    func servers(_ done: @escaping ([JSON]) -> Void) { q.async { let s = DevServers.scan(); DispatchQueue.main.async { done(s) } } }
}

/// The SSID needs Location permission on macOS 14+.
final class WiFi: NSObject, CLLocationManagerDelegate {
    private let lm = CLLocationManager()
    override init() { super.init(); lm.delegate = self }
    private var authorized: Bool { let s = lm.authorizationStatus; return s != .notDetermined && s != .denied && s != .restricted }
    func request() { lm.requestWhenInUseAuthorization(); lm.startUpdatingLocation() }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) { if authorized { manager.stopUpdatingLocation() } }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) { manager.stopUpdatingLocation() }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
    func current() -> JSON {
        guard let iface = CWWiFiClient.shared().interface() else { return ["ssidStatus": "nowifi"] }
        guard iface.powerOn() else { return ["ssidStatus": "off"] }
        if !authorized { return ["ssidStatus": lm.authorizationStatus == .notDetermined ? "ask" : "denied"] }
        if let ssid = iface.ssid() { return ["ssid": ssid, "ssidStatus": "ok", "rssi": iface.rssiValue()] }
        return ["ssidStatus": "disconnected"]
    }
}

final class VPNMonitor {
    private var busy = false
    private var last: JSON = ["connected": false, "controlEnabled": false]
    private var place: (text: String?, at: Date, connected: Bool)?
    private var service: String?
    private let q = DispatchQueue(label: "notchbox.vpn", qos: .utility)

    func status(_ done: @escaping (JSON) -> Void) {
        if busy { return done(last) }
        busy = true
        let previous = place
        q.async {
            var connected = false, method = "scutil", found: String?
            for line in Shell.run("/usr/sbin/scutil", ["--nc", "list"], timeout: 3).out.split(separator: "\n") where line.range(of: "nord", options: .caseInsensitive) != nil {
                let name = line.range(of: "\"[^\"]+\"", options: .regularExpression).map { line[$0].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
                if line.contains("(Connected)") { connected = true; found = name; break }
                if found == nil { found = name }
            }
            if found == nil { method = "utun"; connected = Self.tunnelUp() }
            var p = previous
            if p == nil || p!.connected != connected || Date().timeIntervalSince(p!.at) > 300 { p = (connected ? Self.insights() : nil, Date(), connected) }
            let svc: String? = cfg.vpnServiceName ?? found, loc: String? = p?.text ?? nil
            let v: JSON = ["connected": connected, "service": svc ?? NSNull(), "location": loc ?? NSNull(), "method": method, "controlEnabled": cfg.vpnControlEnabled]
            DispatchQueue.main.async { self.place = p; self.service = cfg.vpnServiceName ?? found; self.last = v; self.busy = false; done(v) }
        }
    }
    static func tunnelUp() -> Bool {
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return false }
        defer { freeifaddrs(ifap) }
        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let p = ptr {
            ptr = p.pointee.ifa_next
            if String(cString: p.pointee.ifa_name).hasPrefix("utun"), p.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_INET) { return true }
        }
        return false
    }
    /// NordVPN's public endpoint: {"city","country","protected",...} for the current exit IP.
    static func insights() -> String? {
        var req = URLRequest(url: URL(string: "https://api.nordvpn.com/v1/helpers/ips/insights")!)
        req.timeoutInterval = 5
        let sem = DispatchSemaphore(value: 0)
        var text: String?
        URLSession.shared.dataTask(with: req) { data, _, _ in
            defer { sem.signal() }
            guard let data, let o = (try? JSONSerialization.jsonObject(with: data)) as? JSON else { return }
            let parts = [o["city"] as? String, o["country"] as? String].compactMap { $0 }
            if !parts.isEmpty { text = parts.joined(separator: ", ") }
        }.resume()
        _ = sem.wait(timeout: .now() + 6)
        return text
    }
    func toggle(connect: Bool, done: @escaping Reply) {
        guard cfg.vpnControlEnabled else { return done(["ok": false, "message": "VPN control is off. Run the test in the README, then set vpnControlEnabled."] as JSON) }
        guard let name = service else { return done(["ok": false, "message": "No NordVPN service in scutil --nc list"] as JSON) }
        q.async {
            let r = Shell.run("/usr/sbin/scutil", ["--nc", connect ? "start" : "stop", name], timeout: 10)
            DispatchQueue.main.async { self.place = nil }
            done(["ok": r.code == 0, "message": r.code == 0 ? (connect ? "Connecting \(name)…" : "Disconnecting…") : "scutil couldn't \(connect ? "start" : "stop") \(name)"] as JSON)
        }
    }
}

/// Bluetooth devices that report a level, from system_profiler (AirPods give partial readings).
enum Devices {
    static func list() -> [JSON] {
        let out = Shell.run("/usr/sbin/system_profiler", ["SPBluetoothDataType", "-json"], timeout: 15).out
        guard let root = (try? JSONSerialization.jsonObject(with: Data(out.utf8))) as? JSON,
              let controllers = root["SPBluetoothDataType"] as? [JSON] else { return [] }
        var result: [JSON] = []
        for c in controllers {
            for group in c["device_connected"] as? [JSON] ?? [] {
                for (name, value) in group {
                    guard let info = value as? JSON else { continue }
                    func level(_ k: String) -> Int? { (info[k] as? String).flatMap { Int($0.replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces)) } }
                    let l = level("device_batteryLevelLeft"), r = level("device_batteryLevelRight"), cs = level("device_batteryLevelCase"), main = level("device_batteryLevelMain")
                    guard l != nil || r != nil || cs != nil || main != nil else { continue }
                    let minor = (info["device_minorType"] as? String ?? "").lowercased()
                    let kind = (l != nil || r != nil || minor.contains("headphone")) ? "pods" : minor.contains("mouse") ? "mouse" : minor.contains("keyboard") ? "kbd" : "device"
                    if l != nil || r != nil { result.append(["name": name, "kind": kind, "left": l ?? NSNull(), "right": r ?? NSNull(), "case": cs ?? NSNull()]) }
                    else { result.append(["name": name, "kind": kind, "level": main ?? cs ?? 0]) }
                }
            }
        }
        return result
    }
}

/// Listening TCP ports from lsof, matched against your watch list (which is what makes "stopped" possible).
enum DevServers {
    static let ignore: Set<String> = ["ControlCe", "ControlCenter", "rapportd", "sharingd", "AirPlayXPCHelper", "identityservicesd"]
    static func scan() -> [JSON] {
        let out = Shell.run("/usr/sbin/lsof", ["-nP", "-iTCP", "-sTCP:LISTEN", "-F", "pcn"], timeout: 6).out
        var listening: [Int: (pid: Int, cmd: String)] = [:]
        var pid = 0, cmd = ""
        for line in out.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = String(line.dropFirst())
            switch tag {
            case "p": pid = Int(value) ?? 0
            case "c": cmd = value
            case "n": if let port = value.split(separator: ":").last.flatMap({ Int($0) }), listening[port] == nil { listening[port] = (pid, cmd) }
            default: break
            }
        }
        var rows: [JSON] = [], watched = Set<Int>()
        for w in cfg.devServerPorts {
            watched.insert(w.port)
            if let l = listening[w.port] { rows.append(["port": w.port, "label": w.label ?? l.cmd, "command": l.cmd, "pid": l.pid, "project": w.project ?? NSNull(), "state": "listening"]) }
            else { rows.append(["port": w.port, "label": w.label ?? "", "project": w.project ?? NSNull(), "state": "stopped"]) }
        }
        let names = Set(cfg.devServerCommands.map { $0.lowercased() })
        for (port, l) in listening.sorted(by: { $0.key < $1.key }) where !watched.contains(port) && !ignore.contains(l.cmd) && names.contains(l.cmd.lowercased()) {
            rows.append(["port": port, "label": l.cmd, "command": l.cmd, "pid": l.pid, "state": "listening"])
        }
        return rows
    }
}

/// Claude: status-line file → (opt-in) usage endpoint → token totals from logs. Codex: rollout logs.
final class UsageMonitor {
    private var oauthCache: (value: JSON, at: Date)?
    private var backoffUntil = Date.distantPast
    private var tokenCache: [String: (size: Int, tokens: Int)] = [:]

    func snapshot() -> JSON {
        ["threshold": cfg.warnPercent, "claude": claude() ?? NSNull(), "codex": codex() ?? NSNull()]
    }
    private func claude() -> JSON? {
        let line = statusLine()
        let fresh = line.map { Date().timeIntervalSince1970 * 1000 - ($0["updatedAt"] as? Double ?? 0) < 15 * 60_000 } ?? false
        switch cfg.claude {
        case "oauth": return (cfg.allowOAuthEndpoint ? oauth() : nil) ?? line ?? tokensFallback()
        case "auto":
            if fresh, let line { return line }
            return (cfg.allowOAuthEndpoint ? oauth() : nil) ?? line ?? tokensFallback()
        default: return line ?? tokensFallback()
        }
    }
    private func window(_ pct: Double, _ reset: Any?, _ mins: Double) -> JSON { ["pct": pct, "resetsAt": Self.epochMs(reset) ?? NSNull(), "windowMins": mins] }
    private func statusLine() -> JSON? {
        let url = URL(fileURLWithPath: expand(cfg.statusLineFile))
        guard let data = try? Data(contentsOf: url), let o = (try? JSONSerialization.jsonObject(with: data)) as? JSON,
              let rl = o["rate_limits"] as? JSON else { return nil }
        let ts = (o["ts"] as? Double) ?? 0
        var out: JSON = ["source": "statusline", "updatedAt": ts * 1000]
        if let w = rl["five_hour"] as? JSON, let p = w["used_percentage"] as? Double { out["fiveHour"] = window(p, w["resets_at"], 300) }
        if let w = rl["seven_day"] as? JSON, let p = w["used_percentage"] as? Double { out["weekly"] = window(p, w["resets_at"], 10080) }
        return out["fiveHour"] == nil && out["weekly"] == nil ? nil : out
    }
    private func oauth() -> JSON? {
        if let c = oauthCache, Date().timeIntervalSince(c.at) < 300 { return c.value }
        guard Date() > backoffUntil else { return oauthCache?.value }
        // /usr/bin/security asks for Keychain access once; "Always Allow" survives NotchBox rebuilds.
        let raw = Shell.run("/usr/bin/security", ["find-generic-password", "-s", "Claude Code-credentials", "-w"], timeout: 20).out
        guard let creds = (try? JSONSerialization.jsonObject(with: Data(raw.utf8))) as? JSON,
              let token = (creds["claudeAiOauth"] as? JSON)?["accessToken"] as? String else { return oauthCache?.value }
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.timeoutInterval = 8
        let sem = DispatchSemaphore(value: 0)
        var result: JSON?, limited = false
        URLSession.shared.dataTask(with: req) { data, resp, _ in
            defer { sem.signal() }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 429 { limited = true; return }
            guard code == 200, let data, let o = (try? JSONSerialization.jsonObject(with: data)) as? JSON else { return }
            var out: JSON = ["source": "oauth", "updatedAt": Date().timeIntervalSince1970 * 1000]
            if let w = o["five_hour"] as? JSON, let u = w["utilization"] as? Double { out["fiveHour"] = self.window(u, w["resets_at"], 300) }
            if let w = o["seven_day"] as? JSON, let u = w["utilization"] as? Double { out["weekly"] = self.window(u, w["resets_at"], 10080) }
            if out["fiveHour"] != nil || out["weekly"] != nil { result = out }
        }.resume()
        _ = sem.wait(timeout: .now() + 10)
        if limited { backoffUntil = Date().addingTimeInterval(900) }
        if let result { oauthCache = (result, Date()) }
        return result ?? oauthCache?.value
    }
    /// Token totals for the last five hours from Claude Code's local logs (no true percentage).
    private func tokensFallback() -> JSON? {
        let root = URL(fileURLWithPath: expand("~/.claude/projects")), since = Date().addingTimeInterval(-5 * 3600)
        guard let dirs = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return nil }
        var total = 0, newest = Date.distantPast
        for d in dirs {
            for f in (try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? [] where f.pathExtension == "jsonl" {
                guard let v = try? f.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey]), let m = v.contentModificationDate, m > since else { continue }
                newest = max(newest, m)
                let size = v.fileSize ?? 0
                if let c = tokenCache[f.path], c.size == size { total += c.tokens; continue }
                var tokens = 0
                if let text = try? String(contentsOf: f, encoding: .utf8) {
                    for line in text.split(separator: "\n") where line.contains("\"usage\"") {
                        guard let o = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? JSON,
                              let ts = (o["timestamp"] as? String).flatMap(Self.iso), ts > since,
                              let u = (o["message"] as? JSON)?["usage"] as? JSON else { continue }
                        tokens += ["input_tokens", "output_tokens", "cache_creation_input_tokens"].reduce(0) { $0 + ((u[$1] as? Int) ?? 0) }
                    }
                }
                tokenCache[f.path] = (size, tokens)
                total += tokens
            }
        }
        return newest > .distantPast ? ["source": "tokens", "updatedAt": newest.timeIntervalSince1970 * 1000, "tokens5h": total] : nil
    }
    /// Codex: the newest token_count event with rate_limits; windows are told apart by window_minutes.
    private func codex() -> JSON? {
        let base = URL(fileURLWithPath: expand("~/.codex/sessions")), cal = Calendar.current
        var files: [(URL, Date)] = []
        for back in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: -back, to: Date()) else { continue }
            let c = cal.dateComponents([.year, .month, .day], from: day)
            let dir = base.appendingPathComponent(String(format: "%04d/%02d/%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
            for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where f.pathExtension == "jsonl" {
                files.append((f, (try? f.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast))
            }
        }
        for (f, mod) in files.sorted(by: { $0.1 > $1.1 }).prefix(6) {
            guard let tail = Self.tail(f, bytes: 262_144) else { continue }
            for line in tail.split(separator: "\n").reversed() where line.contains("\"rate_limits\"") {
                guard let o = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? JSON,
                      let payload = o["payload"] as? JSON, let rl = payload["rate_limits"] as? JSON else { continue }
                let at = (o["timestamp"] as? String).flatMap(Self.iso) ?? mod
                var out: JSON = ["source": "logs", "updatedAt": at.timeIntervalSince1970 * 1000]
                for key in ["primary", "secondary"] {
                    guard let w = rl[key] as? JSON, let pct = w["used_percent"] as? Double else { continue }
                    let mins = (w["window_minutes"] as? Double) ?? (key == "primary" ? 300 : 10080)
                    var reset: Any? = w["resets_at"]
                    if reset == nil || reset is NSNull, let s = w["resets_in_seconds"] as? Double { reset = at.timeIntervalSince1970 + s }
                    out[mins <= 360 ? "fiveHour" : "weekly"] = window(pct, reset, mins)
                }
                if out["fiveHour"] != nil || out["weekly"] != nil { return out }
            }
        }
        return nil
    }
    static func tail(_ url: URL, bytes: Int) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        let size = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: size > UInt64(bytes) ? size - UInt64(bytes) : 0)
        guard let data = try? h.readToEnd() else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
    static func epochMs(_ v: Any?) -> Double? {
        if let n = v as? Double { return n > 1e12 ? n : n * 1000 }
        if let s = v as? String { return iso(s).map { $0.timeIntervalSince1970 * 1000 } }
        return nil
    }
    static func iso(_ s: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression))
    }
}
