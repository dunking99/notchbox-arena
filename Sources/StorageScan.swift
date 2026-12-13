import Foundation

// Measures where the disk space goes, for the Telemetry box's Storage drill-down (Apps / Docs / Other / System, then folders inside each).
// `du` is slow on a big home folder, so it runs once in the background, the result is cached, and it is refreshed rarely.
final class StorageScan {
    private let q = DispatchQueue(label: "notchbox.storagescan", qos: .utility)
    private var busy = false
    private var last = Date.distantPast
    private(set) var json: String?

    final class Node {
        var n: String, s: Double, k: [Node]
        init(_ n: String, _ s: Double, _ k: [Node] = []) { self.n = n; self.s = s; self.k = k }
        var dict: [String: Any] {
            var d: [String: Any] = ["n": n, "s": (s * 100).rounded() / 100]
            if !k.isEmpty { d["k"] = k.map { $0.dict } }
            return d
        }
    }

    /// Starts a scan if none has run for 20 minutes. `done` is called on the main queue with the finished JSON.
    func refreshIfNeeded(total: Double, free: Double, done: @escaping (String) -> Void) {
        guard !busy, Date().timeIntervalSince(last) > 20 * 60 else { return }
        busy = true; last = Date()
        q.async {
            let tree = Self.build(total: total, free: free)
            let obj: [String: Any] = ["total": total, "free": free, "tree": tree.map { $0.dict }]
            let js = (try? JSONSerialization.data(withJSONObject: obj)).flatMap { String(data: $0, encoding: .utf8) }
            DispatchQueue.main.async {
                self.busy = false
                if let js = js { self.json = js; done(js) }
            }
        }
    }

    /// Runs `du` and returns (path, GB). Sizes are disk usage in decimal GB, the same unit as the rest of the box.
    private static func du(_ args: [String]) -> [(path: String, gb: Double)] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/du")
        p.arguments = args
        let out = Pipe()
        p.standardOutput = out
        p.standardError = FileHandle.nullDevice
        p.qualityOfService = .utility
        do { try p.run() } catch { return [] }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").compactMap { line in
            guard let t = line.firstIndex(of: "\t"), let kb = Double(line[..<t]) else { return nil }
            return (String(line[line.index(after: t)...]), kb * 1024 / 1e9)
        }
    }

    /// Largest first, at most 9 rows; anything smaller is merged into one row so the list stays short.
    private static func tidy(_ nodes: [Node], parent: Double?, rest: String) -> [Node] {
        var n = nodes.filter { $0.s >= 0.05 }.sorted { $0.s > $1.s }
        if let p = parent {
            let loose = p - nodes.reduce(0) { $0 + $1.s }
            if loose >= 0.05 { n.append(Node("Files", loose)); n.sort { $0.s > $1.s } }
        }
        if n.count > 9 {
            let tail = n[8...]
            n = Array(n[..<8]) + [Node(rest, tail.reduce(0) { $0 + $1.s })]
        }
        return n
    }

    private static func build(total: Double, free: Double) -> [Node] {
        let home = NSHomeDirectory()
        var size = [String: Double](), kids = [String: [String]]()
        for (p, g) in du(["-kx", "-d", "3", home]) {
            size[p] = g
            if p != home { kids[(p as NSString).deletingLastPathComponent, default: []].append(p) }
        }
        // a folder with its contents `depth` levels down
        func node(_ path: String, depth: Int) -> Node {
            let s = size[path] ?? 0
            var k = [Node]()
            if depth > 0, let c = kids[path] {
                k = tidy(c.map { node($0, depth: depth - 1) }, parent: s, rest: "Misc")
                if k.count == 1 && k[0].n == "Files" { k = [] }
            }
            return Node((path as NSString).lastPathComponent, s, k)
        }
        let homeSize = size[home] ?? 0
        let lib = home + "/Library"
        let libSize = size[lib] ?? 0

        // Apps
        let apps = du(["-kx", "-d", "1", "/Applications"])
        let appsTotal = apps.first { $0.path == "/Applications" }?.gb ?? 0
        let appNodes = apps.filter { $0.path != "/Applications" }.map {
            Node((($0.path as NSString).lastPathComponent as NSString).deletingPathExtension, $0.gb)
        }
        let appsNode = Node("Apps", appsTotal, tidy(appNodes, parent: appsTotal, rest: "Other apps"))

        // Docs = the home folder without ~/Library
        let docKids = (kids[home] ?? []).filter { $0 != lib }.map { node($0, depth: 2) }
        let docsSize = max(0, homeSize - libSize)
        let docsNode = Node("Docs", docsSize, tidy(docKids, parent: docsSize, rest: "Misc"))

        // System = the read-only system volume and virtual memory
        let macOS = du(["-skx", "/System"]).first?.gb ?? 0
        let vm = du(["-skx", "/private/var/vm"]).first?.gb ?? 0
        let sysNode = Node("System", macOS + vm, [Node("macOS", macOS), Node("Virtual memory", vm)].filter { $0.s >= 0.05 })

        // Other = ~/Library plus everything the scan can't see (system caches, snapshots, other users)
        let used = max(0, total - free)
        let hidden = max(0, used - appsTotal - homeSize - macOS - vm)
        let libKids = (kids[lib] ?? []).map { node($0, depth: 1) }
        let otherKids = tidy(libKids + [Node("System data", hidden)], parent: nil, rest: "Misc")
        let otherNode = Node("Other", libSize + hidden, otherKids)

        return [appsNode, docsNode, otherNode, sysNode]
    }
}
