import Foundation
import Network

/// Tiny local HTTP listener so the iPhone (iOS Shortcuts automation) can tell NotchBox when Low Power Mode turns on/off.
///   GET http://<mac>.local:47865/lowpower/on?k=<token>    and    .../lowpower/off?k=<token>
/// The token (random, stored in UserDefaults as "phoneToken") stops other devices on the network from flipping it.
final class PhoneLink {
    var onLowPower: ((Bool) -> Void)?
    var onFakeMax: ((Bool) -> Void)?   // TEMP test hook: pretend an AirPods Max is connected
    let token: String
    private var listener: NWListener?
    static let port: UInt16 = 47865

    init() {
        if let t = UserDefaults.standard.string(forKey: "phoneToken") { token = t }
        else { token = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased(); UserDefaults.standard.set(token, forKey: "phoneToken") }
    }

    func start() {
        guard let l = try? NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: PhoneLink.port)!) else { return }
        listener = l
        l.newConnectionHandler = { [weak self] c in
            c.start(queue: .global())
            c.receive(minimumIncompleteLength: 1, maximumLength: 4096) { data, _, _, _ in
                var status = "400 Bad Request"
                if let data = data, let req = String(data: data, encoding: .utf8),
                   let line = req.split(separator: "\r\n").first {
                    let parts = line.split(separator: " ")
                    if parts.count >= 2, let comps = URLComponents(string: String(parts[1])) {
                        let k = comps.queryItems?.first(where: { $0.name == "k" })?.value
                        if k != self?.token { status = "403 Forbidden" }
                        else if comps.path == "/lowpower/on"  { self?.onLowPower?(true);  status = "200 OK" }
                        else if comps.path == "/lowpower/off" { self?.onLowPower?(false); status = "200 OK" }
                        else if comps.path == "/fake/max/on"  { self?.onFakeMax?(true);  status = "200 OK" }
                        else if comps.path == "/fake/max/off" { self?.onFakeMax?(false); status = "200 OK" }
                        else { status = "404 Not Found" }
                    }
                }
                let resp = "HTTP/1.1 \(status)\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok"
                c.send(content: resp.data(using: .utf8), completion: .contentProcessed { _ in c.cancel() })
            }
        }
        l.start(queue: .global())
    }
}
