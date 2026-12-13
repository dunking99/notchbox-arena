import AppKit
import WebKit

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
    lazy var web: WKWebView = {
        let cfg = WKWebViewConfiguration()
        bridge = Bridge { [weak self] cmd in
            if cmd.hasPrefix("country:") { let c = String(cmd.dropFirst(8)); DispatchQueue.main.async { self?.connectCountry(c) }; return }
        if cmd == "vpn" { DispatchQueue.main.async { self?.toggleVPN() }; return }
            if cmd == "speedtest" { DispatchQueue.main.async { self?.runSpeedTest() }; return }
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
    var lastSlow = Date.distantPast
    var lastClaude = Date.distantPast
    var nordOn: Bool?, nordPlace: (country: String, city: String)?, nordLookedUp = Date.distantPast
    var dataTimer: Timer?
    let guide = NSView()   // TEMPORARY white guide line at the notch's bottom edge
    var notch = NSRect.zero
    var screenFrame = NSRect.zero
    var isOpen = false
    var tabButtons: [TabButton] = []
    var selected = "Home"
    var leaveTime = 0.0
    var timer: Timer?

    init() {
        measure()
        let pw = boxW, ph = notch.height + boxH
        panel = NSPanel(contentRect: NSRect(x: notch.midX - pw / 2, y: screenFrame.maxY - ph, width: pw, height: ph),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = NSWindow.Level(rawValue: 1500)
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

        let root = NSView(frame: NSRect(x: 0, y: 0, width: pw, height: ph))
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
        return homeHTML.replacingOccurrences(of: "__COVER__", with: cover)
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
        DispatchQueue.main.async { self.state["music"] = m ?? NSNull(); self.push() }
    }
    func refreshData() {
        if let v = sensors.cpu() { state["cpu"] = v }
        if let v = sensors.memory() { state["mem"] = ["used": v.used, "total": v.total] }
        if let v = sensors.battery() { state["batt"] = ["pct": v.pct, "charging": v.charging] }
        if let v = sensors.disk() { state["disk"] = ["free": v.free, "total": v.total] }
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
                let devs = self.sensors.bluetoothDevices(), srv = self.sensors.devServers()
                DispatchQueue.main.async { self.state["devs"] = devs; self.state["servers"] = srv; self.push() }
            }
        }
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
            b.onClick = { [weak self] in self?.select(name) }
            tabs.addSubview(b); tabButtons.append(b)
        }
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
        for b in tabButtons { b.style(selected: b.label.stringValue == name) }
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
                web.animator().alphaValue = open ? 1 : 0
            }
        } else { box.frame = target; guide.frame = guideFrame; tabs.alphaValue = open ? 1 : 0; web.alphaValue = open ? 1 : 0 }
    }

    // Ask the window server (not AppKit) whether the panel is really on screen. AppKit keeps saying "visible" after a Space change drops it.
    func onScreen() -> Bool {
        let n = panel.windowNumber
        guard let a = CGWindowListCreateDescriptionFromArray([UInt32(n)] as CFArray) as? [[String: Any]], let d = a.first else { return false }
        return (d[kCGWindowIsOnscreen as String] as? Bool) ?? false
    }
    var watch = 0
    func tick() {
        watch += 1
        if watch >= 6 { watch = 0; if isOpen && !onScreen() { isOpen = false; reassert(); open() } else if !panel.isOnActiveSpace { reassert() } }
        let p = NSEvent.mouseLocation
        if !isOpen {
            // Hover anywhere on the notch (a hair of slack at the screen edge).
            let zone = notch.insetBy(dx: -4, dy: -4).union(NSRect(x: notch.minX - 4, y: notch.minY - 4, width: notch.width + 8, height: notch.height + 8 + 40))
            if zone.contains(p) { open() }
        } else {
            let keep = panel.frame.insetBy(dx: -8, dy: -8)
            if keep.contains(p) { leaveTime = 0 }
            else { leaveTime += 1.0 / 30.0; if leaveTime >= 0.25 { close() } }
        }
    }

    // The panel stays ordered in for good (hidden with alpha, never orderOut) and is re-pinned to every Space.
    // Hiding it with orderOut and re-showing later could leave it detached from the Space after a swipe or full-screen change.
    func reassert() {
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.level = NSWindow.Level(rawValue: 1500)
        panel.orderFrontRegardless()
    }

    func open() {
        isOpen = true; leaveTime = 0
        lastSlow = .distantPast; nordLookedUp = .distantPast
        web.evaluateJavaScript("window.cpClose && window.cpClose()", completionHandler: nil)
        loadCountries()
        if Date().timeIntervalSince(lastClaude) > 60 { lastClaude = .distantPast }
        refreshData()
        panel.ignoresMouseEvents = false
        panel.alphaValue = 1
        reassert()
        setBox(open: true, animated: true)
    }

    func close() {
        isOpen = false
        panel.ignoresMouseEvents = true
        setBox(open: false, animated: true)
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
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
