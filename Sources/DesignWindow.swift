import AppKit
import WebKit

/// Dev mode: `NotchBox --design-window [path/to/design-page.html]` runs the Design tab in an ordinary window instead of the notch.
/// Same page, same DesignHost (same folders, pins, hidden list, caches). The page is read from the source file, so editing it and
/// pressing Reload needs no rebuild. A command file lets scripts drive it without touching the mouse:
///   ~/Library/Caches/NotchBox/dev/cmd.txt  →  "js <code>" | "shot <png path>" | "reload" | "refresh" | "quit"; the answer lands in out.txt.
final class DesignWindowDelegate: NSObject, NSApplicationDelegate {
    let host = DesignHost()
    let folder = FolderHost()     // so `scripts/dev open ~/NotchBox/folder-page.html` runs the Folder page on real data too
    var web: DesignWebView!
    var window: NSWindow!
    var pagePath = NSHomeDirectory() + "/NotchBox/design-page.html"
    let dev = NSHomeDirectory() + "/Library/Caches/NotchBox/dev"
    var timer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        if let a = CommandLine.arguments.drop(while: { $0 != "--design-window" }).dropFirst().first, !a.hasPrefix("--") { pagePath = (a as NSString).expandingTildeInPath }
        let c = WKWebViewConfiguration()
        c.userContentController.addScriptMessageHandler(host, contentWorld: .page, name: "nbd")
        c.userContentController.addScriptMessageHandler(folder, contentWorld: .page, name: "nbf")
        c.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        web = DesignWebView(frame: NSRect(x: 0, y: 0, width: boxW, height: boxH - 1), configuration: c)
        web.setValue(false, forKey: "drawsBackground")
        if #available(macOS 13.3, *) { web.isInspectable = true }          // Safari → Develop menu → this window
        host.web = web; folder.web = web
        let fx = NSVisualEffectView(frame: web.frame)
        fx.material = .underWindowBackground; fx.blendingMode = .behindWindow; fx.state = .active
        fx.autoresizingMask = [.width, .height]; web.autoresizingMask = [.width, .height]
        fx.addSubview(web)
        window = NSWindow(contentRect: web.frame, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "NotchBox · Design (dev)"; window.contentView = fx; window.isReleasedWhenClosed = false
        window.setFrameTopLeftPoint(NSPoint(x: 40, y: (NSScreen.main?.frame.maxY ?? 900) - 60))
        window.orderFrontRegardless()
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in self?.host.refresh() }
        load()
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.host.start() }
        try? FileManager.default.createDirectory(atPath: dev, withIntermediateDirectories: true)
        timer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in self?.poll() }
        let m = NSMenu(); let mi = NSMenuItem(); m.addItem(mi); let sub = NSMenu()
        sub.addItem(withTitle: "Reload page", action: #selector(reloadPage), keyEquivalent: "r").target = self
        sub.addItem(withTitle: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        mi.submenu = sub; NSApp.mainMenu = m
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
    @objc func reloadPage() { load() }
    func load() { web.loadFileURL(URL(fileURLWithPath: pagePath), allowingReadAccessTo: URL(fileURLWithPath: "/")) }

    private func answer(_ s: String) { try? s.write(toFile: dev + "/out.txt", atomically: true, encoding: .utf8) }
    private func poll() {
        let f = dev + "/cmd.txt"
        guard let raw = try? String(contentsOfFile: f, encoding: .utf8) else { return }
        try? FileManager.default.removeItem(atPath: f)
        let cmd = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let sp = cmd.firstIndex(of: " "), op = sp.map { String(cmd[..<$0]) } ?? cmd, arg = sp.map { String(cmd[cmd.index(after: $0)...]) } ?? ""
        switch op {
        case "js":
            // the code is the body of an async function: use `return` to send a value back
            web.callAsyncJavaScript(arg, arguments: [:], in: nil, in: .page) { r in
                switch r {
                case .success(let v):
                    if !(v is NSNull), let d = try? JSONSerialization.data(withJSONObject: v, options: [.fragmentsAllowed]) { self.answer(String(data: d, encoding: .utf8) ?? "") } else { self.answer("null") }
                case .failure(let e): self.answer("ERROR " + e.localizedDescription)
                }
            }
        case "shot":
            web.takeSnapshot(with: nil) { img, _ in
                guard let t = img?.tiffRepresentation, let rep = NSBitmapImageRep(data: t), let png = rep.representation(using: .png, properties: [:]) else { self.answer("ERROR no image"); return }
                try? png.write(to: URL(fileURLWithPath: (arg as NSString).expandingTildeInPath)); self.answer("ok " + arg)
            }
        case "size":
            let v = arg.split(separator: " ").compactMap { Double($0) }
            if v.count == 2 { window.setContentSize(NSSize(width: v[0], height: v[1])); answer("ok") } else { answer("ERROR size W H") }
        case "open":
            web.loadFileURL(URL(fileURLWithPath: (arg as NSString).expandingTildeInPath), allowingReadAccessTo: URL(fileURLWithPath: "/")); answer("ok")
        case "reload": load(); answer("ok")
        case "refresh": host.refresh(); answer("ok")
        case "quit": answer("ok"); NSApp.terminate(nil)
        default: answer("ERROR unknown command")
        }
    }
}
