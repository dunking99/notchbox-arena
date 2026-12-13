import AppKit
import WebKit
import Quartz

@main
enum Main {
    static func main() {
        if CommandLine.arguments.contains("--statusline") { Config.shared.load(); StatusLine.run(); return }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var notch: NotchController?
    func applicationDidFinishLaunching(_ notification: Notification) {
        Config.shared.load()
        Clipboard.shared.start()
        notch = NotchController()
    }
}

/// `NotchBox --statusline` is a Claude Code status-line command: it saves rate_limits for the notch and prints a line.
enum StatusLine {
    static func run() {
        let input = FileHandle.standardInput.readDataToEndOfFile()
        let obj = (try? JSONSerialization.jsonObject(with: input)) as? JSON ?? [:]
        let limits = obj["rate_limits"] as? JSON
        if let limits, let data = try? JSONSerialization.data(withJSONObject: ["rate_limits": limits, "ts": Date().timeIntervalSince1970] as JSON) {
            try? data.write(to: URL(fileURLWithPath: expand(cfg.statusLineFile)), options: .atomic)
        }
        let model = (obj["model"] as? JSON)?["display_name"] as? String ?? "Claude"
        func pct(_ key: String) -> String {
            guard let v = (limits?[key] as? JSON)?["used_percentage"] as? Double else { return "–" }
            return "\(Int(v.rounded()))%"
        }
        print("\(model) · 5h \(pct("five_hour")) · week \(pct("seven_day"))")
    }
}

// MARK: - The notch panel

final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Content view: hover tracking, drags over the collapsed notch, and keeping the web view pinned top-centre.
final class HoverView: NSView {
    var onEnter: (() -> Void)?, onExit: (() -> Void)?, onDragEnter: (() -> Void)?, onResize: (() -> Void)?
    var onDrop: ((NSPasteboard) -> Void)?
    override init(frame: NSRect) { super.init(frame: frame); registerForDraggedTypes(DropWebView.types) }
    required init?(coder: NSCoder) { return nil }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self, userInfo: nil))
    }
    override func mouseEntered(with event: NSEvent) { onEnter?() }
    override func mouseExited(with event: NSEvent) { onExit?() }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { onDragEnter?(); return .copy }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool { onDrop?(sender.draggingPasteboard); return true }
    override func resizeSubviews(withOldSize oldSize: NSSize) { super.resizeSubviews(withOldSize: oldSize); onResize?() }
}

/// The web view takes file drops natively (so we get real paths) and can start a native drag of Tray files.
final class DropWebView: WKWebView {
    static let types: [NSPasteboard.PasteboardType] = [.fileURL, .URL, .string, .png, .tiff]
    var onDragState: ((Bool, Int) -> Void)?
    var onDrop: ((NSPasteboard) -> Void)?
    var lastMouseEvent: NSEvent?
    private(set) var isDraggingOut = false
    private let source = DragSource()

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes(Self.types)
        source.onEnd = { [weak self] in self?.isDraggingOut = false }
    }
    required init?(coder: NSCoder) { return nil }

    private func ours(_ info: NSDraggingInfo?) -> Bool { (info?.draggingSource as AnyObject?) === source }
    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if ours(sender) { return [] }
        onDragState?(true, sender.numberOfValidItemsForDrop)
        return .copy
    }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { ours(sender) ? [] : .copy }
    override func draggingExited(_ sender: NSDraggingInfo?) { if !ours(sender) { onDragState?(false, 0) } }
    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool { !ours(sender) }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        onDragState?(false, 0)
        onDrop?(sender.draggingPasteboard)
        return true
    }
    override func concludeDragOperation(_ sender: NSDraggingInfo?) {}

    /// Called when the page reports a drag on Tray items; uses the last real mouse-drag event as the drag origin.
    func beginFileDrag(_ urls: [URL]) {
        guard !urls.isEmpty, let event = lastMouseEvent else { return }
        let p = convert(event.locationInWindow, from: nil)
        let items: [NSDraggingItem] = urls.enumerated().map { i, url in
            let item = NSDraggingItem(pasteboardWriter: url as NSURL)
            let o = CGFloat(min(i, 4)) * 5
            item.setDraggingFrame(NSRect(x: p.x - 24 + o, y: p.y - 24 - o, width: 48, height: 48), contents: NSWorkspace.shared.icon(forFile: url.path))
            return item
        }
        isDraggingOut = true
        _ = beginDraggingSession(with: items, event: event, source: source)
    }
}

final class DragSource: NSObject, NSDraggingSource {
    var onEnd: (() -> Void)?
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) { onEnd?() }
}

final class NotchController: NSObject {
    static let W: CGFloat = 800, maxH: CGFloat = 480
    let panel: NotchPanel
    let root: HoverView
    let web: DropWebView
    let bridge: Bridge
    let blur = NSVisualEffectView()
    private(set) var expanded = false
    private var pageHeight: CGFloat = 376
    private var collapseTimer: Timer?
    private var mouseMonitor: Any?
    var notchWidth: CGFloat { Self.notchWidth(Self.screen()) }

    override init() {
        let b = Bridge()
        let ucc = WKUserContentController()
        ucc.addScriptMessageHandler(b, contentWorld: .page, name: "nb")
        ucc.addUserScript(WKUserScript(source: "document.documentElement.classList.add('app');window.NB_ENV={native:true};", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let conf = WKWebViewConfiguration()
        conf.userContentController = ucc
        conf.preferences.setValue(true, forKey: "developerExtrasEnabled")
        bridge = b
        web = DropWebView(frame: NSRect(x: 0, y: 0, width: Self.W, height: Self.maxH), configuration: conf)
        panel = NotchPanel(contentRect: NSRect(x: 0, y: 0, width: 200, height: 32), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        root = HoverView(frame: NSRect(x: 0, y: 0, width: 200, height: 32))
        super.init()

        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.contentView = root

        // Native blur behind the transparent page; the page paints the sky tint, rim, highlight and black strip.
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.maskImage = Self.mask(radius: 28)
        blur.frame = root.bounds
        blur.autoresizingMask = [.width, .height]
        blur.isHidden = true
        root.addSubview(blur)

        web.setValue(false, forKey: "drawsBackground")
        if #available(macOS 13.3, *) { web.isInspectable = true }
        root.addSubview(web)
        layoutWeb()

        root.onEnter = { [weak self] in self?.hoverIn() }
        root.onExit = { [weak self] in self?.hoverOut() }
        root.onDragEnter = { [weak self] in self?.expand(tab: "tray") }
        root.onDrop = { [weak self] pb in self?.bridge.tray.add(from: pb) }
        root.onResize = { [weak self] in self?.layoutWeb() }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged]) { [weak self] e in self?.web.lastMouseEvent = e; return e }
        NotificationCenter.default.addObserver(self, selector: #selector(reposition), name: NSApplication.didChangeScreenParametersNotification, object: nil)

        bridge.attach(web: web, notch: self)
        applyStyle(cfg.style)
        loadUI()
        panel.setFrame(frame(expanded: false), display: true)
        panel.orderFrontRegardless()
    }

    static func screen() -> NSScreen { NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens[0] }
    static func notchWidth(_ s: NSScreen) -> CGFloat {
        guard let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea else { return 186 }
        return max(120, s.frame.width - l.width - r.width)
    }
    func frame(expanded e: Bool) -> NSRect {
        let s = Self.screen(), f = s.frame
        if e { return NSRect(x: f.midX - Self.W / 2, y: f.maxY - pageHeight, width: Self.W, height: pageHeight) }
        let w = Self.notchWidth(s), h = max(s.safeAreaInsets.top, 24)
        return NSRect(x: f.midX - w / 2, y: f.maxY - h, width: w, height: h)
    }
    private func layoutWeb() {
        let b = root.bounds
        web.frame = NSRect(x: (b.width - Self.W) / 2, y: b.height - Self.maxH, width: Self.W, height: Self.maxH)
    }

    func expand(tab: String? = nil) {
        collapseTimer?.invalidate()
        if let tab { bridge.push("nav", ["tab": tab]) }
        guard !expanded else { return }
        expanded = true
        Config.shared.reloadIfChanged()
        blur.isHidden = false
        animate(to: frame(expanded: true), duration: 0.26)
        bridge.setOpen(true)
    }
    func collapse() {
        guard expanded else { return }
        expanded = false
        collapseTimer?.invalidate()
        bridge.setOpen(false)
        if panel.isKeyWindow { panel.orderOut(nil); panel.orderFrontRegardless() }   // hand the keyboard back
        animate(to: frame(expanded: false), duration: 0.2) { [weak self] in if self?.expanded == false { self?.blur.isHidden = true } }
    }
    func setPageHeight(_ h: CGFloat) {
        pageHeight = min(Self.maxH, max(160, h))
        if expanded { animate(to: frame(expanded: true), duration: 0.22) }
    }
    func applyStyle(_ style: String) {
        let dark = style == "dark"
        blur.material = dark ? .hudWindow : .popover
        blur.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    }
    private func animate(to r: NSRect, duration: TimeInterval, done: (() -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = duration
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.32, 0.72, 0.2, 1)
            self.panel.animator().setFrame(r, display: true)
        }, completionHandler: { [weak self] in self?.panel.invalidateShadow(); done?() })
    }
    private func hoverIn() { collapseTimer?.invalidate(); if !expanded { expand() } }
    private func hoverOut() {
        guard expanded, !bridge.holdOpen, !web.isDraggingOut else { return }
        collapseTimer?.invalidate()
        collapseTimer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: false) { [weak self] _ in
            guard let self else { return }
            if NSMouseInRect(NSEvent.mouseLocation, self.panel.frame, false) || QuickLook.shared.isVisible || self.bridge.sharingActive || self.web.isDraggingOut { return }
            self.collapse()
        }
    }
    private func loadUI() {
        var candidates: [URL] = []
        if let p = cfg.uiPath, !p.isEmpty { candidates.append(URL(fileURLWithPath: expand(p))) }
        if let b = Bundle.main.url(forResource: "index", withExtension: "html") { candidates.append(b) }
        guard let url = candidates.first(where: { FileManager.default.fileExists(atPath: $0.path) }) else {
            web.loadHTMLString("<body style='font:13px -apple-system;color:#fff;background:#000;padding:44px 24px'>index.html not found. Put it in Resources/ and rebuild, or set uiPath in config.json.</body>", baseURL: nil)
            return
        }
        web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }
    @objc private func reposition() { panel.setFrame(frame(expanded: expanded), display: true) }

    /// Rounded-bottom mask for the blur (flat top so the panel meets the screen edge like the notch).
    static func mask(radius r: CGFloat) -> NSImage {
        let side = r * 2 + 2
        let img = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let p = NSBezierPath()
            p.move(to: NSPoint(x: 0, y: rect.maxY))
            p.line(to: NSPoint(x: rect.maxX, y: rect.maxY))
            p.line(to: NSPoint(x: rect.maxX, y: r))
            p.appendArc(withCenter: NSPoint(x: rect.maxX - r, y: r), radius: r, startAngle: 0, endAngle: 270, clockwise: true)
            p.line(to: NSPoint(x: r, y: 0))
            p.appendArc(withCenter: NSPoint(x: r, y: r), radius: r, startAngle: 270, endAngle: 180, clockwise: true)
            p.close()
            NSColor.black.setFill()
            p.fill()
            return true
        }
        img.capInsets = NSEdgeInsets(top: 1, left: r, bottom: r, right: r)
        img.resizingMode = .stretch
        return img
    }
}

/// Quick Look for Tray items.
final class QuickLook: NSObject, QLPreviewPanelDataSource {
    static let shared = QuickLook()
    private var urls: [URL] = []
    var isVisible: Bool { QLPreviewPanel.sharedPreviewPanelExists() && QLPreviewPanel.shared().isVisible }
    func show(_ urls: [URL]) {
        guard !urls.isEmpty, let panel = QLPreviewPanel.shared() else { return }
        self.urls = urls
        panel.dataSource = self
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 4)
        panel.reloadData()
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }
    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int { urls.count }
    func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> QLPreviewItem! { urls[index] as NSURL }
}
