import AppKit
import WebKit
import CryptoKit

/// The Design tab's web view. Accepts the first click so the tab works without activating the app first.
final class DesignWebView: WKWebView {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Native side of design-page.html: finds the HTML files, remembers pins and notes, and does the things a web page can't
/// (reveal in Finder, open, clipboard with an element screenshot, read a file's source).
/// The page calls `webkit.messageHandlers.nbd.postMessage({op: ...})` and awaits the reply.
final class DesignHost: NSObject, WKScriptMessageHandlerWithReply {
    weak var web: WKWebView?
    static let defaultRoot = NSHomeDirectory() + "/NotchBox"
    /// True while the folder picker is up, so the notch stays open behind it.
    var holdOpen = false
    private let work = DispatchQueue(label: "notchbox.design", qos: .userInitiated)
    private let defaults = UserDefaults.standard
    private let snapshots = SnapshotQueue()
    private var indexWaiters: [([[String: Any]]) -> Void] = []
    /// One scan at a time: callers that arrive during a scan share its result. Every finished scan also feeds the picture upkeep.
    private func scan(_ cb: @escaping ([[String: Any]]) -> Void) {
        DispatchQueue.main.async {
            self.indexWaiters.append(cb)
            guard self.indexWaiters.count == 1 else { return }
            self.runScan()
        }
    }
    private var rescanNeeded = false
    /// The folder list or the hidden list changed: a scan already running used the old settings, so it must run again before anyone gets its result.
    private func rescan(_ cb: @escaping ([[String: Any]]) -> Void) {
        DispatchQueue.main.async { if !self.indexWaiters.isEmpty { self.rescanNeeded = true } }
        scan(cb)
    }
    private func runScan() {
            self.work.async {
                let scanned = self.index()
                DispatchQueue.main.async {
                    if self.rescanNeeded { self.rescanNeeded = false; self.runScan(); return }
                    // A scan can start before the user hides something; apply what is hidden now, at the moment of replying.
                    let hf = self.hidden, hd = self.hiddenDirs
                    let r = scanned.filter { e in guard let p = e["path"] as? String else { return false }; return !hf.contains(p) && !self.inHiddenDir(p, hd) }
                    self.snapshots.sync(r.compactMap { e in (e["path"] as? String).map { ($0, (e["mtime"] as? Double) ?? 0) } })
                    let w = self.indexWaiters; self.indexWaiters = []; w.forEach { $0(r) }
                }
            }
    }

    // ── Keeping pictures current: a scan at launch, then again whenever an HTML file under a folder is added, changed or removed ──
    private var fsStream: FSEventStreamRef?
    private var syncTimer: DispatchWorkItem?
    func start() { watchRoots(); scan { _ in } }
    private func watchRoots() {
        if let st = fsStream { FSEventStreamStop(st); FSEventStreamInvalidate(st); FSEventStreamRelease(st); fsStream = nil }
        let rs = roots.filter { FileManager.default.fileExists(atPath: $0) }
        guard !rs.isEmpty else { return }
        var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let cb: FSEventStreamCallback = { _, info, n, paths, flags, _ in
            guard let info = info else { return }
            let me = Unmanaged<DesignHost>.fromOpaque(info).takeUnretainedValue()
            let list = (unsafeBitCast(paths, to: CFArray.self) as? [String]) ?? []
            // folders being created, removed or renamed may hold HTML files, so they count as changes too
            let dirMask = UInt32(kFSEventStreamEventFlagItemIsDir | kFSEventStreamEventFlagMustScanSubDirs)
            let moveMask = UInt32(kFSEventStreamEventFlagItemCreated | kFSEventStreamEventFlagItemRemoved | kFSEventStreamEventFlagItemRenamed | kFSEventStreamEventFlagMustScanSubDirs)
            for i in 0..<min(n, list.count) where (flags[i] & dirMask) != 0 && (flags[i] & moveMask) != 0 { me.dirChanged(list[i]) }
            me.fsChanged(Array(list.prefix(n)))
        }
        let flags = UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagNoDefer)
        guard let st = FSEventStreamCreate(nil, cb, &ctx, rs as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 2.0, flags) else { return }
        FSEventStreamSetDispatchQueue(st, DispatchQueue(label: "notchbox.design.fsevents", qos: .utility))
        FSEventStreamStart(st); fsStream = st
    }
    private var rootCache: [String: [String]] = [:]       // work queue only
    private var dirtyRoots = Set<String>()
    private let dirtyLock = NSLock()
    private func markDirty(_ root: String) { dirtyLock.lock(); dirtyRoots.insert(root); dirtyLock.unlock() }
    /// Is this folder marked changed? (peek: false also clears the mark)
    private func takeDirty(_ root: String, peek: Bool) -> Bool {
        dirtyLock.lock(); defer { dirtyLock.unlock() }
        let d = dirtyRoots.contains(root); if !peek { dirtyRoots.remove(root) }; return d
    }
    private var changed = Set<String>()
    /// Folder events: only the HTML files that changed are handled (no re-scan), so a new picture follows an edit within a second or two.
    private func dirChanged(_ p: String) { if let r = roots.first(where: { p == $0 || p.hasPrefix($0 + "/") }) { markDirty(r) } }
    private func fsChanged(_ paths: [String]) {
        let rs = roots
        for p in paths { let l = p.lowercased(); if l.hasSuffix(".html") || l.hasSuffix(".htm") { dirChanged(p) } }
        let hits = paths.filter { p in
            let l = p.lowercased(); guard l.hasSuffix(".html") || l.hasSuffix(".htm") else { return false }
            guard let r = rs.first(where: { p.hasPrefix($0 + "/") }) else { return false }
            return !skipped(p, r) && ((p as NSString).lastPathComponent as NSString).deletingPathExtension.lowercased() != "index" && !hidden.contains(p) && !inHiddenDir(p, hiddenDirs)
        }
        guard !hits.isEmpty else { return }
        DispatchQueue.main.async {
            self.changed.formUnion(hits)
            self.syncTimer?.cancel()
            let w = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                let ps = self.changed; self.changed = []
                for p in ps { if FileManager.default.fileExists(atPath: p) { self.snapshots.touch(p) } else { self.snapshots.forget(p) } }
            }
            self.syncTimer = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: w)
        }
    }

    /// Folders that get indexed (added and removed from the page's folder menu).
    private static let backupDir = NSHomeDirectory() + "/Library/Caches/NotchBox/design-backups"
    /// An existing .html file inside one of the folders the Design page shows.
    /// `dir/name`, or `dir/name-2` and so on if that is taken.
    private static func freePath(_ dir: String, _ name: String) -> String {
        let stem = (name as NSString).deletingPathExtension, ext = (name as NSString).pathExtension
        var target = dir + "/" + name, n = 2
        while FileManager.default.fileExists(atPath: target) { target = dir + "/" + stem + "-" + String(n) + "." + ext; n += 1 }
        return target
    }
    private func isDesign(_ p: String) -> Bool {
        let s = (p as NSString).standardizingPath
        return ["html", "htm"].contains((s as NSString).pathExtension.lowercased()) && FileManager.default.fileExists(atPath: s) && roots.contains { s.hasPrefix($0 + "/") }
    }
    var roots: [String] {
        get { (defaults.stringArray(forKey: "designRoots") ?? [DesignHost.defaultRoot]).map { ($0 as NSString).expandingTildeInPath } }
        set { defaults.set(newValue, forKey: "designRoots") }
    }
    private var pins: Set<String> {
        get { Set(defaults.stringArray(forKey: "designPins") ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: "designPins") }
    }
    private var trashed: [String: String] = [:]   // where it went in the Trash → where it was (this session, for Undo)
    private var created = Set<String>()   // files made this session; Spotlight can lag a few seconds behind
    private var hidden: Set<String> {
        get { Set(defaults.stringArray(forKey: "designHidden") ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: "designHidden") }
    }
    /// Folders hidden from the list (their files stay on disk; "Show" in the folder menu brings them back).
    private var hiddenDirs: [String] {
        get { defaults.stringArray(forKey: "designHiddenDirs") ?? [] }
        set { defaults.set(Array(Set(newValue)).sorted(), forKey: "designHiddenDirs") }
    }
    private func inHiddenDir(_ p: String, _ dirs: [String]) -> Bool { dirs.contains { p.hasPrefix($0 + "/") } }
    private var notes: [String: Any] {
        get { defaults.dictionary(forKey: "designNotes") ?? [:] }
        set { defaults.set(newValue, forKey: "designNotes") }
    }

    /// Tell the page to re-scan (called when the notch opens or the Design tab is selected).
    /// Tell the page the notch closed, so it can drop the live preview (it comes back on the next refresh).
    func sleep() { web?.evaluateJavaScript("window.nbSleep && window.nbSleep()", completionHandler: nil) }
    func refresh() { web?.evaluateJavaScript("window.nbRefresh && window.nbRefresh()", completionHandler: nil) }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard m.frameInfo.isMainFrame else { replyHandler(nil, nil); return }   // a design shown in a frame must never reach the app
        guard let a = m.body as? [String: Any], let op = a["op"] as? String else { replyHandler(nil, "bad message"); return }
        let path = a["path"] as? String
        func done(_ v: Any?) { DispatchQueue.main.async { replyHandler(v ?? NSNull(), nil) } }
        switch op {
        case "index":
            // One scan at a time: requests that arrive during a scan share its result instead of queueing another.
            scan { done($0) }
        case "indexCached":
            DispatchQueue.global(qos: .userInitiated).async { done(self.cachedIndex()) }     // never waits behind a scan
        case "snap":
            // Static card thumbnail: cached JPEG (as a data URL) or rendered once, one file at a time, in a hidden web view.
            guard let p = path else { done(nil); return }
            snapshots.request(p) { url in DispatchQueue.main.async { replyHandler(url ?? NSNull(), nil) } }
        case "innerPage":
            // The page behind a wrapper's frame, requested the way a frame would request it (some hosts serve a different page otherwise).
            guard let s = a["url"] as? String, let u = URL(string: s), u.scheme == "https", let host = u.host else { done(nil); return }
            var req = URLRequest(url: u, timeoutInterval: 20)
            for (k, v) in ["Sec-Fetch-Dest": "iframe", "Sec-Fetch-Mode": "navigate", "Referer": "https://\(host)/", "Accept": "text/html"] { req.setValue(v, forHTTPHeaderField: k) }
            let session = URLSession(configuration: .ephemeral)
            session.dataTask(with: req) { d, r, _ in
                let ok = (r as? HTTPURLResponse)?.statusCode == 200 && r?.mimeType == "text/html" && (d?.count ?? 0) < 6_000_000
                done(ok ? d.flatMap { String(data: $0, encoding: .utf8) } : nil)
            }.resume()
            session.finishTasksAndInvalidate()
        case "check":
            // Asked before a file is loaded live in the page: false means it gets stuck, so it must not be loaded.
            guard let p = path else { done(true); return }
            snapshots.check(p) { ok in DispatchQueue.main.async { replyHandler(ok, nil) } }
        case "snapSections":
            guard let p = path, let secs = a["secs"] as? [[String: Any]] else { done(nil); return }
            snapshots.requestSections(p, secs) { arr in DispatchQueue.main.async { replyHandler(arr ?? NSNull(), nil) } }
        case "snapCancel":
            if let p = path { snapshots.cancel(p) }
            done(true)
        case "create":
            // New file beside the source (so its relative image / font paths keep working); never overwrites.
            guard let dir = a["dir"] as? String, let name = a["name"] as? String, let text = a["text"] as? String, text.utf8.count < 20_000_000 else { done(nil); return }
            work.async {
                let target = Self.freePath(dir, name)
                do { try text.write(toFile: target, atomically: true, encoding: .utf8); self.created.insert(target); done(target) } catch { done(nil) }
            }
        case "lab":
            // New HTML Lab (made by the lab's own bridge script, from its template), holding the design if one is given. Never overwrites.
            guard let dir = a["dir"] as? String, let name = a["name"] as? String else { done(nil); return }
            let html = a["html"] as? String, title = a["title"] as? String ?? "Design", w = (a["w"] as? NSNumber)?.intValue ?? 0, h = (a["h"] as? NSNumber)?.intValue ?? 0
            guard (html?.utf8.count ?? 0) < 20_000_000 else { done(nil); return }
            work.async {
                let fm = FileManager.default, target = Self.freePath(dir, name)
                func bridge(_ args: [String]) -> Bool {
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); p.arguments = ["-I", NSHomeDirectory() + "/HTML Lab/claude_bridge.py"] + args
                    p.standardOutput = FileHandle.nullDevice; p.standardError = FileHandle.nullDevice
                    do { try p.run() } catch { return false }
                    p.waitUntilExit(); return p.terminationStatus == 0
                }
                guard bridge(["new", target, "--no-open"]) else { done(nil); return }
                if let html = html {
                    let piece = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".html")
                    defer { try? fm.removeItem(at: piece) }
                    guard (try? html.write(to: piece, atomically: true, encoding: .utf8)) != nil,
                          bridge(["add", target, piece.path, "--name=" + title, "--w=" + String(w), "--h=" + String(h)]) else { try? fm.removeItem(atPath: target); done(nil); return }
                }
                self.created.insert(target); done(target)
            }
        case "combine":
            // One tabbed file from several designs (scripts/combine_html.py), saved beside the first. Replies with its path.
            guard let paths = a["paths"] as? [String], paths.count >= 2, paths.allSatisfy({ isDesign($0) }),
                  let script = Bundle.main.path(forResource: "combine_html", ofType: "py") else { done(nil); return }
            work.async {
                let p = Process(), out = Pipe()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); p.arguments = ["-I", script] + paths; p.standardOutput = out
                do { try p.run() } catch { done(nil); return }
                let reply = String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
                p.waitUntilExit()
                // the script prints "<path>  (N tabs, X MB)"
                guard p.terminationStatus == 0, let end = reply.range(of: "  (", options: .backwards) else { done(nil); return }
                let target = String(reply[..<end.lowerBound]); self.created.insert(target); done(target)
            }
        case "unwrap":
            // Replaces a wrapped design with its own code (scripts/unwrap_html.py), keeping the old copy so it can be undone.
            guard let p = path, isDesign(p), let script = Bundle.main.path(forResource: "unwrap_html", ofType: "py") else { done(["error": "this file can’t be unwrapped"]); return }
            DispatchQueue.global(qos: .userInitiated).async {     // may download, so not on the shared queue
                let fm = FileManager.default, dir = Self.backupDir, id = UUID().uuidString, copy = dir + "/" + id + ".html", new = dir + "/" + id + ".new.html"
                defer { try? fm.removeItem(atPath: new) }
                try? fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
                let run = Process(), out = Pipe()
                run.executableURL = URL(fileURLWithPath: "/usr/bin/python3"); run.arguments = ["-I", script, p, "-o", new]; run.standardOutput = out; run.standardError = out
                do { try run.run() } catch { done(["error": "the script could not start"]); return }
                let lines = (String(data: out.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? "").split(separator: "\n").map(String.init)
                run.waitUntilExit()
                let skipped = lines.filter { $0.contains(": skipped, ") }
                guard run.terminationStatus == 0, let data = fm.contents(atPath: new), data.count < 20_000_000 else {
                    done(["error": skipped.first?.components(separatedBy: ": skipped, ").last ?? lines.last ?? "nothing was unwrapped"]); return
                }
                do {
                    try fm.copyItem(atPath: p, toPath: copy)
                    try data.write(to: URL(fileURLWithPath: p), options: .atomic)
                    done(["backup": copy, "skipped": skipped.count])
                } catch { done(["error": "the file could not be saved"]) }
            }
        case "log":
            let line = ((a["msg"] as? String) ?? "") + "\n"
            if let d = line.data(using: .utf8) { if let h = FileHandle(forWritingAtPath: "/tmp/nbdesign.log") { h.seekToEndOfFile(); h.write(d); h.closeFile() } else { FileManager.default.createFile(atPath: "/tmp/nbdesign.log", contents: d) } }
            done(true)
        case "roots":
            done(roots)
        case "addRoot":
            DispatchQueue.main.async {
                self.holdOpen = true
                let op = NSOpenPanel()
                op.canChooseDirectories = true; op.canChooseFiles = false; op.allowsMultipleSelection = false
                op.prompt = "Add folder"; op.message = "Choose a folder to index for HTML files (its subfolders are included)."
                op.directoryURL = URL(fileURLWithPath: NSHomeDirectory())
                op.level = NSWindow.Level(rawValue: 100)
                NSApp.activate(ignoringOtherApps: true)
                let r = op.runModal()
                self.holdOpen = false
                if r == .OK, let u = op.url, !self.roots.contains(u.path) { self.roots = self.roots + [u.path]; self.watchRoots(); self.rescan { _ in } }
                replyHandler(self.roots, nil)
            }
        case "removeRoot":
            if let p = path { roots = roots.filter { $0 != p }; watchRoots(); rescan { _ in } }
            done(roots)
        case "hideDir":
            if let p = path { hiddenDirs = hiddenDirs + [p]; rescan { _ in } }     // the scan also clears that folder's pictures
            done(hiddenDirs)
        case "showDir":
            if let p = path { hiddenDirs = hiddenDirs.filter { $0 != p }; rescan { _ in } }   // pictures are made again in the background
            done(hiddenDirs)
        case "hiddenDirs":
            done(hiddenDirs)
        case "hide":
            if let p = path { hidden = hidden.union([p]) }
            done(true)
        case "trash":
            // To the macOS Trash, never a permanent delete. Replies with where it went, so the page can offer Undo.
            guard let p = path.map({ ($0 as NSString).standardizingPath }), isDesign(p) else { done(nil); return }
            var to: NSURL?
            do { try FileManager.default.trashItem(at: URL(fileURLWithPath: p), resultingItemURL: &to) } catch { done(nil); return }
            if let t = to?.path { trashed[t] = p }
            dirChanged(p); rescan { _ in }
            done(to?.path)
        case "untrash":
            // Only puts back what "trash" moved, and never over a file that has since taken its place.
            guard let t = a["trashed"] as? String, let p = trashed[t], !FileManager.default.fileExists(atPath: p),
                  (try? FileManager.default.moveItem(atPath: t, toPath: p)) != nil else { done(false); return }
            trashed[t] = nil; dirChanged(p); rescan { _ in }
            done(true)
        case "pin":
            if let p = path { var s = pins; if (a["on"] as? Bool) == true { s.insert(p) } else { s.remove(p) }; pins = s }
            done(true)
        case "reveal":
            if let p = path { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: p)]) }
            done(true)
        case "open":
            if let p = path { NSWorkspace.shared.open(URL(fileURLWithPath: p)) }
            done(true)
        case "overwrite":
            // Rewrites an existing design (never creates one), keeping the old copy so it can be undone. Replies with the backup's path.
            guard let p = path, let text = a["text"] as? String, text.utf8.count < 20_000_000, isDesign(p) else { done(nil); return }
            work.async {
                let fm = FileManager.default, dir = Self.backupDir, copy = dir + "/" + UUID().uuidString + ".html"
                do {
                    try fm.createDirectory(atPath: dir, withIntermediateDirectories: true)
                    try fm.copyItem(atPath: p, toPath: copy)
                    try Data(text.utf8).write(to: URL(fileURLWithPath: p), options: .atomic)
                    done(copy)
                } catch { done(nil) }
            }
        case "restore":
            guard let p = path, let copy = a["backup"] as? String, isDesign(p), (copy as NSString).standardizingPath.hasPrefix(Self.backupDir + "/") else { done(false); return }
            work.async {
                guard let d = FileManager.default.contents(atPath: copy) else { done(false); return }
                done((try? d.write(to: URL(fileURLWithPath: p), options: .atomic)) != nil)
            }
        case "read":
            work.async {
                var out: String?
                if let p = path, let d = FileManager.default.contents(atPath: p), d.count < 6_000_000 { out = String(data: d, encoding: .utf8) }
                done(out)
            }
        case "noteGet":
            done(path.flatMap { notes[$0] })
        case "noteSet":
            if let p = path, let v = a["value"] { var n = notes; n[p] = v; notes = n }
            done(true)
        case "copy":
            let text = (a["text"] as? String) ?? ""
            if let r = a["snap"] as? [String: Any], let x = r["x"] as? Double, let y = r["y"] as? Double, let w = r["w"] as? Double, let h = r["h"] as? Double, w > 1, h > 1, let web = web {
                let cfg = WKSnapshotConfiguration()
                cfg.rect = CGRect(x: x, y: y, width: w, height: h)
                web.takeSnapshot(with: cfg) { img, _ in
                    var png: Data?
                    if let t = img?.tiffRepresentation, let rep = NSBitmapImageRep(data: t) { png = rep.representation(using: .png, properties: [:]) }
                    self.write(text: text, png: png)
                    done(png != nil)
                }
            } else { write(text: text, png: nil); done(false) }
        default:
            replyHandler(nil, "unknown op \(op)")
        }
    }

    private func write(text: String, png: Data?) {
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if let png { item.setData(png, forType: .png) }
        pb.writeObjects([item])
    }

    /// Every .html file under the roots. `find` does the walk (a root can hold hundreds of thousands of files; it prunes the usual
    /// dependency / build / hidden folders and takes well under a second), then each hit is stat'ed here.
    private var indexFile: String { NSHomeDirectory() + "/Library/Caches/NotchBox/design-index.json" }
    /// The list from the last scan (kept on disk), so the page can show cards at once while a fresh scan runs.
    private func cachedIndex() -> [[String: Any]] {
        guard let d = FileManager.default.contents(atPath: indexFile), let arr = (try? JSONSerialization.jsonObject(with: d)) as? [[String: Any]] else { return [] }
        let rs = roots, pinned = pins, skip = hidden, hd = hiddenDirs
        return arr.compactMap { var e = $0; guard let p = e["path"] as? String, rs.contains(where: { p.hasPrefix($0 + "/") }), !skip.contains(p), !inHiddenDir(p, hd) else { return nil }; e["pinned"] = pinned.contains(p); return e }
    }
    private func index() -> [[String: Any]] {
        let out = scan()
        if let d = try? JSONSerialization.data(withJSONObject: out) {
            try? FileManager.default.createDirectory(atPath: (indexFile as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
            try? d.write(to: URL(fileURLWithPath: indexFile))
        }
        return out
    }
    private func scan() -> [[String: Any]] {
        let fm = FileManager.default, pinned = pins, skip = hidden, hd = hiddenDirs
        var out: [[String: Any]] = []
        let prune = ["node_modules", ".*", "*_files", "build", "dist", "venv", ".venv", "env", "site-packages", "__pycache__", "Pods", "DerivedData", "*.app", "*.xcodeproj", "*.photoslibrary", "Library", ".Trash"]
        for root in roots where fm.fileExists(atPath: root) {
            // A folder's file list is reused until the folder watcher reports a change in it (the walk of a big folder takes seconds).
            var paths: [String]
            if let c = rootCache[root], !takeDirty(root, peek: true) { paths = c }
            else {
                _ = takeDirty(root, peek: false)
                paths = walk(root, prune)      // Spotlight is not used: its index is often incomplete (NotchBox: 4 of 48 files), and a walk is cached per folder anyway
                rootCache[root] = paths
            }
            for c in created where c.hasPrefix(root + "/") && !paths.contains(c) && fm.fileExists(atPath: c) { paths.append(c) }
            let rootURL = URL(fileURLWithPath: root)
            for path in paths {
                let name = (path as NSString).lastPathComponent
                // index.html is a site's entry page, not a design; anything else can be hidden from the right-click menu
                if (name as NSString).deletingPathExtension.lowercased() == "index" || skip.contains(path) || inHiddenDir(path, hd) { continue }
                let attrs = try? fm.attributesOfItem(atPath: path)
                let rel = path.dropFirst(root.count).split(separator: "/")
                out.append(["path": path, "name": name, "project": rel.count > 1 ? String(rel[0]) : rootURL.lastPathComponent,
                            "mtime": ((attrs?[.modificationDate] as? Date) ?? .distantPast).timeIntervalSince1970,
                            "size": (attrs?[.size] as? Int) ?? 0, "pinned": pinned.contains(path)])
                if out.count >= 6000 { return out }
            }
        }
        return out
    }

    private let skipDirs: Set<String> = ["node_modules", "build", "dist", "venv", ".venv", "env", "site-packages", "__pycache__", "Pods", "DerivedData", "Library", ".Trash"]
    private func skipped(_ path: String, _ root: String) -> Bool {
        for c in path.dropFirst(root.count).split(separator: "/").dropLast() {
            let d = String(c)
            if d.hasPrefix(".") || skipDirs.contains(d) || d.hasSuffix("_files") || d.hasSuffix(".app") || d.hasSuffix(".xcodeproj") { return true }
        }
        return false
    }
    /// Spotlight already knows every .html file, so this answers in milliseconds without walking the folder.
    private func spotlight(_ root: String) -> [String] {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
        p.arguments = ["-0", "-onlyin", root, "kMDItemFSName == '*.html'c || kMDItemFSName == '*.htm'c"]
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return data.split(separator: 0).compactMap { String(data: $0, encoding: .utf8) }.filter { !skipped($0, root) }
    }
    private func walk(_ root: String, _ prune: [String]) -> [String] {
        var args = [root, "-maxdepth", "10", "("]
        for (i, n) in prune.enumerated() { if i > 0 { args.append("-o") }; args += ["-name", n] }
        args += [")", "-not", "-path", root, "-prune", "-o", "-type", "f", "(", "-iname", "*.html", "-o", "-iname", "*.htm", ")", "-print0"]
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/find"); p.arguments = args
        let pipe = Pipe(); p.standardOutput = pipe; p.standardError = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return data.split(separator: 0).compactMap { String(data: $0, encoding: .utf8) }
    }
}

/// Renders HTML files to small cached JPEGs for the Design tab: one picture per card, and a strip of pictures per file for its
/// section thumbnails. Nothing here runs unless the page asks, jobs run strictly one at a time in a hidden web view (its own process),
/// and a picture is reused until the file's modification date changes.
final class SnapshotQueue: NSObject, WKNavigationDelegate, WKUIDelegate {
    private struct Job { let id: String; let path: String; let secs: [[String: Any]]?; var cbs: [(Any?) -> Void]; var keep = false }
    private var attempt = 0                                  // bumps for every load, so late callbacks from an earlier one are ignored
    private var progressed = false                           // this load has produced at least one new picture
    private let maxFails = 2, failKey = "designThumbFails"
    private let size = CGSize(width: 900, height: 590)      // same shape as a card (height = .655 × width)
    private let dir = NSHomeDirectory() + "/Library/Caches/NotchBox/design-thumbs"
    private let io = DispatchQueue(label: "notchbox.design.thumbs", qos: .utility)
    private var pending: [Job] = []                          // newest request first
    private var running: Job?
    private var window: NSWindow?
    private var web: WKWebView?
    private var timeout: DispatchWorkItem?

    private func hash(_ s: String) -> String { SHA256.hash(data: Data(s.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined() }
    private func mtime(_ path: String) -> Double {
        ((try? FileManager.default.attributesOfItem(atPath: path))?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
    }
    private func dataURL(_ file: String) -> String? {
        FileManager.default.contents(atPath: file).map { "data:image/jpeg;base64," + $0.base64EncodedString() }
    }
    // Cache files are named by the design's path and modified time: "<hash(path)>-<mtime>.jpg" for the card picture and
    // "s-<hash(path)>-<mtime>-<hash(section)>.jpg" for a section picture. A new save deletes every older copy for that design.
    private func cardFile(_ path: String, _ mt: Double? = nil) -> String { dir + "/" + hash(path) + "-" + String(Int(mt ?? mtime(path))) + ".jpg" }
    private func secFile(_ path: String, _ s: [String: Any], _ mt: Double) -> String {
        dir + "/s-" + hash(path) + "-" + String(Int(mt)) + "-" + hash("\(s["page"] ?? "")|\(s["x"] ?? 0)|\(s["y"] ?? 0)") + ".jpg"
    }
    /// Delete this design's cached pictures except the ones for `keep` (its current modified time).
    private func pruneOld(_ path: String, keep mt: Double) {
        let hp = hash(path), cur = String(Int(mt)), fm = FileManager.default
        for f in (try? fm.contentsOfDirectory(atPath: dir)) ?? [] {
            let isCard = f.hasPrefix(hp + "-"), isSec = f.hasPrefix("s-" + hp + "-")
            guard isCard || isSec else { continue }
            let keepIt = isCard ? f.hasPrefix(hp + "-" + cur + ".") : f.hasPrefix("s-" + hp + "-" + cur + "-")
            if !keepIt { try? fm.removeItem(atPath: dir + "/" + f) }
        }
    }

    // ── Files that get stuck: after two timed-out loads a file is left alone until it changes ──
    private func fails(_ path: String, _ mt: Int) -> Int {
        guard let r = (UserDefaults.standard.dictionary(forKey: failKey)?[path]) as? [Int], r.count == 2, r[0] == mt else { return 0 }
        return r[1]
    }
    private func setFails(_ path: String, _ rec: [Int]?) {
        var d = UserDefaults.standard.dictionary(forKey: failKey) ?? [:]
        if rec == nil && d[path] == nil { return }
        d[path] = rec; UserDefaults.standard.set(d, forKey: failKey)
    }
    private func isBad(_ path: String) -> Bool { fails(path, Int(mtime(path))) >= maxFails }

    // ── Background upkeep: every indexed design gets a picture when it is first seen, and a new one whenever it changes ──
    private var bg: [String] = []          // designs still to photograph, newest first; the page's own requests always go first
    /// A design was added or edited: photograph it next (ahead of the rest of the background list).
    func touch(_ path: String) {
        DispatchQueue.main.async { self.bg.removeAll { $0 == path }; self.bg.insert(path, at: 0); self.next() }
    }
    /// A design was deleted or moved away: drop its pictures.
    func forget(_ path: String) {
        io.async {
            let hp = self.hash(path), fm = FileManager.default
            for f in (try? fm.contentsOfDirectory(atPath: self.dir)) ?? [] where f.hasPrefix(hp + "-") || f.hasPrefix("s-" + hp + "-") { try? fm.removeItem(atPath: self.dir + "/" + f) }
        }
    }
    /// Called after each scan with every design's path and modified time.
    func sync(_ files: [(path: String, mtime: Double)]) {
        io.async {
            guard !files.isEmpty else { return }
            let fm = FileManager.default, known = Set(files.map { self.hash($0.path) })
            // pictures of designs that no longer exist (or were hidden) go away
            for f in (try? fm.contentsOfDirectory(atPath: self.dir)) ?? [] {
                guard f.hasSuffix(".jpg") else { continue }
                let body = f.hasPrefix("s-") ? String(f.dropFirst(2)) : f
                if !known.contains(String(body.prefix(24))) { try? fm.removeItem(atPath: self.dir + "/" + f) }
            }
            let todo = files.sorted { $0.mtime > $1.mtime }.filter { !fm.fileExists(atPath: self.cardFile($0.path, $0.mtime)) }.map { $0.path }
            DispatchQueue.main.async { self.bg = todo; self.next() }
        }
    }

    /// A card picture (reply: data URL, "bad" for a file that gets stuck, or nil).
    func request(_ path: String, _ cb: @escaping (String?) -> Void) {
        io.async {
            if self.isBad(path) { cb("bad"); return }
            if let u = self.dataURL(self.cardFile(path)) { cb(u); return }
            self.enqueue(Job(id: path, path: path, secs: nil, cbs: [{ cb($0 as? String) }]))
        }
    }
    /// Is this file safe to load live? Yes once its card picture exists; an unseen file is photographed first.
    func check(_ path: String, _ cb: @escaping (Bool) -> Void) {
        io.async {
            if self.isBad(path) { cb(false); return }
            if FileManager.default.fileExists(atPath: self.cardFile(path)) { cb(true); return }
            self.enqueue(Job(id: path, path: path, secs: nil, cbs: [{ _ in cb(!self.isBad(path)) }], keep: true))
        }
    }
    /// One picture per section of a file (reply: array of data URLs, null where one failed).
    func requestSections(_ path: String, _ secs: [[String: Any]], _ cb: @escaping ([Any]?) -> Void) {
        io.async {
            if self.isBad(path) { cb(nil); return }
            let mt = self.mtime(path), cached = secs.map { self.dataURL(self.secFile(path, $0, mt)) }
            if !cached.contains(where: { $0 == nil }) { cb(cached.map { $0 as Any }); return }
            self.enqueue(Job(id: "sec:" + path, path: path, secs: secs, cbs: [{ cb($0 as? [Any]) }]))
        }
    }
    private func enqueue(_ job: Job) {
        DispatchQueue.main.async {
            self.bg.removeAll { $0 == job.path }
            if self.running?.id == job.id { self.running!.cbs += job.cbs; return }
            if let i = self.pending.firstIndex(where: { $0.id == job.id }) { var e = self.pending.remove(at: i); e.cbs += job.cbs; e.keep = e.keep || job.keep; self.pending.insert(e, at: 0) }
            else { self.pending.insert(job, at: 0) }
            self.next()
        }
    }
    /// The page no longer needs it: drop it from the queue (a render already in progress is left to finish).
    func cancel(_ id: String) {
        DispatchQueue.main.async {
            if let i = self.pending.firstIndex(where: { $0.id == id && !$0.keep }) { self.pending.remove(at: i).cbs.forEach { $0(nil) } }
        }
    }
    /// Every load gets its own web view, and its process is killed afterwards. Asking a page that is stuck in a script to
    /// navigate away does nothing, so without the kill it would keep a CPU core busy for as long as the app runs.
    private func dropWeb() {
        guard let w = web else { return }
        w.navigationDelegate = nil; w.uiDelegate = nil
        let kill = NSSelectorFromString("_killWebContentProcessAndResetState")
        if w.responds(to: kill) { w.perform(kill) } else { NSLog("design thumbs: cannot kill the web process") }
        window?.contentView = nil; window?.close(); window = nil; web = nil
    }

    private func ensureWeb() -> WKWebView {
        if let w = web { return w }
        let cfg = WKWebViewConfiguration()
        cfg.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        let w = WKWebView(frame: CGRect(origin: .zero, size: size), configuration: cfg)
        w.navigationDelegate = self; w.uiDelegate = self
        let win = NSWindow(contentRect: CGRect(x: -30000, y: -30000, width: size.width, height: size.height), styleMask: .borderless, backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false; win.ignoresMouseEvents = true; win.contentView = w; win.orderBack(nil)
        window = win; web = w
        return w
    }
    private func next() {
        guard running == nil else { return }
        var job: Job
        if !pending.isEmpty { job = pending.removeFirst() }
        else {
            var found: Job?
            while found == nil, !bg.isEmpty {
                let p = bg.removeFirst()
                if FileManager.default.fileExists(atPath: p), !FileManager.default.fileExists(atPath: cardFile(p)), !isBad(p) { found = Job(id: p, path: p, secs: nil, cbs: []) }
            }
            guard let j = found else { return }
            job = j
        }
        running = job; attempt += 1; progressed = false
        ensureWeb().loadFileURL(URL(fileURLWithPath: job.path), allowingReadAccessTo: URL(fileURLWithPath: "/"))
        let t = DispatchWorkItem { [weak self] in self?.stuck() }
        timeout = t; DispatchQueue.main.asyncAfter(deadline: .now() + (job.secs == nil ? 10 : 25), execute: t)
    }
    private func finish(_ result: Any?) {
        timeout?.cancel(); timeout = nil
        let cbs = running?.cbs ?? []
        running = nil
        cbs.forEach { $0(result) }
        dropWeb()
        next()
    }
    /// The load ran out of time (or its process died). The first time it goes to the back of the queue; the second time it is marked bad.
    private func stuck() {
        guard let job = running else { return }
        if progressed { finish(nil); return }      // pictures were coming through: a long file, not a stuck one
        let mt = Int(mtime(job.path)), n = fails(job.path, mt) + 1
        setFails(job.path, [mt, n])
        if n >= maxFails { finish(job.secs == nil ? "bad" : nil); return }
        timeout?.cancel(); timeout = nil; running = nil
        dropWeb(); pending.append(job); next()
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { stuck() }
    private func jpeg(_ img: NSImage?) -> Data? {
        guard let t = img?.tiffRepresentation, let rep = NSBitmapImageRep(data: t) else { return nil }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.7])
    }
    private func save(_ jpg: Data, _ file: String) {
        io.async { try? FileManager.default.createDirectory(atPath: self.dir, withIntermediateDirectories: true); try? jpg.write(to: URL(fileURLWithPath: file)) }
    }
    func webView(_ w: WKWebView, didFinish navigation: WKNavigation!) {
        guard let job = running else { return }
        let n = attempt
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in      // let fonts, images and first scripts settle
            guard let self = self, self.running != nil, self.attempt == n else { return }
            if let secs = job.secs { self.shootSections(w, job, secs) } else { self.shootCard(w, job) }
        }
    }
    private func shootCard(_ w: WKWebView, _ job: Job) {
        let cfg = WKSnapshotConfiguration(); cfg.rect = CGRect(origin: .zero, size: size); cfg.snapshotWidth = 360
        let n = attempt
        w.takeSnapshot(with: cfg) { img, _ in
            guard self.running != nil, self.attempt == n else { return }
            guard let jpg = self.jpeg(img) else { self.finish(nil); return }
            let mt = self.mtime(job.path)
            self.setFails(job.path, nil)
            self.save(jpg, self.cardFile(job.path, mt)); self.io.async { self.pruneOld(job.path, keep: mt) }
            self.finish("data:image/jpeg;base64," + jpg.base64EncodedString())
        }
    }
    /// One load of the file, then for each section: show it (click its page tab, or scroll to it), wait a beat, take a picture of that region.
    private func shootSections(_ w: WKWebView, _ job: Job, _ secs: [[String: Any]]) {
        let mt = mtime(job.path), n = attempt
        var out = [Any](repeating: NSNull(), count: secs.count)
        func step(_ i: Int) {
            guard self.running != nil, self.attempt == n else { return }
            if i >= secs.count { self.io.async { self.pruneOld(job.path, keep: mt) }; self.finish(out); return }
            let file = self.secFile(job.path, secs[i], mt)
            if let u = self.dataURL(file) { out[i] = u; step(i + 1); return }
            let page = (secs[i]["page"] as? String) ?? "", x = (secs[i]["x"] as? Double) ?? 0, y = (secs[i]["y"] as? Double) ?? 0
            let pj = (try? JSONSerialization.data(withJSONObject: [page], options: [])).flatMap { String(data: $0, encoding: .utf8) } ?? "[\"\"]"
            let js = "(function(p){if(p){var b=[].slice.call(document.querySelectorAll('[data-page]')).filter(function(e){return e.dataset.page===p})[0];b&&b.click()}window.scrollTo(\(max(0, x - 20)),\(max(0, y - 15)))})(\(pj)[0])"
            w.evaluateJavaScript(js) { _, _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + (page.isEmpty ? 0.12 : 0.4)) {
                    guard self.running != nil, self.attempt == n else { return }
                    let cfg = WKSnapshotConfiguration(); cfg.rect = CGRect(x: 0, y: 0, width: 540, height: 290); cfg.snapshotWidth = 240
                    w.takeSnapshot(with: cfg) { img, _ in
                        guard self.running != nil, self.attempt == n else { return }
                        if let jpg = self.jpeg(img) { self.progressed = true; self.save(jpg, file); out[i] = "data:image/jpeg;base64," + jpg.base64EncodedString() }
                        step(i + 1)
                    }
                }
            }
        }
        step(0)
    }
    func webView(_ w: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finish(nil) }
    func webView(_ w: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { finish(nil) }
    func webView(_ w: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) { completionHandler() }
    func webView(_ w: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) { completionHandler(false) }
    func webView(_ w: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) { completionHandler(nil) }
}
