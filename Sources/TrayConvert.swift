import AppKit
import PDFKit
import UniformTypeIdentifiers

// Hand-written for NotchBox (not from index 3.html): document conversions the original's Convert menu doesn't have.
// Images to PNG/JPEG/HEIC still go through the original Tray.convert; everything else is handled here.
enum DocConvert {
    static let textExts: Set<String> = ["txt", "md", "markdown", "text"]

    static func attributed(_ u: URL) -> NSAttributedString? {
        let e = u.pathExtension.lowercased()
        if textExts.contains(e) {
            guard let s = (try? String(contentsOf: u, encoding: .utf8)) ?? (try? String(contentsOf: u)) else { return nil }
            return NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.black])
        }
        return try? NSAttributedString(url: u, options: [:], documentAttributes: nil)
    }

    /// Paginated US-Letter PDF with 0.75in margins. Must run on the main thread.
    static func writePDF(_ text: NSAttributedString, to out: URL) -> Bool {
        let w: CGFloat = 612, h: CGFloat = 792, m: CGFloat = 54
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: w - 2 * m, height: h - 2 * m))
        tv.textStorage?.setAttributedString(text)
        tv.isVerticallyResizable = true
        tv.textContainer?.widthTracksTextView = true
        tv.sizeToFit()
        let info = NSPrintInfo()
        info.paperSize = NSSize(width: w, height: h)
        info.leftMargin = m; info.rightMargin = m; info.topMargin = m; info.bottomMargin = m
        info.jobDisposition = .save
        info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = out
        let op = NSPrintOperation(view: tv, printInfo: info)
        op.showsPrintPanel = false; op.showsProgressPanel = false
        return op.run() && FileManager.default.fileExists(atPath: out.path)
    }

    static func writeDocx(_ text: NSAttributedString, to out: URL) -> Bool {
        guard let d = try? text.data(from: NSRange(location: 0, length: text.length), documentAttributes: [.documentType: NSAttributedString.DocumentType.officeOpenXML]) else { return false }
        return (try? d.write(to: out)) != nil
    }

    static func writeTIFF(_ u: URL, to out: URL) -> Bool {
        guard let src = CGImageSourceCreateWithURL(u as CFURL, nil), let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.tiff.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImageFromSource(dest, src, 0, nil)
        return CGImageDestinationFinalize(dest)
    }

    static func convert(_ u: URL, to fmt: String, in dir: URL) -> URL? {
        let base = u.deletingPathExtension().lastPathComponent, isPDF = u.pathExtension.lowercased() == "pdf"
        func out(_ ext: String) -> URL { dir.appendingPathComponent(base + "." + ext) }
        switch fmt {
        case "tiff": let o = out("tiff"); return writeTIFF(u, to: o) ? o : nil
        case "pdf": guard !isPDF, let a = attributed(u) else { return nil }; let o = out("pdf"); return writePDF(a, to: o) ? o : nil
        case "docx":
            let a: NSAttributedString?
            if isPDF { a = PDFDocument(url: u)?.string.map { NSAttributedString(string: $0, attributes: [.font: NSFont.systemFont(ofSize: 12)]) } } else { a = attributed(u) }
            guard let a, a.length > 0 else { return nil }
            let o = out("docx"); return writeDocx(a, to: o) ? o : nil
        case "txt":
            let s: String? = isPDF ? PDFDocument(url: u)?.string : attributed(u)?.string
            guard let s, !s.isEmpty else { return nil }
            let o = out("txt"); return (try? s.write(to: o, atomically: true, encoding: .utf8)) != nil ? o : nil
        default: return nil
        }
    }
}

extension TrayHost {
    func convertMore(_ a: JSON, reply: @escaping Reply) {
        let ids = a.strs("ids"), fmt = a.str("format") ?? "png"
        if ["png", "jpeg", "heic"].contains(fmt) { tray.convert(ids, to: fmt, done: reply); return }   // the original, unchanged
        let urls = tray.urls(ids)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("notchbox-convert-\(UUID().uuidString)")
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            var made: [URL] = []
            for u in urls { if let o = DocConvert.convert(u, to: fmt, in: dir) { made.append(o) } }
            if !made.isEmpty {
                let pb = NSPasteboard(name: NSPasteboard.Name("notchbox.convert"))
                pb.clearContents()
                pb.writeObjects(made.map { $0 as NSURL })
                self.tray.add(from: pb)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) { try? FileManager.default.removeItem(at: dir) }
            let skipped = urls.count - made.count
            reply(["message": made.isEmpty ? "Couldn't convert that" : "Converted \(made.count) item\(made.count == 1 ? "" : "s")" + (skipped > 0 ? " · skipped \(skipped)" : "")] as JSON)
        }
    }
}
