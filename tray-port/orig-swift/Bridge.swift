import AppKit
import WebKit

typealias JSON = [String: Any]
typealias Reply = (Any?) -> Void

extension Dictionary where Key == String, Value == Any {
    func str(_ k: String) -> String? { self[k] as? String }
    func num(_ k: String) -> Double? { (self[k] as? NSNumber)?.doubleValue }
    func bool(_ k: String) -> Bool? { (self[k] as? NSNumber)?.boolValue }
    func strs(_ k: String) -> [String] { self[k] as? [String] ?? [] }
}

/// The page calls window.webkit.messageHandlers.nb.postMessage({cmd, args}) and gets a Promise back.
/// Swift pushes live data with NB.push(topic, data). Timers run only while the panel is open.
final class Bridge: NSObject, WKScriptMessageHandlerWithReply, NSSharingServicePickerDelegate {
    weak var web: DropWebView?
    weak var notch: NotchController?
    var holdOpen = false
    var sharingActive = false
    let home = HomeData()
    let projects = Projects()
    let tray = Tray()
    private var timers: [Timer] = []
    private var routes: [String: (JSON, @escaping Reply) -> Void] = [:]

    func attach(web: DropWebView, notch: NotchController) {
        self.web = web
        self.notch = notch
        web.onDragState = { [weak self] active, count in
            self?.push("drag", ["active": active, "count": count])
            if active { self?.notch?.expand(tab: "tray") }
        }
        web.onDrop = { [weak self] pb in self?.tray.add(from: pb) }
        tray.onChange = { [weak self] in self?.pushTray() }
        Clipboard.shared.onChange = { [weak self] in if self?.notch?.expanded == true { self?.pushClips() } }
        registerRoutes()
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage, replyHandler: @escaping (Any?, String?) -> Void) {
        guard let body = message.body as? JSON, let cmd = body["cmd"] as? String else { return replyHandler(nil, "Bad message") }
        guard let route = routes[cmd] else { return replyHandler(nil, "Unknown command \(cmd)") }
        route(body["args"] as? JSON ?? [:]) { value in
            let safe = Bridge.clean(value)
            if Thread.isMainThread { replyHandler(safe, nil) } else { DispatchQueue.main.async { replyHandler(safe, nil) } }
        }
    }

    func push(_ topic: String, _ payload: Any) {
        let run = { [weak self] in
            guard let web = self?.web,
                  let data = try? JSONSerialization.data(withJSONObject: Bridge.clean(payload), options: [.fragmentsAllowed]),
                  let json = String(data: data, encoding: .utf8) else { return }
            web.evaluateJavaScript("window.NB&&NB.push('\(topic)',\(json))", completionHandler: nil)
        }
        if Thread.isMainThread { run() } else { DispatchQueue.main.async(execute: run) }
    }

    /// Makes any value JSON-safe (optionals, NaN, dates, URLs).
    static func clean(_ value: Any?) -> Any {
        guard let value else { return NSNull() }
        let m = Mirror(reflecting: value)
        if m.displayStyle == .optional { return m.children.first.map { clean($0.value) } ?? NSNull() }
        switch value {
        case let d as Double: return d.isFinite ? d : NSNull()
        case let f as CGFloat: return f.isFinite ? Double(f) : NSNull()
        case let date as Date: return date.timeIntervalSince1970 * 1000
        case let url as URL: return url.path
        case let a as [Any]: return a.map { clean($0) }
        case let d as [String: Any]: return d.mapValues { clean($0) }
        default: return value
        }
    }

    func setOpen(_ open: Bool) {
        timers.forEach { $0.invalidate() }
        timers = []
        guard open else { return }
        fast(); medium(); slow()
        pushTray(); pushClips(); push("projects", projects.summaries())
        let make = { (s: TimeInterval, f: @escaping () -> Void) -> Timer in
            let t = Timer(timeInterval: s, repeats: true) { _ in f() }
            RunLoop.main.add(t, forMode: .common)
            return t
        }
        timers = [make(1) { [weak self] in self?.fast() }, make(10) { [weak self] in self?.medium() }, make(20) { [weak self] in self?.slow() }]
    }
    private func fast() {            // once a second
        push("spotify", Spotify.state())
        push("system", home.system())
        push("net", home.network())
        home.vpn { [weak self] in self?.push("vpn", $0) }
    }
    private func medium() {          // usage files change slowly; the endpoint limits itself further
        home.usage { [weak self] in self?.push("usage", $0) }
    }
    private func slow() {            // every 20 seconds: devices, servers, git attention counts
        home.devices { [weak self] in self?.push("devices", $0) }
        home.servers { [weak self] in self?.push("servers", $0) }
        projects.refreshAttention { [weak self] in self?.push("projects", $0) }
    }
    func pushTray() { push("tray", ["items": tray.list()]) }
    func pushClips() { push("clips", Clipboard.shared.snapshot()) }

    private func share(_ a: JSON) -> Any? {
        guard let web, let r = a["rect"] as? JSON else { return nil }
        let urls = tray.urls(a.strs("ids"))
        guard !urls.isEmpty else { return nil }
        let x = r.num("x") ?? 0, y = r.num("y") ?? 0, w = r.num("w") ?? 28, h = r.num("h") ?? 28
        let rect = NSRect(x: x, y: web.isFlipped ? y : web.bounds.height - y - h, width: w, height: h)
        let picker = NSSharingServicePicker(items: urls)
        picker.delegate = self
        sharingActive = true
        picker.show(relativeTo: rect, of: web, preferredEdge: .minY)
        return true
    }
    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) { sharingActive = false }

    private func registerRoutes() {
        func on(_ name: String, _ fn: @escaping (JSON, @escaping Reply) -> Void) { routes[name] = fn }
        func now(_ name: String, _ fn: @escaping (JSON) -> Any?) { routes[name] = { a, reply in reply(fn(a)) } }

        now("ui.ready") { [weak self] _ in
            if self?.notch?.expanded == true { DispatchQueue.main.async { self?.setOpen(true) } }   // page reloaded while open
            return ["notch": self?.notch?.notchWidth ?? 186, "style": cfg.style] as JSON
        }
        now("ui.resize") { [weak self] a in self?.notch?.setPageHeight(CGFloat(a.num("height") ?? 376)); return true }
        now("ui.style") { [weak self] a in let s = a.str("style") ?? "clear"; Config.shared.update { $0.style = s }; self?.notch?.applyStyle(s); return true }
        now("ui.collapse") { [weak self] _ in self?.notch?.collapse(); return true }
        now("ui.hold") { [weak self] a in self?.holdOpen = a.bool("on") ?? false; return true }

        now("spotify.playpause") { _ in Spotify.send("playpause") }
        now("spotify.next") { _ in Spotify.send("next track") }
        now("spotify.previous") { _ in Spotify.send("previous track") }
        now("spotify.seek") { a in Spotify.send("set player position to \(a.num("position") ?? 0)") }

        on("vpn.toggle") { [weak self] a, reply in self?.home.vpnToggle(connect: a.bool("connect") ?? true, done: reply) }
        now("wifi.request") { [weak self] _ in self?.home.wifi.request(); return ["message": "macOS will ask for Location access"] }

        now("projects.list") { [weak self] _ in self?.projects.summaries() }
        now("project.open") { [weak self] a in self?.projects.action(path: a.str("path") ?? "", id: a.str("id"), target: a.str("target") ?? "", sessionId: a.str("sessionId")) }
        on("sessions.list") { [weak self] a, reply in self?.projects.sessions(path: a.str("path"), limit: Int(a.num("limit") ?? 50), done: reply) }
        on("fs.list") { [weak self] a, reply in self?.projects.list(a.str("path") ?? "", done: reply) }
        on("fs.preview") { a, reply in Projects.preview(a.str("path") ?? "", done: reply) }
        on("fs.search") { [weak self] a, reply in self?.projects.search(root: a.str("root") ?? "", query: a.str("query") ?? "", done: reply) }
        now("fs.open") { a in Projects.open(path: a.str("path") ?? "", target: a.str("target") ?? "editor") }
        on("project.storage") { [weak self] a, reply in self?.projects.storage(a.str("path") ?? "", done: reply) }

        now("tray.remove") { [weak self] a in self?.tray.remove(a.strs("ids")) }
        now("tray.clear") { [weak self] _ in self?.tray.clear() }
        now("tray.open") { [weak self] a in self?.tray.open(a.strs("ids")) }
        now("tray.reveal") { [weak self] a in self?.tray.reveal(a.strs("ids")) }
        now("tray.copyPath") { [weak self] a in self?.tray.copyPaths(a.strs("ids")) }
        now("tray.airdrop") { [weak self] a in self?.tray.airdrop(a.strs("ids")) }
        now("tray.share") { [weak self] a in self?.share(a) }
        now("tray.quicklook") { [weak self] a in QuickLook.shared.show(self?.tray.urls(a.strs("ids")) ?? []); return true }
        now("tray.dragOut") { [weak self] a in self?.web?.beginFileDrag(self?.tray.urls(a.strs("ids")) ?? []); return true }
        on("tray.preview") { [weak self] a, reply in self?.tray.preview(a.str("id") ?? "", done: reply) }
        on("tray.convert") { [weak self] a, reply in self?.tray.convert(a.strs("ids"), to: a.str("format") ?? "png", done: reply) }
        on("tray.pdf") { [weak self] a, reply in self?.tray.makePDF(a.strs("ids"), done: reply) }
        on("tray.zip") { [weak self] a, reply in self?.tray.zip(a.strs("ids"), done: reply) }

        now("clip.copy") { a in Clipboard.shared.copy(a.str("id") ?? "") ? ["message": "Copied to the clipboard"] : ["message": "That entry is gone"] }
        now("clip.paste") { [weak self] a in Clipboard.shared.paste(a.str("id") ?? "") { self?.notch?.collapse() } }
        now("clip.pin") { a in Clipboard.shared.pin(a.str("id") ?? "", a.bool("pinned") ?? true); return true }
        now("clip.delete") { a in Clipboard.shared.delete(a.str("id") ?? ""); return true }
        now("clip.pause") { a in Clipboard.shared.paused = a.bool("paused") ?? false; return true }
        now("clip.clear") { _ in Clipboard.shared.clearUnpinned(); return ["message": "Cleared everything except pinned entries"] }
    }
}
