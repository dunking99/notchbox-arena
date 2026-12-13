import AppKit
import WebKit
import UniformTypeIdentifiers

/// The Folder tab's web view (folder-page.html). Accepts the first click so the page works without activating the app first.
final class FolderWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Native side of folder-page.html: projects from config.json, folder listings with git state, previews, search,
/// project sizes, Claude sessions, and the open-in-editor / terminal / Finder / Claude actions.
/// Same message protocol as the tray page: NB.call(cmd, args) → reply; NB.push(topic, data) from here.
final class FolderHost: NSObject, WKScriptMessageHandlerWithReply {
    weak var web: WKWebView?
    var holdOpen = false
    var selectTab: (String) -> Void = { _ in }
    var notchWidth: () -> CGFloat = { 186 }
    let fs = FolderData()
    private var routes: [String: (JSON, @escaping Reply) -> Void] = [:]

    override init() {
        super.init()
        func on(_ name: String, _ fn: @escaping (JSON, @escaping Reply) -> Void) { routes[name] = fn }
        func now(_ name: String, _ fn: @escaping (JSON) -> Any?) { routes[name] = { a, reply in reply(fn(a)) } }
        now("ui.ready") { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
            return ["notch": Double(self?.notchWidth() ?? 186), "projects": self?.fs.summaries() ?? []]
        }
        now("ui.hold") { [weak self] a in self?.holdOpen = a.bool("on") ?? false; return true }
        now("ui.tab") { [weak self] a in let t = a.str("name") ?? "Home"; DispatchQueue.main.async { self?.selectTab(t) }; return true }
        now("projects.list") { [weak self] _ in self?.fs.summaries() }
        now("project.open") { [weak self] a in self?.fs.action(path: a.str("path") ?? "", id: a.str("id"), target: a.str("target") ?? "", sessionId: a.str("sessionId")) }
        now("config.open") { _ in
            Config.shared.save()   // make sure the file exists with every key filled in
            Shell.openWith("com.apple.TextEdit", Config.shared.url)
            return ["message": "Opened config.json. Edit \"projects\", save, then reopen the notch"]
        }
        on("sessions.list") { [weak self] a, reply in self?.fs.sessions(path: a.str("path"), limit: Int(a.num("limit") ?? 50), done: reply) }
        on("fs.list") { [weak self] a, reply in self?.fs.list(a.str("path") ?? "", done: reply) }
        on("fs.preview") { a, reply in FolderData.preview(a.str("path") ?? "", done: reply) }
        on("fs.search") { [weak self] a, reply in self?.fs.search(root: a.str("root") ?? "", query: a.str("query") ?? "", done: reply) }
        now("fs.open") { a in FolderData.open(path: a.str("path") ?? "", target: a.str("target") ?? "editor") }
        on("project.storage") { [weak self] a, reply in self?.fs.storage(a.str("path") ?? "", done: reply) }
    }

    /// Re-read config.json if it changed, then push the projects (with their "needs attention" counts) to the page.
    func refresh() {
        Config.shared.reloadIfChanged()
        push("projects", fs.summaries())
        fs.refreshAttention { [weak self] in self?.push("projects", $0) }
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? JSON, let cmd = body["cmd"] as? String else { return replyHandler(nil, "Bad message") }
        guard let route = routes[cmd] else { return replyHandler(nil, "Unknown command \(cmd)") }
        route(body["args"] as? JSON ?? [:]) { value in
            let safe = TrayHost.clean(value)
            if Thread.isMainThread { replyHandler(safe, nil) } else { DispatchQueue.main.async { replyHandler(safe, nil) } }
        }
    }

    func push(_ topic: String, _ payload: Any) {
        let run = { [weak self] in
            guard let web = self?.web,
                  let data = try? JSONSerialization.data(withJSONObject: TrayHost.clean(payload), options: [.fragmentsAllowed]),
                  let json = String(data: data, encoding: .utf8) else { return }
            web.evaluateJavaScript("window.NB&&NB.push('\(topic)',\(json))", completionHandler: nil)
        }
        if Thread.isMainThread { run() } else { DispatchQueue.main.async(execute: run) }
    }
}

/// Ported from tray-port/orig-swift/Projects.swift (the original app's Folder page backend). Named FolderData because
/// TrayPort_Support.swift already has a small `Projects` enum.
final class FolderData {
    private var attention: [String: Int] = [:]
    private var gitCache: [String: (map: [String: String], at: Date)] = [:]   // touched only on `q`
    private var sessionCache: [String: (mtime: Date, info: JSON)] = [:]       // touched only on `q`
    private var sizeCache: [String: (value: JSON, at: Date)] = [:]            // touched only on main
    private let q = DispatchQueue(label: "notchbox.folder", qos: .userInitiated)
    static let skip: Set<String> = ["node_modules", ".git", ".next", "dist", "build", ".build", ".venv", "venv", "__pycache__", "DerivedData", ".turbo", ".cache", "Pods", "target", ".gradle"]

    func summaries() -> [JSON] {
        cfg.projects.map { p -> JSON in
            let path = expand(p.path)
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDir) && isDir.boolValue
            return ["id": p.id, "name": p.name, "path": path, "shown": p.path, "color": p.color ?? "#5aa9ff",
                    "attention": attention[p.id] ?? 0, "exists": exists, "startup": p.startup ?? NSNull()]
        }
    }
    /// "Needs attention" = uncommitted changes in the project's repository.
    func refreshAttention(done: @escaping ([JSON]) -> Void) {
        let list = cfg.projects
        q.async {
            var counts: [String: Int] = [:]
            for p in list { counts[p.id] = self.gitStatus(expand(p.path), maxAge: 0).count }
            DispatchQueue.main.async { self.attention = counts; done(self.summaries()) }
        }
    }
    private func gitStatus(_ dir: String, maxAge: TimeInterval = 4) -> [String: String] {
        guard FileManager.default.fileExists(atPath: dir) else { return [:] }
        let top = Shell.run("/usr/bin/git", ["-C", dir, "rev-parse", "--show-toplevel"], timeout: 4).out.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !top.isEmpty else { return [:] }
        if let c = gitCache[top], Date().timeIntervalSince(c.at) < maxAge { return c.map }
        let out = Shell.run("/usr/bin/git", ["-C", top, "status", "--porcelain=v1", "-z", "--untracked-files=normal"], timeout: 8).out
        let parts = out.split(separator: "\0", omittingEmptySubsequences: true).map(String.init)
        var map: [String: String] = [:], i = 0
        while i < parts.count {
            let e = parts[i]; i += 1
            guard e.count > 3 else { continue }
            let xy = String(e.prefix(2))
            var file = String(e.dropFirst(3))
            if file.hasSuffix("/") { file.removeLast() }
            map[top + "/" + file] = xy == "UU" || xy == "AA" || xy == "DD" ? "C" : xy.contains("?") ? "U" : xy.contains("D") ? "D" : xy.contains("A") ? "A" : "M"
            if xy.hasPrefix("R") || xy.hasPrefix("C") { i += 1 }          // renames carry the old path next
        }
        gitCache[top] = (map, Date())
        return map
    }
    func list(_ path: String, done: @escaping Reply) {
        q.async {
            let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .contentModificationDateKey, .fileSizeKey]
            guard let urls = try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: path), includingPropertiesForKeys: keys, options: []) else {
                return done(["path": path, "entries": [] as [Any], "error": "Can't read \((path as NSString).lastPathComponent)"] as JSON)
            }
            let git = self.gitStatus(path)
            var changedIn: [String: Int] = [:]
            for k in git.keys { for a in Self.ancestors(of: k) { changedIn[a, default: 0] += 1 } }
            let entries: [JSON] = urls.compactMap { u -> JSON? in
                let name = u.lastPathComponent
                if name == ".DS_Store" || name == ".git" { return nil }
                let v = try? u.resourceValues(forKeys: Set(keys))
                let isDir = (v?.isDirectory ?? false) && !(v?.isPackage ?? false)
                return ["name": name, "path": u.path, "dir": isDir, "size": v?.fileSize ?? 0,
                        "mtime": (v?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000,
                        "git": git[u.path] ?? NSNull(), "changed": isDir ? (changedIn[u.path] ?? 0) : 0]
            }.sorted {
                let a = $0["dir"] as? Bool ?? false, b = $1["dir"] as? Bool ?? false
                if a != b { return a }
                return ($0["name"] as? String ?? "").localizedStandardCompare($1["name"] as? String ?? "") == .orderedAscending
            }
            done(["path": path, "entries": entries] as JSON)
        }
    }
    static func ancestors(of path: String) -> [String] {
        var out: [String] = [], p = (path as NSString).deletingLastPathComponent
        while p.count > 1 { out.append(p); p = (p as NSString).deletingLastPathComponent }
        return out
    }
    /// First lines of text, a thumbnail for images/PDFs, or the first items of a folder.
    static func preview(_ path: String, done: @escaping Reply) {
        DispatchQueue.global(qos: .userInitiated).async {
            let fm = FileManager.default, url = URL(fileURLWithPath: path)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir) else { return done(["kind": "missing"]) }
            if isDir.boolValue && !((try? url.resourceValues(forKeys: [.isPackageKey]))?.isPackage ?? false) {
                let names = ((try? fm.contentsOfDirectory(atPath: path)) ?? []).filter { $0 != ".DS_Store" && $0 != ".git" }
                let items: [JSON] = names.map { n -> JSON in
                    var d: ObjCBool = false
                    fm.fileExists(atPath: path + "/" + n, isDirectory: &d)
                    return ["name": n, "dir": d.boolValue]
                }.sorted {
                    let a = $0["dir"] as? Bool ?? false, b = $1["dir"] as? Bool ?? false
                    if a != b { return a }
                    return ($0["name"] as? String ?? "").localizedStandardCompare($1["name"] as? String ?? "") == .orderedAscending
                }
                return done(["kind": "folder", "count": names.count, "items": Array(items.prefix(12))] as JSON)
            }
            if let t = UTType(filenameExtension: url.pathExtension), t.conforms(to: .image) || t.conforms(to: .pdf) || t.conforms(to: .movie) || t.conforms(to: .presentation) {
                return Thumbs.make(url, size: 320) { done(["kind": "image", "thumb": $0 ?? NSNull()] as JSON) }
            }
            guard let h = FileHandle(forReadingAtPath: path) else { return done(["kind": "binary"]) }
            let data = h.readData(ofLength: 16_000)
            try? h.close()
            if data.contains(0) { return Thumbs.make(url, size: 320) { s in done(s == nil ? ["kind": "binary"] : ["kind": "image", "thumb": s!]) } }
            done(["kind": "text", "lines": Array(String(decoding: data, as: UTF8.self).components(separatedBy: .newlines).prefix(60))] as JSON)
        }
    }
    /// Name search within the project (skips dependency and build folders); ranked exact > prefix > contains > fuzzy.
    func search(root: String, query: String, done: @escaping Reply) {
        DispatchQueue.global(qos: .userInitiated).async {
            let needle = query.lowercased()
            guard !needle.isEmpty, let en = FileManager.default.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey], options: [.skipsPackageDescendants]) else { return done([] as [Any]) }
            var hits: [(Int, Double, JSON)] = [], seen = 0
            for case let u as URL in en {
                seen += 1
                if seen > 60_000 { break }
                let name = u.lastPathComponent
                if Self.skip.contains(name) { en.skipDescendants(); continue }
                guard let score = Self.score(name.lowercased(), needle) else { continue }
                let v = try? u.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey])
                let m = (v?.contentModificationDate?.timeIntervalSince1970 ?? 0) * 1000
                hits.append((score, m, ["name": name, "path": u.path, "dir": v?.isDirectory ?? false, "mtime": m]))
            }
            done(hits.sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 > $1.1 }.prefix(40).map { $0.2 })
        }
    }
    static func score(_ name: String, _ q: String) -> Int? {
        if name == q { return 100 }
        if name.hasPrefix(q) { return 80 }
        if name.contains(q) { return 60 }
        var it = name.makeIterator(), matched = 0
        outer: for c in q {
            while let n = it.next() { if n == c { matched += 1; continue outer } }
            break
        }
        return matched == q.count ? 20 : nil
    }
    /// Total size and the top-level breakdown (allocated sizes, cached for five minutes).
    func storage(_ root: String, done: @escaping Reply) {
        if let c = sizeCache[root], Date().timeIntervalSince(c.at) < 300 { return done(c.value) }
        DispatchQueue.global(qos: .utility).async {
            let top = (try? FileManager.default.contentsOfDirectory(at: URL(fileURLWithPath: root), includingPropertiesForKeys: [.isDirectoryKey], options: [])) ?? []
            var items: [JSON] = [], total: Int64 = 0
            for u in top where u.lastPathComponent != ".DS_Store" {
                let size = Projects.allocated(u)
                total += size
                items.append(["name": u.lastPathComponent, "path": u.path, "bytes": size, "dir": (try? u.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false])
            }
            items.sort { ($0["bytes"] as? Int64 ?? 0) > ($1["bytes"] as? Int64 ?? 0) }
            let value: JSON = ["total": total, "items": items]
            DispatchQueue.main.async { self.sizeCache[root] = (value, Date()); done(value) }
        }
    }
    /// Claude Code keeps one JSONL per session under ~/.claude/projects/<encoded path>/. Match on the recorded cwd.
    func sessions(path: String?, limit: Int, done: @escaping Reply) {
        q.async {
            let root = URL(fileURLWithPath: expand("~/.claude/projects"))
            var out: [JSON] = []
            // Claude names each folder after the cwd with every other character turned into "-": skip other projects' folders unread.
            let enc = path.map { String($0.map { $0.isLetter || $0.isNumber ? $0 : "-" }) }
            for dir in (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
                if let enc, !dir.lastPathComponent.hasPrefix(enc) { continue }
                for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where f.pathExtension == "jsonl" {
                    guard let info = self.sessionInfo(f), let cwd = info["cwd"] as? String else { continue }
                    if let path, !(cwd == path || cwd.hasPrefix(path + "/")) { continue }
                    out.append(info)
                }
            }
            out.sort { ($0["mtime"] as? Double ?? 0) > ($1["mtime"] as? Double ?? 0) }
            done(Array(out.prefix(limit)))
        }
    }
    private func sessionInfo(_ url: URL) -> JSON? {
        let mod = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast
        if let c = sessionCache[url.path], c.mtime == mod { return c.info }
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        // Current Claude Code files open with large attachment records and keep the session's name in "ai-title" / "custom-title"
        // records that repeat as it goes: read the start (cwd, first prompt) and the end (latest name).
        let size = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: 0)
        let headLen = 524_288, head = h.readData(ofLength: headLen)
        var tail = Data()
        if size > UInt64(headLen) { try? h.seek(toOffset: max(UInt64(headLen), size - 262_144)); tail = h.readDataToEndOfFile() }
        try? h.close()
        var cwd: String?, prompt: String?, summary: String?, named: String?, count = 0
        for chunk in [head, tail] {
            for line in String(decoding: chunk, as: UTF8.self).split(separator: "\n") {
                guard let o = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? JSON else { continue }
                let type = o["type"] as? String
                if cwd == nil { cwd = o["cwd"] as? String }
                if type == "custom-title", let t = o["customTitle"] as? String, !t.isEmpty { named = t }
                else if type == "ai-title", let t = o["aiTitle"] as? String, !t.isEmpty { named = t }
                if type == "summary", summary == nil { summary = o["summary"] as? String }
                if type == "user" || type == "assistant" { count += 1 }
                if type == "user", prompt == nil, let m = o["message"] as? JSON, let t = Self.text(m["content"]), !t.isEmpty, !t.hasPrefix("<"), !t.hasPrefix("Caveat:") { prompt = t }
            }
        }
        guard let cwd else { return nil }
        let name = (named ?? summary ?? prompt ?? "Untitled session").replacingOccurrences(of: "\n", with: " ")
        let info: JSON = ["id": url.deletingPathExtension().lastPathComponent, "cwd": cwd, "title": String(name.prefix(140)), "messages": count,
                          "partial": size > UInt64(headLen), "mtime": mod.timeIntervalSince1970 * 1000]
        sessionCache[url.path] = (mod, info)
        return info
    }
    static func text(_ content: Any?) -> String? {
        if let s = content as? String { return s.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let parts = content as? [JSON] { return (parts.first { $0["type"] as? String == "text" }?["text"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }
        return nil
    }
    /// Project-level actions. "start" runs the project's startup command; it's per project in config.json.
    func action(path: String, id: String?, target: String, sessionId: String?) -> JSON {
        let p = cfg.projects.first { $0.id == id } ?? cfg.projects.first { expand($0.path) == path }
        let dir = path.isEmpty ? expand(p?.path ?? "~") : path
        guard FileManager.default.fileExists(atPath: dir) else { return ["message": "Can't find \(dir). Set this project's path in config.json"] }
        let url = URL(fileURLWithPath: dir)
        var message: String?
        switch target {
        case "editor": Shell.openWith(cfg.editorBundleID, url); message = "Opened \(p?.name ?? url.lastPathComponent) in your editor"
        case "terminal": Shell.openWith(cfg.terminalBundleID, url)
        case "finder": NSWorkspace.shared.activateFileViewerSelecting([url])
        case "start":
            guard let cmd = p?.startup, !cmd.isEmpty else { return ["message": "Set a startup command for this project in config.json"] }
            message = Shell.inTerminal(cmd, cwd: dir) ?? "Started: \(cmd)"
        case "claude-new": message = Shell.inTerminal("claude", cwd: dir) ?? "New Claude session in Terminal"
        case "claude-resume":
            let cmd = sessionId.map { "claude --resume \(Shell.q($0))" } ?? "claude --continue"
            message = Shell.inTerminal(cmd, cwd: dir) ?? "Resuming in Terminal"
        default: message = "Unknown action \(target)"
        }
        return message.map { ["message": $0] } ?? [:]
    }
    static func open(path: String, target: String) -> JSON {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: path) else { return ["message": "That item is gone"] }
        switch target {
        case "finder": NSWorkspace.shared.activateFileViewerSelecting([url]); return ["message": "Showing \(url.lastPathComponent) in Finder"]
        case "terminal": Shell.openWith(cfg.terminalBundleID, url); return ["message": "Terminal opened in \(url.lastPathComponent)"]
        case "copy": Clipboard.shared.writeOwn(string: path); return ["message": "Copied path"]
        default: Shell.openWith(cfg.editorBundleID, url); return ["message": "Opened \(url.lastPathComponent) in your editor"]
        }
    }
}
