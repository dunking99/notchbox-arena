import AppKit

struct ProjectConfig: Codable {
    var id: String
    var name: String
    var path: String
    var color: String?
    var startup: String?
}
struct WatchPort: Codable {
    var port: Int
    var label: String?
    var project: String?
}

/// Every key is optional in config.json; missing keys fall back to these defaults (the paths are placeholders).
struct AppConfig: Codable {
    var style = "clear"
    var uiPath: String? = nil
    var editorBundleID = "com.microsoft.VSCode"
    var terminalBundleID = "com.apple.Terminal"
    var projects: [ProjectConfig] = [
        ProjectConfig(id: "meridian", name: "Meridian", path: "~/Code/meridian", color: "#2f6bff", startup: "npm run dev"),
        ProjectConfig(id: "instabot", name: "Insta Bot", path: "~/Code/insta-bot", color: "#c2491d", startup: "python3 -m bot"),
        ProjectConfig(id: "jobs", name: "Jobs", path: "~/Code/jobs", color: "#1a8f3c", startup: "uvicorn api.main:app --reload"),
        ProjectConfig(id: "stream", name: "Stream", path: "~/Code/stream", color: "#8e44ad", startup: "docker compose up")
    ]
    var devServerPorts: [WatchPort] = [
        WatchPort(port: 3000, label: "Meridian web", project: "meridian"), WatchPort(port: 5173, label: "Insta Bot panel", project: "instabot"),
        WatchPort(port: 8000, label: "Jobs API", project: "jobs"), WatchPort(port: 4000, label: "Stream API", project: "stream")
    ]
    var devServerCommands = ["node", "bun", "deno", "python", "python3", "ruby", "php", "java", "go", "uvicorn", "gunicorn", "puma", "rails", "vite"]
    var storageUsed = "finder"
    var claude = "statusline"
    var allowOAuthEndpoint = false
    var statusLineFile = "~/.claude/notchbox-usage.json"
    var warnPercent = 80.0
    var vpnControlEnabled = false
    var vpnServiceName: String? = nil
    var clipboardExclude = ["com.1password.1password", "com.agilebits.onepassword7", "com.bitwarden.desktop", "com.apple.Passwords",
                            "com.apple.keychainaccess", "org.keepassxc.keepassxc", "com.lastpass.LastPass", "com.dashlane.dashlanephonefinal"]
    var otpMinutes = 3.0
    var clipboardLimit = 300
}

final class Config {
    static let shared = Config()
    private(set) var v = AppConfig()
    let url = URL(fileURLWithPath: expand("~/Library/Application Support/NotchBox/config.json"))
    private var loadedAt: Date?

    func load() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        var merged = ((try? JSONEncoder().encode(AppConfig())).flatMap { try? JSONSerialization.jsonObject(with: $0) } as? JSON) ?? [:]
        if let data = try? Data(contentsOf: url), let mine = (try? JSONSerialization.jsonObject(with: data)) as? JSON {
            merged.merge(mine) { _, new in new }
        }
        if let data = try? JSONSerialization.data(withJSONObject: merged), let c = try? JSONDecoder().decode(AppConfig.self, from: data) { v = c }
        else { NSLog("NotchBox: config.json could not be read; using defaults") }
        if !FileManager.default.fileExists(atPath: url.path) { save() }
        loadedAt = modified()
    }
    func reloadIfChanged() { if let m = modified(), m != loadedAt { load() } }
    func update(_ change: (inout AppConfig) -> Void) { change(&v); save() }
    func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        if let data = try? enc.encode(v) { try? data.write(to: url, options: .atomic); loadedAt = modified() }
    }
    private func modified() -> Date? { (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date }
}

var cfg: AppConfig { Config.shared.v }
func expand(_ p: String) -> String { (p as NSString).expandingTildeInPath }

enum Shell {
    @discardableResult
    static func run(_ exe: String, _ args: [String], timeout: TimeInterval = 8) -> (out: String, code: Int32) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: exe)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return ("", -1) }
        let killer = DispatchWorkItem { if p.isRunning { p.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        killer.cancel()
        return (String(decoding: data, as: UTF8.self), p.terminationStatus)
    }
    @discardableResult
    static func appleScript(_ source: String) -> (String?, Int?) {
        var err: NSDictionary?
        let result = NSAppleScript(source: source)?.executeAndReturnError(&err)
        if let err { return (nil, err[NSAppleScript.errorNumber] as? Int ?? -1) }
        return (result?.stringValue, nil)
    }
    static func q(_ s: String) -> String { "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'" }
    static func asString(_ s: String) -> String { "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\"" }

    /// Runs a command in a new Terminal (or iTerm) window. Returns an error message, or nil on success.
    static func inTerminal(_ command: String, cwd: String) -> String? {
        let line = "cd \(q(cwd)) && \(command)"
        let script = cfg.terminalBundleID == "com.googlecode.iterm2"
            ? "tell application id \"com.googlecode.iterm2\"\nactivate\nset w to (create window with default profile)\ntell current session of w to write text \(asString(line))\nend tell"
            : "tell application id \"com.apple.Terminal\"\nactivate\ndo script \(asString(line))\nend tell"
        let (_, err) = appleScript(script)
        guard let err else { return nil }
        return err == -1743 ? "Allow NotchBox to control Terminal in System Settings › Privacy & Security › Automation" : "Terminal reported error \(err)"
    }
    static func openWith(_ bundleID: String, _ url: URL) {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { NSWorkspace.shared.open(url); return }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration(), completionHandler: nil)
    }
}
