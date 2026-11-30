import Foundation
import Network

/// Finds speakers via Bonjour (_linkplay._tcp) plus known addresses,
/// then asks each one for its device info and group.
enum Discovery {
    static func discover(client: WiiMClient, extraHosts: [String], browse: Bool) async -> [Speaker] {
        var hosts: [String: String] = [:]
        for h in extraHosts { hosts[h] = "" }
        if browse {
            for (ip, name) in await self.browse(seconds: 2) { hosts[ip] = name }
        }
        let found = await withTaskGroup(of: Speaker?.self) { g in
            for (host, name) in hosts {
                g.addTask { await client.speaker(host: host, fallbackName: name) }
            }
            var out: [String: Speaker] = [:]
            for await s in g { if let s { out[s.id] = s } }
            return Array(out.values)
        }
        return sorted(found)
    }

    /// Main speakers by name, each followed by its followers.
    static func sorted(_ speakers: [Speaker]) -> [Speaker] {
        var leaderOf: [String: String] = [:]
        for s in speakers { for f in s.followers { leaderOf[f.uuid] = s.name } }
        func key(_ s: Speaker) -> String {
            if let l = leaderOf[s.id] { return l.lowercased() + "\u{1}" + s.name.lowercased() }
            return s.name.lowercased()
        }
        return speakers.sorted { key($0) < key($1) }
    }

    private final class Box: @unchecked Sendable {
        var results = Set<NWBrowser.Result>()
    }

    static func browse(seconds: Double) async -> [String: String] {
        let queue = DispatchQueue(label: "wiimbar.browse")
        let box = Box()
        let browser = NWBrowser(for: .bonjour(type: "_linkplay._tcp", domain: "local."), using: .tcp)
        browser.browseResultsChangedHandler = { results, _ in box.results = results }
        browser.start(queue: queue)
        try? await Task.sleep(for: .seconds(seconds))
        let results = queue.sync { box.results }
        browser.cancel()

        return await withTaskGroup(of: (String, String)?.self) { g in
            for r in results {
                guard case let .service(name, _, _, _) = r.endpoint else { continue }
                g.addTask {
                    guard let ip = await resolve(r.endpoint) else { return nil }
                    return (ip, name.replacingOccurrences(of: "\\ ", with: " "))
                }
            }
            var out: [String: String] = [:]
            for await x in g { if let x { out[x.0] = x.1 } }
            return out
        }
    }

    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false
        func run(_ f: () -> Void) {
            lock.lock(); defer { lock.unlock() }
            if !done { done = true; f() }
        }
    }

    /// Resolves a Bonjour service to its IPv4 address by connecting to it.
    private static func resolve(_ endpoint: NWEndpoint) async -> String? {
        let params = NWParameters.tcp
        if let ip = params.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let conn = NWConnection(to: endpoint, using: params)
        return await withCheckedContinuation { cont in
            let once = Once()
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    var ip: String?
                    if case let .hostPort(host, _)? = conn.currentPath?.remoteEndpoint, case let .ipv4(a) = host {
                        ip = "\(a)".components(separatedBy: "%").first
                    }
                    conn.cancel()
                    once.run { cont.resume(returning: ip) }
                case .failed, .cancelled:
                    once.run { cont.resume(returning: nil) }
                default:
                    break
                }
            }
            conn.start(queue: .global())
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) {
                conn.cancel()
                once.run { cont.resume(returning: nil) }
            }
        }
    }
}
