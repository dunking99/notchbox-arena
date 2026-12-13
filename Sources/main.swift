import AppKit
import WebKit
import IOKit.ps

let boxW: CGFloat = 800      // expanded box size (below the notch)
let boxH: CGFloat = 344      // below the notch strip; total 800x376 with a 32pt notch

// ── Notch look. Change this one line to switch: .clearGlass or .darkVibrancy ──
enum NotchStyle { case clearGlass, darkVibrancy }
let notchStyle: NotchStyle = .clearGlass

struct StyleSpec {
    let material: NSVisualEffectView.Material
    let appearance: NSAppearance.Name
    let radius: CGFloat
    let borderWidth: CGFloat
    let borderColor: NSColor
    let tint: NSColor
    let sheen: Bool
    let tab: NSColor, tabOn: NSColor
}
let spec: StyleSpec = {
    switch notchStyle {
    case .clearGlass:      // design-lab "Clear glass, sky tint"
        return StyleSpec(material: .underWindowBackground, appearance: .aqua, radius: 30,
                         borderWidth: 1, borderColor: NSColor(calibratedWhite: 1, alpha: 0.38),
                         tint: NSColor(calibratedRed: 190/255, green: 222/255, blue: 245/255, alpha: 0.42), sheen: true,
                         tab: NSColor(calibratedRed: 26/255, green: 26/255, blue: 26/255, alpha: 0.6),
                         tabOn: NSColor(calibratedRed: 26/255, green: 26/255, blue: 26/255, alpha: 0.95))
    case .darkVibrancy:    // design-lab "Dark vibrancy"
        return StyleSpec(material: .underWindowBackground, appearance: .darkAqua, radius: 26,
                         borderWidth: 0.5, borderColor: NSColor(calibratedWhite: 1, alpha: 0.24),
                         tint: NSColor(calibratedRed: 26/255, green: 26/255, blue: 30/255, alpha: 0.30), sheen: false,
                         tab: NSColor(calibratedWhite: 1, alpha: 0.56), tabOn: .white)
    }
}()

final class TabButton: NSView {
    let label: NSTextField
    var onClick: (() -> Void)?
    init(_ name: String, frame: NSRect) {
        label = NSTextField(labelWithString: name)
        super.init(frame: frame)
        addSubview(label)
        // DEBUG: thin red line spanning the box width, with its live width in pt.
        wantsLayer = true
        redLine.wantsLayer = true; redLine.layer?.backgroundColor = NSColor.red.cgColor
        addSubview(redLine)
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 8, weight: .medium)
        sizeLabel.textColor = .red
        addSubview(sizeLabel)
    }
    let redLine = NSView()
    // DEBUG: dashed red vertical edge lines (set before layout).
    var edges: [CGFloat] = [] { didSet { needsLayout = true } }   // x positions as fractions of width (0 = left, 1 = right)
    var edgeLayers: [CAShapeLayer] = []
    let sizeLabel = NSTextField(labelWithString: "")
    override func layout() {
        super.layout()
        redLine.frame = NSRect(x: 0, y: 3, width: bounds.width, height: 1)
        edgeLayers.forEach { $0.removeFromSuperlayer() }; edgeLayers = []
        for f in edges {
            let x = min(max(f * bounds.width, 0.5), bounds.width - 0.5)
            let l = CAShapeLayer(); let path = CGMutablePath()
            path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: bounds.height))
            l.path = path; l.strokeColor = NSColor.red.cgColor; l.lineWidth = 1; l.lineDashPattern = [3, 2]; l.fillColor = nil
            layer?.addSublayer(l); edgeLayers.append(l)
        }
        let w = bounds.width
        sizeLabel.stringValue = (w == w.rounded() ? "\(Int(w))" : String(format: "%.1f", w)) + "pt"
        sizeLabel.sizeToFit()
        sizeLabel.frame.origin = NSPoint(x: ((bounds.width - sizeLabel.frame.width) / 2).rounded(), y: 5)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    func style(selected: Bool) {
        label.font = .systemFont(ofSize: 12.5, weight: selected ? .semibold : .medium)
        label.textColor = selected ? spec.tabOn : spec.tab
        label.sizeToFit()
        label.frame.origin = NSPoint(x: ((bounds.width - label.frame.width) / 2).rounded(), y: ((bounds.height - label.frame.height) / 2).rounded())
    }
}

/// Settings icon at the right end of the tab bar.
final class GearButton: NSView {
    var onClick: (() -> Void)?
    private let icon = NSImageView()
    override init(frame: NSRect) {
        super.init(frame: frame)
        icon.image = NSImage(systemSymbolName: "gearshape", accessibilityDescription: "Settings")
        icon.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        icon.frame = NSRect(x: (frame.width - 18) / 2, y: (frame.height - 18) / 2, width: 18, height: 18)
        addSubview(icon)
        style(selected: false)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onClick?() }
    func style(selected: Bool) { icon.contentTintColor = selected ? spec.tabOn : spec.tab }
}

// Private WindowServer calls: let this (background) app set the cursor, so the app behind the notch can't turn it into a text I-beam.
@_silgen_name("CGSMainConnectionID") func CGSMainConnectionID() -> Int32
@_silgen_name("CGSSetConnectionProperty") func CGSSetConnectionProperty(_ cid: Int32, _ target: Int32, _ key: CFString, _ value: CFTypeRef) -> Int32

final class Overlay {
    var panel: NSPanel!
    let box = NSVisualEffectView()
    let tint = NSView()
    let tabs = NSView()    // tab headings strip, level with the notch, split evenly either side of it
    let sensors = Sensors()
    let loc = LocationAuth()
    let bg = DispatchQueue(label: "notchbox.data")
    var cursorMonitor: Any?
    let musicQ = DispatchQueue(label: "notchbox.music", qos: .userInteractive)   // Spotify only: never waits behind Bluetooth, VPN, Claude or speed-test work
    var bridge: Bridge!
    lazy var spotify: SpotifyLive = {
        let s = SpotifyLive()
        s.onChange = { [weak self] d in self?.pushSpx(d) }
        return s
    }()
    // Tray page: the original design's own HTML in its own web view (see tray-port/), with its own Swift handler.
    let trayHost = TrayHost()
    lazy var trayWeb: TrayWebView = {
        let c = WKWebViewConfiguration()
        c.userContentController.addScriptMessageHandler(trayHost, contentWorld: .page, name: "nb")
        c.userContentController.addUserScript(WKUserScript(source: "document.documentElement.classList.add('app','tray-embed');window.NB_ENV={native:true};", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        return TrayWebView(frame: .zero, configuration: c)
    }()
    // Design page: design-page.html in its own web view, with its own Swift host (DesignHost.swift).
    let designHost = DesignHost()
    lazy var designWeb: DesignWebView = {
        let c = WKWebViewConfiguration()
        c.userContentController.addScriptMessageHandler(designHost, contentWorld: .page, name: "nbd")
        // The page shows the user's own HTML files in iframes and inspects them, so file:// frames must be able to read each other.
        c.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        return DesignWebView(frame: .zero, configuration: c)
    }()
    // Folder page: folder-page.html in its own web view, with its own Swift host (FolderHost.swift).
    let folderHost = FolderHost()
    lazy var folderWeb: FolderWebView = {
        let c = WKWebViewConfiguration()
        c.userContentController.addScriptMessageHandler(folderHost, contentWorld: .page, name: "nbf")
        c.userContentController.addUserScript(WKUserScript(source: "document.documentElement.classList.add('app');", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        return FolderWebView(frame: .zero, configuration: c)
    }()
    var mouseMonitor: Any?
    lazy var web: WKWebView = {
        let cfg = WKWebViewConfiguration()
        bridge = Bridge { [weak self] cmd in
            if cmd == "tree" { DispatchQueue.main.async { self?.pushTree() }; return }
            if cmd.hasPrefix("pref:") { DispatchQueue.main.async { self?.setPref(cmd) }; return }
            if cmd.hasPrefix("country:") { let c = String(cmd.dropFirst(8)); DispatchQueue.main.async { self?.connectCountry(c) }; return }
        if cmd == "vpn" { DispatchQueue.main.async { self?.toggleVPN() }; return }
            if cmd == "speedtest" { DispatchQueue.main.async { self?.runSpeedTest() }; return }
            if self?.spotify.handle(cmd) == true { return }
            self?.musicQ.async {
                self?.sensors.spotifyCommand(cmd)
                self?.refreshMusic()
                for wait in [0.25, 0.6] { Thread.sleep(forTimeInterval: wait); self?.refreshMusic() }   // Spotify can take a moment to report the new state
            }
        }
        cfg.userContentController.add(bridge, name: "cmd")
        return WKWebView(frame: .zero, configuration: cfg)
    }()
    var state: [String: Any] = [:]
    let storageScan = StorageScan()
    var lastSlow = Date.distantPast
    var lastBT = Date.distantPast
    var btBusy = false
    let btWatcher = BluetoothWatcher()
    var btWork: [DispatchWorkItem] = []
    var lastPhone = Date.distantPast
    var phoneBusy = false
    var phoneVisible = false   // usbmuxd currently lists an iPhone (USB or Wi-Fi)
    let phoneWatcher = PhoneWatcher()
    let phoneLink = PhoneLink()
    var lastDevs: [[String: Any]] = []   // real Bluetooth devices from system_profiler
    var fakeMax = false                  // TEMP test hook, see PhoneLink
    var phoneInfo: (pct: Int, charging: Bool)?
    var phoneLPM = UserDefaults.standard.bool(forKey: "phoneLowPower")   // Low Power Mode, pushed by an iOS Shortcuts automation
    var lastClaude = Date.distantPast
    var nordOn: Bool?, nordPlace: (country: String, city: String)?, nordLookedUp = Date.distantPast
    var dataTimer: Timer?
    let dropShield = DropShield()
    let guide = NSView()   // TEMPORARY white guide line at the notch's bottom edge
    var notch = NSRect.zero
    var screenFrame = NSRect.zero
    var isOpen = false
    var tabButtons: [TabButton] = []
    var selected = "Home"
    var gear: GearButton?
    var leaveTime = 0.0
    var timer: Timer?

    init() {
        measure()
        let pw = boxW, ph = notch.height + boxH
        panel = NotchPanel(contentRect: NSRect(x: notch.midX - pw / 2, y: screenFrame.maxY - ph, width: pw, height: ph),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: 25)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.acceptsMouseMovedEvents = true
        let cid = CGSMainConnectionID()
        _ = CGSSetConnectionProperty(cid, cid, "SetsCursorInBackground" as CFString, kCFBooleanTrue)
        // The panel never becomes the active window, so macOS leaves the cursor as whatever the app underneath set (often a text I-beam).
        // Always show the plain arrow while the pointer is over the panel.
        cursorMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .mouseEntered]) { [weak self] e in
            if let self = self, e.window === self.panel { NSCursor.arrow.set() }
            return e
        }
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let root = DropRoot(frame: NSRect(x: 0, y: 0, width: pw, height: ph)); root.registerForDraggedTypes(DropWebView.types)
        root.wantsLayer = true
        box.material = spec.material
        box.blendingMode = .behindWindow
        box.state = .active
        box.appearance = NSAppearance(named: spec.appearance)
        box.wantsLayer = true
        box.layer?.cornerRadius = spec.radius
        box.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]   // round bottom corners only
        box.layer?.masksToBounds = true
        box.layer?.borderWidth = spec.borderWidth
        box.layer?.borderColor = spec.borderColor.cgColor
        tint.wantsLayer = true
        tint.layer?.backgroundColor = spec.tint.cgColor
        tint.autoresizingMask = [.width, .height]
        tint.frame = box.bounds
        if spec.sheen {   // soft specular highlight, top-left to ~38% (160deg white .38 -> 0)
            let g = CAGradientLayer()
            g.colors = [NSColor(calibratedWhite: 1, alpha: 0.38).cgColor, NSColor(calibratedWhite: 1, alpha: 0).cgColor]
            g.startPoint = CGPoint(x: 0.2, y: 1); g.endPoint = CGPoint(x: 0.55, y: 0.25)
            g.frame = tint.bounds; g.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            tint.layer?.addSublayer(g)
        }
        box.addSubview(tint)
        root.addSubview(box)
        // Home page: transparent web view over the glass, below the notch strip + guide line
        web.setValue(false, forKey: "drawsBackground")
        web.frame = NSRect(x: 0, y: 0, width: pw, height: boxH - 1)
        web.alphaValue = 0
        web.loadHTMLString(Overlay.homePage(), baseURL: nil)
        root.addSubview(web)
        Config.shared.load()
        Clipboard.shared.start()
        trayWeb.setValue(false, forKey: "drawsBackground")
        trayWeb.frame = web.frame
        trayWeb.alphaValue = 0; trayWeb.isHidden = true
        if let u = Bundle.main.url(forResource: "tray-page", withExtension: "html") { trayWeb.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent()) }
        trayHost.attach(web: trayWeb)
        root.target = trayWeb
        trayHost.isOpen = { [weak self] in self?.isOpen ?? false }
        trayHost.showTray = { [weak self] in self?.select("Tray") }
        trayHost.notch?.onCollapse = { [weak self] in self?.close() }
        trayHost.info = { [weak self] in ["notch": self?.notch.width ?? 186, "style": spec.appearance == .darkAqua ? "dark" : "clear", "tab": "tray"] }
        mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .leftMouseDragged]) { [weak self] e in self?.trayWeb.lastMouseEvent = e; return e }
        root.addSubview(trayWeb)
        designWeb.setValue(false, forKey: "drawsBackground")
        designWeb.frame = web.frame
        designWeb.alphaValue = 0; designWeb.isHidden = true
        if let u = Bundle.main.url(forResource: "design-page", withExtension: "html") { designWeb.loadFileURL(u, allowingReadAccessTo: URL(fileURLWithPath: "/")) }
        designHost.web = designWeb
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.designHost.start() }   // picture upkeep: scan once, then watch the folders
        root.addSubview(designWeb)
        folderWeb.setValue(false, forKey: "drawsBackground")
        folderWeb.frame = web.frame
        folderWeb.alphaValue = 0; folderWeb.isHidden = true
        folderHost.web = folderWeb
        folderHost.notchWidth = { [weak self] in self?.notch.width ?? 186 }
        folderHost.selectTab = { [weak self] t in self?.select(t) }
        if let u = Bundle.main.url(forResource: "folder-page", withExtension: "html") { folderWeb.loadFileURL(u, allowingReadAccessTo: u.deletingLastPathComponent()) }
        root.addSubview(folderWeb)
        dropShield.frame = web.frame; dropShield.target = trayWeb; dropShield.registerForDraggedTypes(DropWebView.types)
        root.addSubview(dropShield)
        guide.wantsLayer = true
        guide.layer?.backgroundColor = NSColor.white.cgColor
        root.addSubview(guide)
        buildTabs(width: pw)
        root.addSubview(tabs)
        panel.contentView = root
        setBox(open: false, animated: false)

        loc.onChange = { [weak self] in DispatchQueue.main.async { self?.state["wifi"] = self?.sensors.wifiName() ?? "Wi-Fi"; self?.push() } }
        loc.request()
        dataTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in if self?.isOpen == true { self?.refreshData() } }
        RunLoop.main.add(dataTimer!, forMode: .common)
        // Power-source changes (plug / unplug / charging state) fire instantly, so the bolt updates without waiting for the 1 s tick.
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        if let v = sensors.battery() { state["batt"] = ["pct": v.pct, "charging": v.charging] }
        if let src = IOPSNotificationCreateRunLoopSource({ c in
            guard let c = c else { return }
            let me = Unmanaged<Overlay>.fromOpaque(c).takeUnretainedValue()
            if let v = me.sensors.battery() { me.state["batt"] = ["pct": v.pct, "charging": v.charging]; me.push() }
        }, ctx)?.takeRetainedValue() { CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes) }
        phoneWatcher.onAttached = { [weak self] in DispatchQueue.main.async { self?.phoneVisible = true; self?.readPhone() } }
        phoneWatcher.onDetached = { [weak self] in DispatchQueue.main.async { self?.phoneVisible = false } }
        phoneWatcher.start()
        state["prefs"] = prefsDict()
        btWatcher.onChange = { [weak self] in DispatchQueue.main.async { self?.btChanged() } }
        btWatcher.start()
        phoneLink.onLowPower = { [weak self] on in DispatchQueue.main.async {
            self?.phoneLPM = on; UserDefaults.standard.set(on, forKey: "phoneLowPower"); self?.pushPhone() } }
        phoneLink.onFakeMax = { [weak self] on in DispatchQueue.main.async { self?.fakeMax = on; self?.pushDevs() } }
        phoneLink.start()
        reassert(); panel.alphaValue = 0
        for n in [NSWorkspace.activeSpaceDidChangeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(forName: n, object: nil, queue: .main) { [weak self] _ in
                self?.reassert(); self?.leaveTime = 0
                if self?.isOpen == true { self?.close() }
            }
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in self?.reassert() }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer!, forMode: .common)
    }

    static func homePage() -> String {
        var cover = ""
        let paths = [Bundle.main.path(forResource: "brothers-in-arms", ofType: "png"),
                     NSString(string: "~/NotchBox/brothers-in-arms.png").expandingTildeInPath].compactMap { $0 }
        for p in paths { if let d = FileManager.default.contents(atPath: p) { cover = "data:image/png;base64," + d.base64EncodedString(); break } }
        var nano = ""
        let np = [Bundle.main.path(forResource: "nano-card", ofType: "html"),
                  NSString(string: "~/NotchBox/nano-card.html").expandingTildeInPath].compactMap { $0 }
        for p in np { if let s = try? String(contentsOfFile: p, encoding: .utf8) { nano = s; break } }
        nano = nano.replacingOccurrences(of: "__COVER__", with: cover)
                   .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "\"", with: "&quot;")
        return homeHTML.replacingOccurrences(of: "__NANO__", with: nano)
                       .replacingOccurrences(of: "__COVER__", with: cover)
                       .replacingOccurrences(of: "__STYLE__", with: notchStyle == .clearGlass ? "v5" : "v6")
    }

    var testRunning = false
    func runSpeedTest() {
        guard !testRunning else { return }
        testRunning = true
        state["test"] = ["phase": "running"]; push()
        bg.async {
            let r = self.sensors.speedTest()
            DispatchQueue.main.async { self.testRunning = false; self.state["test"] = r; self.push() }
        }
    }

    var nordBusy = false, nordErr = "", nordLabel = "Connecting"
    var countries: [(name: String, code: String)] = [], cver = 0
    var recents: [String] = UserDefaults.standard.stringArray(forKey: "nordRecents") ?? []
    func loadCountries() {
        guard countries.isEmpty else { return }
        bg.async {
            let list = self.sensors.vpnCountries()
            guard !list.isEmpty else { return }
            DispatchQueue.main.async { self.countries = list; self.publishCountries() }
        }
    }
    func publishCountries() {
        cver += 1
        state["countries"] = countries.map { ["n": $0.name, "c": $0.code] }
        state["recents"] = recents
        state["cver"] = cver
        push()
    }
    func connectCountry(_ code: String) {
        guard !nordBusy else { return }
        nordBusy = true; nordErr = ""; nordLabel = "Connecting"
        recents.removeAll { $0 == code }; recents.insert(code, at: 0); recents = Array(recents.prefix(4))
        UserDefaults.standard.set(recents, forKey: "nordRecents"); publishCountries()
        pushNord()
        let target = countries.first { $0.code.lowercased() == code.lowercased() }?.name
        bg.async {
            self.sensors.vpnConnect(country: code)
            Thread.sleep(forTimeInterval: 1.5)
            let deadline = Date().addingTimeInterval(30)   // wait until the tunnel is up and NordVPN reports the chosen country
            while Date() < deadline {
                if self.sensors.vpnTunnelUp(), let l = self.sensors.vpnLocation(), l.protected, target == nil || l.country == target { break }
                Thread.sleep(forTimeInterval: 1.0)
            }
            DispatchQueue.main.async { self.nordBusy = false; self.nordPlace = nil; self.nordLookedUp = .distantPast; self.refreshData() }
        }
    }
    func toggleVPN() {
        guard !nordBusy, let on = nordOn else { return }
        nordBusy = true; nordErr = ""; nordLabel = on ? "Disconnecting" : "Connecting"; pushNord()
        bg.async {
            var err: String?
            if on { err = self.sensors.vpnDisconnect() } else { self.sensors.vpnConnect() }
            if err == nil {   // wait (up to 20 s) for the network to actually flip
                let deadline = Date().addingTimeInterval(20)
                while Date() < deadline, self.sensors.vpnTunnelUp() == on { Thread.sleep(forTimeInterval: 0.4) }
            }
            DispatchQueue.main.async { self.nordBusy = false; self.nordErr = err ?? ""; if err != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 8) { self.nordErr = ""; self.pushNord() } }; self.nordLookedUp = .distantPast; self.refreshData() }
        }
    }

    func pushNord() {
        guard let on = nordOn else { return }
        state["nord"] = ["on": on, "country": nordPlace?.country ?? "", "city": nordPlace?.city ?? "", "busy": nordBusy, "label": nordLabel, "err": nordErr] as [String: Any]
        push()
    }

    // ---- live data (only polled while the box is open) ----
    func push() {
        guard let d = try? JSONSerialization.data(withJSONObject: state), let js = String(data: d, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.up && window.up(\(js))", completionHandler: nil)
    }
    func refreshMusic() {
        let m = sensors.music()
        if let m = m, let u = m["uri"] as? String, !u.isEmpty {
            spotify.trackChanged(uri: u, name: m["name"] as? String ?? "", artist: m["artist"] as? String ?? "",
                                 album: m["album"] as? String ?? "", dur: m["dur"] as? Double ?? 0, art: m["art"] as? String ?? "")
        }
        spotify.tick()
        DispatchQueue.main.async { self.state["music"] = m ?? NSNull(); self.push() }
    }
    /// Queue, liked state, lyrics, repeat and cover colour for the iPod design. Sent separately from `state` because it can be large.
    func pushSpx(_ x: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: x), let js = String(data: d, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.upx && window.upx(\(js))", completionHandler: nil)
    }
    func readBT() {
        guard !btBusy else { return }
        btBusy = true; lastBT = Date()
        bg.async {
            let devs = self.sensors.bluetoothDevices()
            DispatchQueue.main.async { self.btBusy = false; self.lastDevs = devs; self.pushDevs() }
        }
    }
    /// A connect/disconnect arrives as a burst of duplicate events: wait 1 s, read, and read again at 4 s (battery levels can lag the connection).
    func btChanged() {
        btWork.forEach { $0.cancel() }
        btWork = [1.0, 4.0].map { delay in
            let w = DispatchWorkItem { [weak self] in self?.readBT() }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: w)
            return w
        }
    }
    // Devices-row settings (Settings page): animation feel, speed in seconds, charging icons on/off. Persisted in UserDefaults.
    func prefsDict() -> [String: Any] {
        let d = UserDefaults.standard
        return ["feel": d.string(forKey: "devFeel") ?? "subtle",
                "speed": d.object(forKey: "devSpeed") as? Double ?? 0.7,
                "charging": d.object(forKey: "devCharging") as? Bool ?? true,
                "spotifyOld": d.object(forKey: "spotifyOld") as? Bool ?? true,
                "nanoColour": d.string(forKey: "nanoColour") ?? "green",
                // Telemetry box (top right of Home): false = the original box, true = the new compact design
                "telNew": d.object(forKey: "telNew") as? Bool ?? false,
                "telChart": d.string(forKey: "telChart") ?? "c",        // a = with dot, b = fine line, c = detailed
                "telScale": d.string(forKey: "telScale") ?? "100",      // auto or 100 (0-100%)
                "telDetail": d.string(forKey: "telDetail") ?? "tree"]   // inline = under the bar, box = full box, tree = expandable
    }
    func setPref(_ cmd: String) {
        let parts = cmd.split(separator: ":", maxSplits: 2).map(String.init)
        guard parts.count == 3 else { return }
        let d = UserDefaults.standard
        switch parts[1] {
        case "feel" where ["subtle", "bouncy", "none"].contains(parts[2]): d.set(parts[2], forKey: "devFeel")
        case "speed": if let v = Double(parts[2]), v > 0 { d.set(min(max(v, 0.05), 30), forKey: "devSpeed") }
        case "charging": d.set(parts[2] == "1", forKey: "devCharging")
        case "spotifyOld": d.set(parts[2] == "1", forKey: "spotifyOld")
        case "nanoColour" where ["auto", "blue", "green", "pink", "black", "purple", "red", "silver", "yellow", "orange"].contains(parts[2]): d.set(parts[2], forKey: "nanoColour")
        case "telNew": d.set(parts[2] == "1", forKey: "telNew")
        case "telChart" where ["a", "b", "c"].contains(parts[2]): d.set(parts[2], forKey: "telChart")
        case "telScale" where ["auto", "100"].contains(parts[2]): d.set(parts[2], forKey: "telScale")
        case "telDetail" where ["inline", "box", "tree"].contains(parts[2]): d.set(parts[2], forKey: "telDetail")
        default: return
        }
        state["prefs"] = prefsDict(); push()
    }
    /// The Storage drill-down tree is big, so it is sent on its own instead of inside `state`.
    func pushTree() {
        guard let j = storageScan.json else { return }
        web.evaluateJavaScript("window.tbTree && window.tbTree(\(j))", completionHandler: nil)
    }
    func pushDevs() {
        var d = lastDevs
        if fakeMax { d.append(["name": "AirPods Max", "type": "pods", "pct": 80]) }
        state["devs"] = d; push()
    }
    func pushPhone() {
        guard let i = phoneInfo else { return }
        state["iphone"] = ["pct": i.pct, "charging": i.charging, "lpm": phoneLPM] as [String: Any]
        push()
    }
    func readPhone() {
        guard !phoneBusy else { return }
        phoneBusy = true; lastPhone = Date()
        bg.async {
            let v = self.sensors.iphone()
            DispatchQueue.main.async {
                self.phoneBusy = false
                // A failed read keeps the last known value; the ring is never blanked once it has data.
                if let v = v { self.phoneInfo = v; self.pushPhone() }
            }
        }
    }
    func refreshData() {
        if let v = sensors.cpu() {
            state["cpu"] = v; state["cpuT"] = Date().timeIntervalSince1970   // cpuT marks a new sample, so the page's CPU history grows once a second
            state["cpuUS"] = ["u": sensors.cpuSplit.user, "s": sensors.cpuSplit.system]
        }
        if let v = sensors.memory() { state["mem"] = ["used": v.used, "total": v.total] }
        if let p = sensors.memoryParts() { state["memParts"] = ["app": p.app, "wired": p.wired, "comp": p.comp] }
        if let v = sensors.disk() {
            state["disk"] = ["free": v.free, "total": v.total]
            storageScan.refreshIfNeeded(total: v.total, free: v.free) { [weak self] _ in self?.pushTree() }
        }
        state["wifi"] = sensors.wifiName() ?? "Wi-Fi"
        if let v = sensors.network() { state["net"] = ["down": v.down, "up": v.up] }
        push()
        musicQ.async { self.refreshMusic() }
        // NordVPN: status is read locally every tick; location is re-checked every 10 s while secured (server switches keep you "secured"), 60 s otherwise, and on any status change
        let on = sensors.vpnTunnelUp()
        let changed = (nordOn != nil && nordOn != on)
        if changed { nordPlace = nil }   // never show the previous connection's location
        if nordOn == nil || changed || Date().timeIntervalSince(nordLookedUp) > (on ? 10 : 60) {
            nordLookedUp = Date()
            bg.asyncAfter(deadline: .now() + (changed ? 2.5 : 0)) {
                let loc = self.sensors.vpnLocation()
                DispatchQueue.main.async {
                    // Only accept an answer that agrees with the tunnel: protected == secured. Otherwise it is stale; try again soon.
                    if let l = loc, l.protected == self.nordOn { self.nordPlace = (l.country, l.city) }
                    else { self.nordLookedUp = Date().addingTimeInterval(-5) }
                    self.pushNord()
                }
            }
        }
        nordOn = on
        pushNord()
        if Date().timeIntervalSince(lastClaude) > 60 {
            lastClaude = Date()
            bg.async {
                let u = self.sensors.claudeUsage()
                DispatchQueue.main.async { self.state["claude"] = u; self.push() }
            }
        }
        if Date().timeIntervalSince(lastSlow) > 20 {
            lastSlow = Date()
            bg.async {
                let srv = self.sensors.devServers()
                DispatchQueue.main.async { self.state["servers"] = srv; self.push() }
            }
        }
        // iPhone: read on usbmuxd "attached" events (see PhoneWatcher); while it stays reachable, refresh the level every 60 s.
        if phoneVisible, Date().timeIntervalSince(lastPhone) > 60 { readPhone() }
        // AirPods / Bluetooth battery levels change slowly and system_profiler is heavy, so only every 90 s.
        if Date().timeIntervalSince(lastBT) > 90 { readBT() }
    }

    func buildTabs(width pw: CGFloat) {
        let nh = notch.height
        tabs.frame = NSRect(x: 0, y: panel.frame.height - nh, width: pw, height: nh)
        tabs.alphaValue = 0
        let side = (520 - notch.width) / 2            // tab positions hug the notch (same as the original 520pt layout)
        let bw = side * 0.46                          // button width; left pair mirrors right pair exactly
        let nl = notch.minX - panel.frame.minX, nr = notch.maxX - panel.frame.minX
        let centers: [(String, CGFloat)] = [
            ("Home", nl - side * 0.73), ("Folder", nl - side * 0.27),
            ("Tray", nr + side * 0.27), ("Sessions", nr + side * 0.73)]
        for (name, cx) in centers {
            let b = TabButton(name, frame: NSRect(x: (cx - bw / 2).rounded(), y: 0, width: bw, height: nh))
            switch name {                              // dashed edges: outer borders + where neighbours meet
            case "Home": b.edges = [0]
            case "Folder": b.edges = [0]
            case "Sessions": b.edges = [0, 1]
            default: break
            }
            b.onClick = { [weak self] in self?.select(name) }
            tabs.addSubview(b); tabButtons.append(b)
        }
        // DEBUG: empty box to the right of Sessions (no label, not clickable), same size, with a dashed right edge.
        let extra = TabButton("Design", frame: NSRect(x: (nr + side * 1.19 - bw / 2).rounded(), y: 0, width: bw, height: nh))
        extra.edges = [1]
        extra.onClick = { [weak self] in self?.select("Design") }
        tabs.addSubview(extra); tabButtons.append(extra)
        let g = GearButton(frame: NSRect(x: pw - 44, y: 0, width: 36, height: nh))
        g.onClick = { [weak self] in self?.select("Settings") }
        tabs.addSubview(g); gear = g
        // TEMPORARY white lines marking the notch's exact left/right edges (just outside it, like the horizontal line under it).
        let panelX = panel.frame.minX
        for x in [notch.minX - panelX - 1, notch.maxX - panelX] {
            let v = NSView(frame: NSRect(x: x, y: 0, width: 1, height: nh))
            v.wantsLayer = true; v.layer?.backgroundColor = NSColor.white.cgColor
            tabs.addSubview(v)
        }
        select("Home")
    }

    func select(_ name: String) {
        selected = name
        let showWeb = name != "Tray" && name != "Design" && name != "Folder"
        web.isHidden = !showWeb; trayWeb.isHidden = name != "Tray"; designWeb.isHidden = name != "Design"; folderWeb.isHidden = name != "Folder"
        if isOpen { web.alphaValue = showWeb ? 1 : 0; trayWeb.alphaValue = name == "Tray" ? 1 : 0; designWeb.alphaValue = name == "Design" ? 1 : 0; folderWeb.alphaValue = name == "Folder" ? 1 : 0 }
        if name == "Folder" { folderHost.refresh() }
        for b in tabButtons { b.style(selected: b.label.stringValue == name) }
        gear?.style(selected: name == "Settings")
        web.evaluateJavaScript("window.page && window.page('\(name)')", completionHandler: nil)
        if name == "Design" { designHost.refresh() }
    }

    func measure() {
        let s = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main!
        screenFrame = s.frame
        var nx = s.frame.midX - 90, nw: CGFloat = 180, nh: CGFloat = 32
        if let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            nx = l.maxX; nw = r.minX - l.maxX; nh = s.safeAreaInsets.top
        }
        notch = NSRect(x: nx, y: s.frame.maxY - nh, width: nw, height: nh)
    }

    // Box is anchored to the top of the panel; closed = exactly the notch, open = full size.
    func setBox(open: Bool, animated: Bool) {
        let pw = panel.frame.width, ph = panel.frame.height
        let w = open ? pw : notch.width, h = open ? ph : notch.height
        let target = NSRect(x: (pw - w) / 2, y: ph - h, width: w, height: h)
        // Thin line spanning the box width, sitting directly under the notch's bottom edge.
        let guideFrame = NSRect(x: target.minX, y: ph - notch.height - 1, width: target.width, height: 1)
        if animated {
            NSAnimationContext.runAnimationGroup { c in
                c.duration = 0.28
                c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1)
                box.animator().frame = target
                guide.animator().frame = guideFrame
                tabs.animator().alphaValue = open ? 1 : 0
                web.animator().alphaValue = (open && selected != "Tray" && selected != "Design" && selected != "Folder") ? 1 : 0
                folderWeb.animator().alphaValue = (open && selected == "Folder") ? 1 : 0
                trayWeb.animator().alphaValue = (open && selected == "Tray") ? 1 : 0
                designWeb.animator().alphaValue = (open && selected == "Design") ? 1 : 0
            }
        } else { box.frame = target; guide.frame = guideFrame; tabs.alphaValue = open ? 1 : 0; web.alphaValue = (open && selected != "Tray" && selected != "Design" && selected != "Folder") ? 1 : 0; folderWeb.alphaValue = (open && selected == "Folder") ? 1 : 0; trayWeb.alphaValue = (open && selected == "Tray") ? 1 : 0; designWeb.alphaValue = (open && selected == "Design") ? 1 : 0 }
    }

    // Ask the window server (not AppKit) whether the panel is really on screen. AppKit keeps saying "visible" after a Space change drops it.
    func onScreen() -> Bool {
        let n = panel.windowNumber
        guard let a = CGWindowListCreateDescriptionFromArray([UInt32(n)] as CFArray) as? [[String: Any]], let d = a.first else { return false }
        return (d[kCGWindowIsOnscreen as String] as? Bool) ?? false
    }
    var watch = 0, misses = 0
    func tick() {
        watch += 1
        if watch >= 6 { watch = 0; if isOpen && !onScreen() { misses += 1; if misses >= 2 { misses = 0; reassert() } }   // only re-pin; never reopen (open() resets the leave timer)
            else { misses = 0; if !panel.isOnActiveSpace { reassert() } } }
        let p = NSEvent.mouseLocation
        if NSEvent.pressedMouseButtons & 1 == 0 { dragBaseline = NSPasteboard(name: .drag).changeCount }
        let dpb = NSPasteboard(name: .drag), dtypes = dpb.types ?? []
        dropShield.active = NSEvent.pressedMouseButtons & 1 != 0 && dpb.changeCount != dragBaseline && !trayWeb.isDraggingOut
            && (dtypes.contains(.fileURL) || dtypes.contains(.png) || dtypes.contains(.tiff))
        if !isOpen {
            // Hover anywhere on the notch (a hair of slack at the screen edge).
            let zone = notch.insetBy(dx: -4, dy: -4).union(NSRect(x: notch.minX - 4, y: notch.minY - 4, width: notch.width + 8, height: notch.height + 8 + 40))
            // While a file is being dragged, the whole top of where the panel will appear counts as "the notch".
            let dragging = NSEvent.pressedMouseButtons & 1 != 0 && NSPasteboard(name: .drag).changeCount != dragBaseline && NSPasteboard(name: .drag).types?.contains(.fileURL) == true
            let dragZone = NSRect(x: panel.frame.minX, y: panel.frame.maxY - 170, width: panel.frame.width, height: 170)
            if zone.contains(p) || (dragging && dragZone.contains(p)) { open() }
        } else {
            let keep = panel.frame.insetBy(dx: -8, dy: -8)
            if keep.contains(p) || trayHost.holdOpen || designHost.holdOpen || folderHost.holdOpen || trayHost.sharingActive || trayWeb.isDraggingOut || QuickLook.shared.isVisible { leaveTime = 0 }
            else { leaveTime += 1.0 / 30.0; if leaveTime >= 0.25 { close() } }
        }
    }

    // The panel stays ordered in for good (hidden with alpha, never orderOut) and is re-pinned to every Space.
    // Hiding it with orderOut and re-showing later could leave it detached from the Space after a swipe or full-screen change.
    func reassert() {
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.level = NSWindow.Level(rawValue: 25)
        panel.orderFrontRegardless()
    }

    var dragBaseline = NSPasteboard(name: .drag).changeCount
    func open() {
        // A file is being dragged to the notch: go straight to Tray so it can take the drop (the original app does the same).
        let dragPB = NSPasteboard(name: .drag)
        if NSEvent.pressedMouseButtons & 1 != 0, dragPB.changeCount != dragBaseline,
           dragPB.types?.contains(.fileURL) == true || dragPB.types?.contains(.png) == true || dragPB.types?.contains(.tiff) == true { select("Tray") }
        isOpen = true; leaveTime = 0
        lastSlow = .distantPast; nordLookedUp = .distantPast
        web.evaluateJavaScript("window.cpClose && window.cpClose()", completionHandler: nil)
        loadCountries()
        if Date().timeIntervalSince(lastClaude) > 60 { lastClaude = .distantPast }
        refreshData()
        trayHost.opened()
        if selected == "Design" { designHost.refresh() }
        if selected == "Folder" { folderHost.refresh() }
        panel.ignoresMouseEvents = false
        panel.alphaValue = 1
        reassert()
        setBox(open: true, animated: true)
    }

    func close() {
        isOpen = false
        panel.ignoresMouseEvents = true
        if panel.isKeyWindow { panel.orderOut(nil); reassert() }   // hand the keyboard back (as the original does)
        setBox(open: false, animated: true)
        designHost.sleep()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in
            if let s = self, !s.isOpen { s.panel.alphaValue = 0 }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlay: Overlay!
    var item: NSStatusItem!
    func applicationDidFinishLaunching(_ n: Notification) {
        overlay = Overlay()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "rectangle.topthird.inset.filled", accessibilityDescription: "NotchBox")
        let m = NSMenu()
        m.addItem(withTitle: "Quit NotchBox", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = m
    }
}

let app = NSApplication.shared
let designWindowMode = CommandLine.arguments.contains("--design-window")
app.setActivationPolicy(designWindowMode ? .regular : .accessory)
let delegate = AppDelegate(), designWindowDelegate = DesignWindowDelegate()
app.delegate = designWindowMode ? designWindowDelegate : delegate
app.run()
