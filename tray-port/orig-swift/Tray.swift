import AppKit
import UniformTypeIdentifiers
import PDFKit

/// Tray: dropped things are cloned into ~/Library/Application Support/NotchBox/Tray/<id>/ (APFS clones are instant
/// and free until changed), so items stay put until you remove them, even if the original moves.
final class Tray {
    struct Item: Codable { var id: String; var name: String; var path: String; var kind: String; var bytes: Int64; var isDir: Bool; var added: Double }
    private(set) var items: [Item] = []
    var onChange: (() -> Void)?
    private var thumbs: [String: String] = [:]
    private let dir = URL(fileURLWithPath: expand("~/Library/Application Support/NotchBox/Tray"))
    private var index: URL { dir.appendingPathComponent("index.json") }
    private let io = DispatchQueue(label: "notchbox.tray", qos: .userInitiated)

    init() {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: index), let saved = try? JSONDecoder().decode([Item].self, from: data) {
            items = saved.filter { FileManager.default.fileExists(atPath: $0.path) }
        }
    }
    func list() -> [JSON] {
        items.map { i -> JSON in
            if thumbs[i.id] == nil { makeThumb(i) }
            return ["id": i.id, "name": i.name, "path": i.path, "kind": i.kind, "bytes": i.bytes, "isDir": i.isDir, "added": i.added, "thumb": thumbs[i.id] ?? ""]
        }
    }
    private func makeThumb(_ i: Item) {
        thumbs[i.id] = ""
        Thumbs.make(URL(fileURLWithPath: i.path), size: 120) { [weak self] s in
            DispatchQueue.main.async { self?.thumbs[i.id] = s ?? ""; if s != nil { self?.onChange?() } }
        }
    }
    func urls(_ ids: [String]) -> [URL] { items.filter { ids.contains($0.id) }.map { URL(fileURLWithPath: $0.path) } }

    func add(from pb: NSPasteboard) {
        let urls = (pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
        let image = urls.isEmpty ? (pb.data(forType: .png) ?? pb.data(forType: .tiff).flatMap { NSBitmapImageRep(data: $0)?.representation(using: .png, properties: [:]) }) : nil
        let text = urls.isEmpty && image == nil ? pb.string(forType: .string) : nil
        io.async {
            var added: [Item] = []
            for u in urls { if let i = self.store(copyOf: u) { added.append(i) } }
            if let image, let i = self.store(data: image, name: "Image \(Self.stamp()).png") { added.append(i) }
            if let text, let i = self.store(data: Data(text.utf8), name: (text.hasPrefix("http") ? "Link " : "Text ") + "\(Self.stamp()).txt") { added.append(i) }
            DispatchQueue.main.async { self.items.insert(contentsOf: added, at: 0); self.save(); self.onChange?() }
        }
    }
    private func slot() -> URL {
        let u = dir.appendingPathComponent(UUID().uuidString)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }
    private func store(copyOf src: URL) -> Item? {
        let folder = slot(), dest = folder.appendingPathComponent(src.lastPathComponent)
        do { try FileManager.default.copyItem(at: src, to: dest) } catch { try? FileManager.default.removeItem(at: folder); return nil }
        return item(folder.lastPathComponent, dest)
    }
    private func store(data: Data, name: String) -> Item? {
        let folder = slot(), dest = folder.appendingPathComponent(name)
        guard (try? data.write(to: dest)) != nil else { return nil }
        return item(folder.lastPathComponent, dest)
    }
    private func item(_ id: String, _ url: URL) -> Item {
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory ?? false
        return Item(id: id, name: url.lastPathComponent, path: url.path, kind: isDir ? "folder" : Self.kind(url), bytes: Projects.allocated(url), isDir: isDir, added: Date().timeIntervalSince1970 * 1000)
    }
    static func kind(_ url: URL) -> String {
        guard let t = UTType(filenameExtension: url.pathExtension) else { return "file" }
        if t.conforms(to: .image) { return "image" }
        if t.conforms(to: .pdf) { return "pdf" }
        if t.conforms(to: .archive) { return "archive" }
        if t.conforms(to: .sourceCode) { return "code" }
        if t.conforms(to: .text) || t.conforms(to: .rtf) { return "text" }
        return "file"
    }
    static func stamp() -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"; return f.string(from: Date()) }
    private func save() { if let d = try? JSONEncoder().encode(items) { try? d.write(to: index, options: .atomic) } }
    private func insert(_ new: [Item]) { items.insert(contentsOf: new, at: 0); save(); onChange?() }

    func remove(_ ids: [String]) -> JSON {
        let gone = items.filter { ids.contains($0.id) }
        for i in gone { try? FileManager.default.removeItem(at: dir.appendingPathComponent(i.id)); thumbs[i.id] = nil }
        items.removeAll { ids.contains($0.id) }
        save(); onChange?()
        return ["message": "Removed \(gone.count) item\(gone.count == 1 ? "" : "s")"]
    }
    func clear() -> JSON { _ = remove(items.map(\.id)); return ["message": "Tray cleared"] }
    func open(_ ids: [String]) -> JSON { urls(ids).forEach { NSWorkspace.shared.open($0) }; return [:] }
    func reveal(_ ids: [String]) -> JSON { NSWorkspace.shared.activateFileViewerSelecting(urls(ids)); return [:] }
    func copyPaths(_ ids: [String]) -> JSON {
        let paths = urls(ids).map(\.path)
        Clipboard.shared.writeOwn(string: paths.joined(separator: "\n"))
        return ["message": paths.count > 1 ? "\(paths.count) paths copied" : "Path copied"]
    }
    /// Straight to the AirDrop device picker, no Finder window.
    func airdrop(_ ids: [String]) -> JSON {
        let u = urls(ids)
        guard let s = NSSharingService(named: .sendViaAirDrop), s.canPerform(withItems: u) else { return ["message": "AirDrop can't send these items"] }
        s.perform(withItems: u)
        return [:]
    }
    func preview(_ id: String, done: @escaping Reply) {
        guard let i = items.first(where: { $0.id == id }) else { return done(nil) }
        if i.kind == "text" || i.kind == "code" {
            let lines = ((try? String(contentsOfFile: i.path, encoding: .utf8)) ?? "").components(separatedBy: .newlines).prefix(40)
            return done(["kind": "text", "lines": Array(lines)] as JSON)
        }
        Thumbs.make(URL(fileURLWithPath: i.path), size: 360) { s in done(["kind": s == nil ? i.kind : "image", "thumb": s ?? NSNull()] as JSON) }
    }
    func convert(_ ids: [String], to format: String, done: @escaping Reply) {
        let src = items.filter { ids.contains($0.id) && $0.kind == "image" }
        io.async {
            let (type, ext): (UTType, String) = format == "jpeg" ? (.jpeg, "jpg") : format == "heic" ? (.heic, "heic") : (.png, "png")
            var made: [Item] = []
            for s in src {
                guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: s.path) as CFURL, nil) else { continue }
                let folder = self.slot(), out = folder.appendingPathComponent((s.name as NSString).deletingPathExtension + "." + ext)
                guard let dest = CGImageDestinationCreateWithURL(out as CFURL, type.identifier as CFString, 1, nil) else { continue }
                let props: CFDictionary? = format == "png" ? nil : [kCGImageDestinationLossyCompressionQuality: 0.86] as CFDictionary
                CGImageDestinationAddImageFromSource(dest, source, 0, props)
                if CGImageDestinationFinalize(dest) { made.append(self.item(folder.lastPathComponent, out)) } else { try? FileManager.default.removeItem(at: folder) }
            }
            DispatchQueue.main.async {
                self.insert(made)
                done(["message": made.isEmpty ? "Nothing converted" : "Converted \(made.count) image\(made.count == 1 ? "" : "s") to \(format.uppercased())"])
            }
        }
    }
    func makePDF(_ ids: [String], done: @escaping Reply) {
        let src = items.filter { ids.contains($0.id) }
        io.async {
            let doc = PDFDocument()
            var skipped = 0
            for s in src {
                let url = URL(fileURLWithPath: s.path)
                if s.kind == "pdf", let pdf = PDFDocument(url: url) {
                    for n in 0..<pdf.pageCount { if let page = pdf.page(at: n)?.copy() as? PDFPage { doc.insert(page, at: doc.pageCount) } }
                } else if s.kind == "image", let img = NSImage(contentsOf: url), let page = PDFPage(image: img) {
                    doc.insert(page, at: doc.pageCount)
                } else { skipped += 1 }
            }
            var made: Item?
            if doc.pageCount > 0 {
                let folder = self.slot(), out = folder.appendingPathComponent("Combined \(Self.stamp()).pdf")
                if doc.write(to: out) { made = self.item(folder.lastPathComponent, out) }
            }
            let pages = doc.pageCount
            DispatchQueue.main.async {
                if let made { self.insert([made]) }
                done(["message": made == nil ? "Couldn't make a PDF from that selection" : "Made a \(pages)-page PDF" + (skipped > 0 ? " · skipped \(skipped)" : "")])
            }
        }
    }
    func zip(_ ids: [String], done: @escaping Reply) {
        let src = urls(ids)
        guard let first = src.first else { return done(nil) }
        io.async {
            let fm = FileManager.default, folder = self.slot()
            let out = folder.appendingPathComponent(src.count == 1 ? first.lastPathComponent + ".zip" : "Archive \(Self.stamp()).zip")
            var input = first, temp: URL?
            if src.count > 1 {
                let t = fm.temporaryDirectory.appendingPathComponent("notchbox-\(UUID().uuidString)/Archive")
                try? fm.createDirectory(at: t, withIntermediateDirectories: true)
                for u in src { try? fm.copyItem(at: u, to: t.appendingPathComponent(u.lastPathComponent)) }
                input = t; temp = t.deletingLastPathComponent()
            }
            let r = Shell.run("/usr/bin/ditto", ["-c", "-k", "--sequesterRsrc", "--keepParent", input.path, out.path], timeout: 300)
            if let temp { try? fm.removeItem(at: temp) }
            let made = r.code == 0 ? self.item(folder.lastPathComponent, out) : nil
            if made == nil { try? fm.removeItem(at: folder) }
            DispatchQueue.main.async {
                if let made { self.insert([made]) }
                done(["message": made == nil ? "Zip failed" : "Zipped \(src.count) item\(src.count == 1 ? "" : "s")"])
            }
        }
    }
}
