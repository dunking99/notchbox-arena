import WebKit
import AppKit
import IOKit.ps
import Darwin
import CoreWLAN
import CoreLocation
import SystemConfiguration
import ApplicationServices

// Live data for the Home page. Everything here is read-only except the Spotify transport commands.
final class Sensors {
    // ---- CPU: delta of per-core tick counters between two calls ----
    private var lastTicks: [UInt32]?
    private(set) var cpuSplit: (user: Double, system: Double) = (0, 0)   // % of all cores, from the same sample as cpu()
    func cpu() -> Double? {
        var count: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(mach_host_self(), PROCESSOR_CPU_LOAD_INFO, &count, &info, &infoCount) == KERN_SUCCESS, let info = info else { return nil }
        defer { vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: info)), vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)) }
        var ticks = [UInt32]()   // per core: user+nice, system, idle
        for i in 0..<Int(count) {
            let b = i * Int(CPU_STATE_MAX)
            let u = UInt32(info[b + Int(CPU_STATE_USER)]), s = UInt32(info[b + Int(CPU_STATE_SYSTEM)])
            let n = UInt32(info[b + Int(CPU_STATE_NICE)]), idle = UInt32(info[b + Int(CPU_STATE_IDLE)])
            ticks += [u &+ n, s, idle]
        }
        defer { lastTicks = ticks }
        guard let last = lastTicks, last.count == ticks.count else { return nil }
        var du: UInt32 = 0, ds: UInt32 = 0, di: UInt32 = 0
        for i in stride(from: 0, to: ticks.count, by: 3) {
            du &+= ticks[i] &- last[i]; ds &+= ticks[i + 1] &- last[i + 1]; di &+= ticks[i + 2] &- last[i + 2]
        }
        let total = Double(du) + Double(ds) + Double(di)
        guard total > 0 else { return nil }
        cpuSplit = (Double(du) / total * 100, Double(ds) / total * 100)
        return Double(du &+ ds) / total * 100
    }

    // ---- Memory: app + wired + compressed (Activity Monitor's "Memory Used") ----
    func memory() -> (used: Double, total: Double)? {
        var stats = vm_statistics64()
        var size = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &size) }
        }
        guard r == KERN_SUCCESS else { return nil }
        let page = Double(vm_kernel_page_size)
        let pages = Double(stats.internal_page_count) - Double(stats.purgeable_count) + Double(stats.wire_count) + Double(stats.compressor_page_count)
        let gb = 1_073_741_824.0
        return (pages * page / gb, Double(ProcessInfo.processInfo.physicalMemory) / gb)
    }

    /// The three parts of "Memory Used", in GB: app, wired, compressed.
    func memoryParts() -> (app: Double, wired: Double, comp: Double)? {
        var stats = vm_statistics64()
        var size = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let r = withUnsafeMutablePointer(to: &stats) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(size)) { host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &size) }
        }
        guard r == KERN_SUCCESS else { return nil }
        let page = Double(vm_kernel_page_size), gb = 1_073_741_824.0
        let app = max(0, Double(stats.internal_page_count) - Double(stats.purgeable_count))
        return (app * page / gb, Double(stats.wire_count) * page / gb, Double(stats.compressor_page_count) * page / gb)
    }

    // ---- Battery ----
    func battery() -> (pct: Double, charging: Bool)? {
        guard let snap = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snap)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for ps in list {
            guard let d = IOPSGetPowerSourceDescription(snap, ps)?.takeUnretainedValue() as? [String: Any],
                  let cur = d[kIOPSCurrentCapacityKey] as? Double ?? (d[kIOPSCurrentCapacityKey] as? Int).map(Double.init),
                  let mx = d[kIOPSMaxCapacityKey] as? Double ?? (d[kIOPSMaxCapacityKey] as? Int).map(Double.init), mx > 0 else { continue }
            // "Charging" = charger plugged in. kIOPSIsChargingKey lags 4-6 s behind plugging in, but the power-source state flips at once.
            let onAC = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            let charging = onAC || ((d[kIOPSIsChargingKey] as? Bool) ?? false)
            return (cur / mx * 100, charging)
        }
        return nil
    }

    // ---- Storage (GB), boot volume ----
    func disk() -> (free: Double, total: Double)? {
        let u = URL(fileURLWithPath: "/")
        guard let v = try? u.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]),
              let t = v.volumeTotalCapacity, let f = v.volumeAvailableCapacityForImportantUsage else { return nil }
        return (Double(f) / 1e9, Double(t) / 1e9)
    }

    // ---- Network speed (Mb/s): delta of Wi-Fi/Ethernet byte counters (32-bit, wrap-safe) ----
    private var lastNet: [String: (rx: UInt32, tx: UInt32)] = [:]
    private var lastNetTime: Date?
    func network() -> (down: Double, up: Double)? {
        var ifap: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifap) == 0, let first = ifap else { return nil }
        defer { freeifaddrs(ifap) }
        var now: [String: (rx: UInt32, tx: UInt32)] = [:]
        for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let a = p.pointee
            guard let sa = a.ifa_addr, sa.pointee.sa_family == UInt8(AF_LINK), let data = a.ifa_data,
                  (a.ifa_flags & UInt32(IFF_UP)) != 0 else { continue }
            let name = String(cString: a.ifa_name)
            guard name.hasPrefix("en") else { continue }
            let d = data.assumingMemoryBound(to: if_data.self).pointee
            now[name] = (d.ifi_ibytes, d.ifi_obytes)
        }
        defer { lastNet = now; lastNetTime = Date() }
        guard let t0 = lastNetTime else { return nil }
        let dt = Date().timeIntervalSince(t0)
        guard dt > 0.2 else { return nil }
        var rx = 0.0, tx = 0.0
        for (k, v) in now { if let o = lastNet[k] { rx += Double(v.rx &- o.rx); tx += Double(v.tx &- o.tx) } }
        return (rx * 8 / 1e6 / dt, tx * 8 / 1e6 / dt)
    }

    // ---- NordVPN: "secured" = traffic leaves through a tunnel (utun*) and the NordVPN app is running. Instant, local, no permissions. ----
    func vpnTunnelUp() -> Bool {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.nordvpn.macos").isEmpty else { return false }
        guard let store = SCDynamicStoreCreate(nil, "NotchBox" as CFString, nil, nil),
              let g = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
              let primary = g["PrimaryInterface"] as? String else { return false }
        return primary.hasPrefix("utun")
    }
    /// Country / city of the current connection, from NordVPN's public lookup (no account needed). nil on failure.
    func vpnLocation() -> (country: String, city: String, protected: Bool)? {
        // Fresh, cache-free session every time: a cached answer (or a connection kept alive through the previous server) would show the old location.
        let cfg = URLSessionConfiguration.ephemeral
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        cfg.urlCache = nil
        cfg.httpShouldUsePipelining = false
        let session = URLSession(configuration: cfg)
        defer { session.invalidateAndCancel() }
        var req = URLRequest(url: URL(string: "https://api.nordvpn.com/v1/helpers/ips/insights")!, timeoutInterval: 10)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("close", forHTTPHeaderField: "Connection")
        req.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        var body: Data?, status = 0
        let sem = DispatchSemaphore(value: 0)
        session.dataTask(with: req) { d, r, _ in body = d; status = (r as? HTTPURLResponse)?.statusCode ?? 0; sem.signal() }.resume()
        _ = sem.wait(timeout: .now() + 12)
        guard status == 200, let b = body, let j = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any],
              let country = j["country"] as? String else { return nil }
        return (country, (j["city"] as? String) ?? "", (j["protected"] as? Bool) ?? false)
    }

    /// Presses "Disconnect" in NordVPN's Dock menu via Accessibility. Returns an error string for the card, or nil on success.
    func vpnDisconnect() -> String? {
        // Check trust silently; only ask macOS when it is genuinely missing.
        guard AXIsProcessTrusted() else {
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
            return "Allow Accessibility"
        }
        func kids(_ e: AXUIElement) -> [AXUIElement] {
            var v: CFTypeRef?
            AXUIElementCopyAttributeValue(e, kAXChildrenAttribute as CFString, &v)
            return (v as? [AXUIElement]) ?? []
        }
        func str(_ e: AXUIElement, _ a: String) -> String {
            var v: CFTypeRef?
            AXUIElementCopyAttributeValue(e, a as CFString, &v)
            return (v as? String) ?? ""
        }
        func find(_ e: AXUIElement, _ role: String, _ title: String, depth: Int = 4) -> AXUIElement? {
            if str(e, kAXRoleAttribute) == role && str(e, kAXTitleAttribute) == title { return e }
            if depth == 0 { return nil }
            for c in kids(e) { if let f = find(c, role, title, depth: depth - 1) { return f } }
            return nil
        }
        guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else { return "Couldn't disconnect" }
        let app = AXUIElementCreateApplication(dock.processIdentifier)
        guard let icon = find(app, "AXDockItem", "NordVPN") else { return "Couldn't disconnect" }
        AXUIElementPerformAction(icon, "AXShowMenu" as CFString)
        for _ in 0..<150 {   // poll fast so the Dock menu is on screen for as short a time as possible
            Thread.sleep(forTimeInterval: 0.02)
            if let item = find(icon, kAXMenuItemRole as String, "Disconnect", depth: 3) {
                return AXUIElementPerformAction(item, kAXPressAction as CFString) == .success ? nil : "Couldn't disconnect"
            }
        }
        return "Couldn't disconnect"
    }
    /// Asks the NordVPN app to connect, optionally to the fastest server in a country (ISO code, e.g. "fr").
    func vpnConnect(country: String? = nil) {
        let link = country.map { "nordvpn://connect?country=\($0.lowercased())" } ?? "nordvpn://connect"
        if let u = URL(string: link) { NSWorkspace.shared.open(u) }
    }
    /// All countries NordVPN has servers in (public list), sorted by name.
    func vpnCountries() -> [(name: String, code: String)] {
        guard let u = URL(string: "https://api.nordvpn.com/v1/servers/countries") else { return [] }
        var req = URLRequest(url: u); req.timeoutInterval = 10
        let sem = DispatchSemaphore(value: 0); var data: Data?
        URLSession.shared.dataTask(with: req) { d, _, _ in data = d; sem.signal() }.resume()
        _ = sem.wait(timeout: .now() + 12)
        guard let d = data, let arr = try? JSONSerialization.jsonObject(with: d) as? [[String: Any]] else { return [] }
        return arr.compactMap { c in
            guard let n = c["name"] as? String, let code = c["code"] as? String else { return nil }
            return (n, code)
        }.sorted { $0.name < $1.name }
    }

    // ---- Claude plan usage (5-hour + weekly). Reads the Claude Code login from Keychain and asks Anthropic for the
    //      same figures Claude shows. The token is used for this one request and never stored, logged or refreshed here. ----
    func claudeUsage() -> [String: Any] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return ["err": "Can't read Claude login"] }
        let raw = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        guard p.terminationStatus == 0,
              let cred = (try? JSONSerialization.jsonObject(with: raw)) as? [String: Any],
              let oauth = (cred["claudeAiOauth"] as? [String: Any]) ?? Optional(cred),
              let token = oauth["accessToken"] as? String else { return ["err": "Sign in to Claude Code"] }
        if let exp = oauth["expiresAt"] as? Double, exp / 1000 < Date().timeIntervalSince1970 { return ["err": "Open Claude Code to refresh"] }
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!, timeoutInterval: 15)
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        var body: Data?, status = 0
        let sem = DispatchSemaphore(value: 0)
        URLSession.shared.dataTask(with: req) { d, r, _ in body = d; status = (r as? HTTPURLResponse)?.statusCode ?? 0; sem.signal() }.resume()
        _ = sem.wait(timeout: .now() + 20)
        guard status == 200, let b = body, let j = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any] else {
            return ["err": status == 401 ? "Open Claude Code to refresh" : "Usage unavailable"]
        }
        func win(_ k: String, _ len: Double) -> [String: Any]? {
            guard let w = j[k] as? [String: Any], let u = w["utilization"] as? Double, let r = w["resets_at"] as? String else { return nil }
            return ["pct": u, "reset": r, "len": len]
        }
        guard let five = win("five_hour", 5 * 3600), let week = win("seven_day", 7 * 86400) else { return ["err": "Usage unavailable"] }
        return ["five": five, "week": week]
    }

    // ---- Speed test: Apple's built-in `networkQuality` (download and upload together; about 12 s). Returns Mb/s. ----
    func speedTest() -> [String: Any] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/networkQuality")
        p.arguments = ["-c", "-M", "12"]
        let out = Pipe(); p.standardOutput = out; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return ["phase": "error"] }
        let data = out.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        guard let root = try? JSONSerialization.jsonObject(with: data) else { return ["phase": "error"] }
        func find(_ key: String, in x: Any) -> Double? {          // key may sit at any depth; value is bits per second
            if let d = x as? [String: Any] {
                if let v = d[key] as? Double { return v }
                if let v = d[key] as? Int { return Double(v) }
                for (_, c) in d { if let r = find(key, in: c) { return r } }
            } else if let a = x as? [Any] { for c in a { if let r = find(key, in: c) { return r } } }
            return nil
        }
        guard let dl = find("dl_throughput", in: root), let ul = find("ul_throughput", in: root) else { return ["phase": "error"] }
        return ["phase": "done", "dl": dl / 1e6, "ul": ul / 1e6]
    }

    // ---- Wi-Fi network name (macOS hides it unless the app has Location permission) ----
    func wifiName() -> String? {
        guard let i = CWWiFiClient.shared().interface(), i.powerOn() else { return "Wi-Fi off" }
        if let n = i.ssid(), !n.isEmpty { return n }
        return nil
    }

    // ---- Spotify (only touched if it is already running; never launches it) ----
    static let spotifyID = "com.spotify.client"
    var spotifyRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: Sensors.spotifyID).isEmpty }
    private func script(_ src: String) -> String? {
        var err: NSDictionary?
        let r = NSAppleScript(source: src)?.executeAndReturnError(&err)
        return err == nil ? r?.stringValue : nil
    }
    /// nil = Spotify not running. A dict with `name == ""` = running but no track.
    func music() -> [String: Any]? {
        guard spotifyRunning else { return nil }
        let out = script("""
        tell application id "com.spotify.client"
          set s to player state as string
          set t to current track
          return (name of t) & "\\t" & (artist of t) & "\\t" & (player position as string) & "\\t" & (duration of t as string) & "\\t" & s & "\\t" & (artwork url of t) & "\\t" & (id of t) & "\\t" & (album of t)
        end tell
        """)
        guard let out = out else { return ["name": "Nothing playing", "artist": "", "pos": 0.0, "dur": 0.0, "playing": false, "art": ""] }
        let at = Date().timeIntervalSince1970 - 0.1   // the read finished just now; the position was sampled about 0.1 s ago
        let f = out.components(separatedBy: "\t")
        guard f.count >= 6 else { return nil }
        let num = { (x: String) in Double(x.replacingOccurrences(of: ",", with: ".")) ?? 0 }
        return ["name": f[0], "artist": f[1], "pos": num(f[2]), "dur": num(f[3]) / 1000, "playing": f[4] == "playing", "art": f[5], "at": at, "uri": f.count > 6 ? f[6] : "", "album": f.count > 7 ? f[7] : ""]
    }
    func spotifyCommand(_ cmd: String) {
        if cmd == "openspotify" { _ = script("tell application id \"com.spotify.client\" to activate"); return }
        guard spotifyRunning else { return }
        if cmd.hasPrefix("shuffle:") { _ = script("tell application id \"com.spotify.client\" to set shuffling to \(cmd.hasSuffix("1") ? "true" : "false")"); return }
        if cmd.hasPrefix("skip:"), let n = Int(cmd.dropFirst(5)), n > 0, n <= 12 {
            for _ in 0..<n { _ = script("tell application id \"com.spotify.client\" to next track"); Thread.sleep(forTimeInterval: 0.12) }
            return
        }
        switch cmd {
        case "playpause": _ = script("tell application id \"com.spotify.client\" to playpause")
        case "prev":      _ = script("tell application id \"com.spotify.client\" to previous track")
        case "next":      _ = script("tell application id \"com.spotify.client\" to next track")
        default:
            if cmd.hasPrefix("seek:"), let frac = Double(cmd.dropFirst(5)) {
                _ = script("tell application id \"com.spotify.client\" to set player position to (duration of current track) / 1000 * \(frac)")
            }
        }
    }

    // ---- iPhone battery via libimobiledevice (brew install libimobiledevice). USB first, then Wi-Fi (needs "Show this iPhone when on Wi-Fi" in Finder); nil if unreachable ----
    func iphone() -> (pct: Int, charging: Bool)? {
        guard let exe = ["/opt/homebrew/bin/ideviceinfo", "/usr/local/bin/ideviceinfo"].first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else { return nil }
        for flags in [[], ["-n"]] as [[String]] {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: exe)
            p.arguments = flags + ["-q", "com.apple.mobile.battery"]
            let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
            guard (try? p.run()) != nil else { return nil }
            DispatchQueue.global().asyncAfter(deadline: .now() + 6) { if p.isRunning { p.terminate() } }   // a sleeping phone can make the Wi-Fi lookup hang
            let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
            var kv: [String: String] = [:]
            for line in (String(data: data, encoding: .utf8) ?? "").split(separator: "\n") {
                let parts = line.split(separator: ":", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2 { kv[parts[0]] = parts[1] }
            }
            if let pct = kv["BatteryCurrentCapacity"].flatMap({ Int($0) }) {
                // "Charging" = charger connected, since BatteryIsCharging can lag behind plugging in.
                return (pct, kv["BatteryIsCharging"] == "true" || kv["ExternalConnected"] == "true")
            }
        }
        return nil
    }

    // ---- Connected Bluetooth devices that report a battery (slow call: run off the main thread, every ~20 s) ----
    func bluetoothDevices() -> [[String: Any]] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
        p.arguments = ["SPBluetoothDataType", "-json"]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let top = (root["SPBluetoothDataType"] as? [[String: Any]])?.first,
              top["device_connected"] != nil || top["device_not_connected"] != nil else { return [] }
        // macOS keeps the last-known battery levels of AirPods (case and buds) even while they are closed and "not connected": read both lists, connected first.
        let conn = (top["device_connected"] as? [[String: Any]] ?? []).map { ($0, true) }
                 + (top["device_not_connected"] as? [[String: Any]] ?? []).map { ($0, false) }
        var out: [[String: Any]] = []
        let pct = { (x: Any?) -> Int? in (x as? String).flatMap { Int($0.replacingOccurrences(of: "%", with: "")) } }
        for (entry, isConnected) in conn {
            for (name, v) in entry {
                guard let d = v as? [String: Any] else { continue }
                if !isConnected, d["device_batteryLevelCase"] == nil, !name.lowercased().contains("airpods") { continue }   // stale levels only matter for AirPods
                var levels = [pct(d["device_batteryLevelMain"]), pct(d["device_batteryLevelLeft"]), pct(d["device_batteryLevelRight"])].compactMap { $0 }
                if levels.isEmpty, let c = pct(d["device_batteryLevelCase"]) { levels = [c] }   // case only: still report something
                guard let level = levels.min() else { continue }
                let minor = ((d["device_minorType"] as? String) ?? "").lowercased()
                let type = minor.contains("mouse") || minor.contains("trackpad") ? "mouse" : minor.contains("keyboard") ? "keys" : "pods"
                var short = name
                if let r = short.range(of: "’s ") ?? short.range(of: "'s ") { short = String(short[r.upperBound...]) }
                var entryOut: [String: Any] = ["name": short, "type": type, "pct": level, "connected": isConnected]
                if let c = pct(d["device_batteryLevelCase"]) { entryOut["case"] = c }
                let buds = [pct(d["device_batteryLevelMain"]), pct(d["device_batteryLevelLeft"]), pct(d["device_batteryLevelRight"])].compactMap { $0 }
                if let b = buds.min() { entryOut["buds"] = b }
                out.append(entryOut)
            }
        }
        return Array(out.prefix(4))
    }

    // ---- Dev servers: local listening TCP ports owned by common dev runtimes ----
    func devServers() -> [[String: Any]] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        p.arguments = ["-iTCP", "-sTCP:LISTEN", "-nP", "-Fcn"]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = Pipe()
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        let names = ["node", "bun", "deno", "python", "ruby", "php", "uvicorn", "gunicorn", "vite", "next", "esbuild", "webpack", "hugo"]
        var cmd = "", seen = Set<Int>(), out: [[String: Any]] = []
        for line in (String(data: data, encoding: .utf8) ?? "").split(separator: "\n") {
            guard let k = line.first else { continue }
            let rest = String(line.dropFirst())
            if k == "c" { cmd = rest }
            else if k == "n", let port = Int(rest.split(separator: ":").last ?? ""), port >= 1024, !seen.contains(port),
                    names.contains(where: { cmd.lowercased().hasPrefix($0) }) {
                seen.insert(port)
                out.append(["port": port, "name": cmd.lowercased().hasPrefix("python") ? "python" : cmd.lowercased().hasPrefix("node") ? "node" : cmd.lowercased()])
            }
        }
        return Array(out.sorted { ($0["port"] as! Int) < ($1["port"] as! Int) }.prefix(3))
    }
}

// Receives clicks from the web page (play/pause, prev, next, seek).
final class Bridge: NSObject, WKScriptMessageHandler {
    let onCommand: (String) -> Void
    init(_ f: @escaping (String) -> Void) { onCommand = f }
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        if let s = m.body as? String { onCommand(s) }
    }
}

// Asks for Location once; macOS requires it before an app may read the Wi-Fi network name.
final class LocationAuth: NSObject, CLLocationManagerDelegate {
    let mgr = CLLocationManager()
    var onChange: (() -> Void)?
    override init() { super.init(); mgr.delegate = self }
    func request() { if mgr.authorizationStatus == .notDetermined { mgr.requestWhenInUseAuthorization() } }
    func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        onChange?()
    }
}
