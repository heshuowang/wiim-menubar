import AppKit

// Talks to WiiM (LinkPlay) speakers over their local HTTPS API:
// https://<ip>/httpapi.asp?command=...
// Ported from internal/wiim in skrulling/wiim-tui-controller.

enum WiiMError: Error {
    case badURL
    case http(Int)
    case reply(String)
}

struct Member: Hashable {
    var name: String
    var uuid: String
    var ip: String
    var volume: Int
    var muted: Bool
}

struct Speaker: Identifiable, Hashable {
    let id: String // uuid, upper case
    var name: String
    var host: String
    var isFollower: Bool
    var followers: [Member]
}

struct PlayerStatus {
    var state: String // stop, play, loading, pause
    var mode: Int
    var volume: Int
    var muted: Bool
    var title: String
    var artist: String

    var playing: Bool { state == "play" || state == "loading" }
}

struct Meta: Equatable {
    var title: String
    var artist: String
    var album: String
    var artURL: String
}

final class WiiMClient: NSObject, URLSessionDelegate, @unchecked Sendable {
    static let shared = WiiMClient()

    private lazy var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 4
        c.httpMaximumConnectionsPerHost = 2
        return URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }()

    // The speakers use a self-signed certificate. Accept it only for
    // addresses on the local network.
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = space.serverTrust, isLocalIPv4(space.host) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }

    // MARK: Raw commands

    func command(_ host: String, _ cmd: String) async throws -> Data {
        // The API wants ':' literally, so only escape what can't go in a URL.
        var esc = ""
        for ch in cmd {
            switch ch {
            case " ": esc += "%20"
            case "&": esc += "%26"
            case "#": esc += "%23"
            case "+": esc += "%2B"
            case "%": esc += "%25"
            case "\"": esc += "%22"
            case "<": esc += "%3C"
            case ">": esc += "%3E"
            default: esc.append(ch)
            }
        }
        guard let url = URL(string: "https://\(host)/httpapi.asp?command=\(esc)") else {
            throw WiiMError.badURL
        }
        let (data, resp) = try await session.data(from: url)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw WiiMError.http(code) }
        return data
    }

    func json(_ host: String, _ cmd: String) async throws -> [String: Any] {
        let data = try await command(host, cmd)
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw WiiMError.reply(String(decoding: data.prefix(80), as: UTF8.self))
        }
        return obj
    }

    /// Runs a command whose reply is "OK" or {"status":"OK"}.
    func ok(_ host: String, _ cmd: String) async throws {
        let s = String(decoding: try await command(host, cmd), as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard s == "OK" || s.contains("\"OK\"") else { throw WiiMError.reply(String(s.prefix(80))) }
    }

    // MARK: Reads

    func speaker(host: String, fallbackName: String) async -> Speaker? {
        guard let info = try? await json(host, "getStatusEx") else { return nil }
        let uuid = str(info, "uuid").uppercased()
        guard !uuid.isEmpty else { return nil }
        let name = str(info, "DeviceName")
        let follower = str(info, "group") == "1"
        var s = Speaker(
            id: uuid,
            name: name.isEmpty ? fallbackName : name,
            host: host,
            isFollower: follower,
            followers: []
        )
        if !follower { s.followers = (try? await group(host)) ?? [] }
        return s
    }

    /// Who follows this main speaker (multiroom:getSlaveList, undocumented).
    func group(_ host: String) async throws -> [Member] {
        let g = try await json(host, "multiroom:getSlaveList")
        let list = g["slave_list"] as? [[String: Any]] ?? []
        return list.map {
            Member(
                name: str($0, "name"),
                uuid: str($0, "uuid").uppercased(),
                ip: str($0, "ip"),
                volume: int($0, "volume"),
                muted: int($0, "mute") == 1
            )
        }
    }

    func status(_ host: String) async throws -> PlayerStatus {
        let r = try await json(host, "getPlayerStatus")
        return PlayerStatus(
            state: str(r, "status"),
            mode: int(r, "mode"),
            volume: int(r, "vol"),
            muted: str(r, "mute") == "1",
            title: unhex(str(r, "Title")),
            artist: unhex(str(r, "Artist"))
        )
    }

    func meta(_ host: String) async throws -> Meta {
        let r = try await json(host, "getMetaInfo")
        let m = r["metaData"] as? [String: Any] ?? [:]
        // Some keys carry a trailing space ("albumArtURI "), so match loosely.
        func get(_ k: String) -> String {
            for (key, _) in m where key.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(k) == .orderedSame {
                return cleanMeta(str(m, key))
            }
            return ""
        }
        return Meta(title: get("title"), artist: get("artist"), album: get("album"), artURL: get("albumArtURI"))
    }

    func image(_ url: String) async -> NSImage? {
        guard url.hasPrefix("http://") || url.hasPrefix("https://"), let u = URL(string: url),
              let (data, resp) = try? await session.data(from: u),
              (resp as? HTTPURLResponse)?.statusCode == 200, data.count < 5 << 20
        else { return nil }
        return NSImage(data: data)
    }
}

// MARK: Helpers

/// Turns the documented getPlayerStatus `mode` number into a label.
func sourceName(_ mode: Int) -> String {
    switch mode {
    case 1: return "AirPlay"
    case 2: return "DLNA"
    case 11: return "USB"
    case 16: return "SD card"
    case 10...19: return "Network"
    case 31: return "Spotify"
    case 32: return "TIDAL"
    case 40: return "Line-in"
    case 41: return "Bluetooth"
    case 42: return "External storage"
    case 43: return "Optical"
    case 50: return "Mirror"
    case 99: return "Grouped"
    default: return "Mode \(mode)"
    }
}

private func str(_ d: [String: Any], _ k: String) -> String {
    if let s = d[k] as? String { return s }
    if let n = d[k] as? NSNumber { return n.stringValue }
    return ""
}

private func int(_ d: [String: Any], _ k: String) -> Int {
    Int(str(d, k).trimmingCharacters(in: .whitespaces)) ?? 0
}

/// Decodes the hex-encoded Title/Artist fields of getPlayerStatus.
private func unhex(_ s: String) -> String {
    guard !s.isEmpty, s.count % 2 == 0, s.allSatisfy(\.isHexDigit) else { return cleanMeta(s) }
    var bytes: [UInt8] = []
    var i = s.startIndex
    while i < s.endIndex {
        let j = s.index(i, offsetBy: 2)
        guard let b = UInt8(s[i..<j], radix: 16) else { return cleanMeta(s) }
        bytes.append(b)
        i = j
    }
    return cleanMeta(String(decoding: bytes, as: UTF8.self))
}

private func cleanMeta(_ s: String) -> String {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    return ["unknown", "unknow", "un_known"].contains(t.lowercased()) ? "" : t
}

func isLocalIPv4(_ host: String) -> Bool {
    let p = host.split(separator: ".").compactMap { Int($0) }
    guard p.count == 4 else { return false }
    return p[0] == 10 || (p[0] == 192 && p[1] == 168) || (p[0] == 172 && (16...31).contains(p[1]))
        || (p[0] == 169 && p[1] == 254)
}
