import Foundation
import Darwin

/// Listens to macOS's device service (usbmuxd) and calls back when an iOS device appears or disappears (USB or Wi-Fi).
/// No polling: the thread blocks on the socket until usbmuxd sends an event.
final class PhoneWatcher {
    var onAttached: (() -> Void)?
    var onDetached: (() -> Void)?

    func start() {
        Thread.detachNewThread { [self] in
            while true { run(); Thread.sleep(forTimeInterval: 5) }   // if usbmuxd restarts, reconnect
        }
    }

    private func run() {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let path = Array("/var/run/usbmuxd".utf8CString)
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in
            for (i, c) in path.enumerated() where i < buf.count { buf[i] = UInt8(bitPattern: c) }
        }
        let rc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard rc == 0 else { return }

        let msg: [String: Any] = ["MessageType": "Listen", "ClientVersionString": "notchbox", "ProgName": "notchbox", "kLibUSBMuxVersion": 3]
        guard let body = try? PropertyListSerialization.data(fromPropertyList: msg, format: .xml, options: 0) else { return }
        var pkt = Data()
        for v in [UInt32(16 + body.count), 1, 8, 1] { var le = v.littleEndian; pkt.append(Data(bytes: &le, count: 4)) }   // length, version, plist request, tag
        pkt.append(body)
        guard writeAll(fd, pkt) else { return }

        while true {
            guard let h = readN(fd, 16) else { return }
            var len: UInt32 = 0
            withUnsafeMutableBytes(of: &len) { h.copyBytes(to: $0, count: 4) }
            len = UInt32(littleEndian: len)
            guard len >= 16, let b = readN(fd, Int(len) - 16) else { return }
            guard let p = (try? PropertyListSerialization.propertyList(from: b, options: [], format: nil)) as? [String: Any],
                  let t = p["MessageType"] as? String else { continue }
            if t == "Attached" { onAttached?() } else if t == "Detached" { onDetached?() }
        }
    }

    private func writeAll(_ fd: Int32, _ d: Data) -> Bool {
        var sent = 0
        return d.withUnsafeBytes { raw in
            while sent < d.count {
                let n = write(fd, raw.baseAddress! + sent, d.count - sent)
                if n <= 0 { return false }
                sent += n
            }
            return true
        }
    }

    private func readN(_ fd: Int32, _ n: Int) -> Data? {
        var out = Data(capacity: n)
        var buf = [UInt8](repeating: 0, count: max(n, 1))
        while out.count < n {
            let r = read(fd, &buf, n - out.count)
            if r <= 0 { return nil }
            out.append(buf, count: r)
        }
        return out
    }
}
