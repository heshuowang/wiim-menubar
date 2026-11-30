import AppKit
import Combine

/// App state: the speakers, which one is selected, and what it plays.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var speakers: [Speaker] = []
    @Published private(set) var selectedID: String?
    @Published private(set) var status: PlayerStatus?
    @Published private(set) var meta: Meta?
    @Published private(set) var art: NSImage?
    @Published private(set) var volume = 0
    @Published private(set) var muted = false
    @Published private(set) var scanning = false
    @Published private(set) var scannedOnce = false

    private let client = WiiMClient.shared
    private var timer: Timer?
    private var artURL: String?
    private var refreshing = false
    // After a local volume change, polling doesn't overwrite it for a moment.
    private var holdUntil = Date.distantPast
    private var sending = false
    private var pendingSend = false
    private var sentVolume = 0

    init() {
        selectedID = UserDefaults.standard.string(forKey: "selectedSpeaker")
    }

    // MARK: Derived

    var selected: Speaker? {
        speakers.first { $0.id == selectedID } ?? speakers.first { !$0.isFollower }
    }

    /// The speaker that controls playback: the selected one, or its main speaker.
    var leader: Speaker? {
        guard let s = selected else { return nil }
        if !s.isFollower { return s }
        return speakers.first { $0.followers.contains { $0.uuid == s.id } } ?? s
    }

    var title: String {
        let t = meta?.title ?? ""
        return t.isEmpty ? (status?.title ?? "") : t
    }

    var artist: String {
        let a = meta?.artist ?? ""
        return a.isEmpty ? (status?.artist ?? "") : a
    }

    var playing: Bool { status?.playing ?? false }

    /// What is playing on the speaker, and where to open it (app first, then web).
    struct Source {
        var name: String
        var app: URL?
        var web: URL?
        var canOpen: Bool { web != nil }
    }

    var source: Source? {
        guard let mode = status?.mode, mode != 0 else { return nil }
        switch mode {
        case 31: return Source(name: "Spotify", app: URL(string: "spotify:"), web: URL(string: "https://open.spotify.com"))
        case 32: return Source(name: "TIDAL", app: URL(string: "tidal:"), web: URL(string: "https://listen.tidal.com"))
        default: return Source(name: sourceName(mode))
        }
    }

    /// Opens the source app if it is installed, otherwise its web player.
    func openSource() {
        guard let s = source, let web = s.web else { return }
        if let app = s.app, NSWorkspace.shared.urlForApplication(toOpen: app) != nil {
            NSWorkspace.shared.open(app)
        } else {
            NSWorkspace.shared.open(web)
        }
    }

    /// Something is loaded (playing or paused) with a title.
    var hasTrack: Bool {
        guard let s = status else { return false }
        return s.state != "stop" && !title.isEmpty
    }

    // MARK: Lifecycle

    func start() {
        // `--no-speakers` skips discovery, to check the state a Mac without speakers sees.
        if CommandLine.arguments.contains("--no-speakers") {
            scannedOnce = true
            return
        }
        Task { await scan() }
        timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.tick() }
        }
    }

    /// Polls the speaker. With no speakers yet, scans again every few seconds:
    /// the first scan often runs while macOS still shows the Local Network prompt,
    /// so it finds nothing, and Allow must take effect without a restart.
    private var lastScan = Date.distantPast
    private func tick() async {
        if speakers.isEmpty {
            guard !scanning, Date().timeIntervalSince(lastScan) > 5 else { return }
            await scan()
        } else {
            await refresh()
        }
    }

    func scan() async {
        guard !scanning else { return }
        scanning = true
        defer { scanning = false; scannedOnce = true; lastScan = Date() }

        // Known addresses answer in a fraction of a second; show those first.
        let cached = UserDefaults.standard.stringArray(forKey: "hosts") ?? []
        if speakers.isEmpty, !cached.isEmpty {
            let quick = await Discovery.discover(client: client, extraHosts: cached, browse: false)
            if !quick.isEmpty { speakers = quick; await refresh() }
        }
        let found = await Discovery.discover(client: client, extraHosts: cached, browse: true)
        if !found.isEmpty {
            speakers = found
            UserDefaults.standard.set(found.map(\.host), forKey: "hosts")
        }
        await refresh()
    }

    func refresh() async {
        guard !refreshing, let lead = leader, let sel = selected else { return }
        refreshing = true
        defer { refreshing = false }

        guard let st = try? await client.status(lead.host) else { return }
        status = st

        if let members = try? await client.group(lead.host),
           let i = speakers.firstIndex(where: { $0.id == lead.id }) {
            speakers[i].followers = members
        }

        if Date() > holdUntil, !sending {
            if sel.isFollower, let m = leader?.followers.first(where: { $0.uuid == sel.id }) {
                volume = m.volume
                muted = m.muted
            } else {
                volume = st.volume
                muted = st.muted
            }
            sentVolume = volume
        }

        if let m = try? await client.meta(lead.host) {
            if m != meta { meta = m }
            if m.artURL != artURL {
                artURL = m.artURL
                art = await client.image(m.artURL)
            }
        }
    }

    // MARK: Actions

    func select(_ id: String) {
        guard id != selected?.id else { return }
        selectedID = id
        UserDefaults.standard.set(id, forKey: "selectedSpeaker")
        status = nil
        meta = nil
        art = nil
        artURL = nil
        holdUntil = .distantPast
        Task { await refresh() }
    }

    /// Moves to the next main speaker (or group).
    func selectNext() {
        let mains = speakers.filter { !$0.isFollower }
        guard !mains.isEmpty else { return }
        let i = mains.firstIndex { $0.id == leader?.id } ?? -1
        select(mains[(i + 1) % mains.count].id)
    }

    func changeVolume(by delta: Int) { setVolume(volume + delta) }

    func setVolume(_ value: Int) {
        let v = min(100, max(0, value))
        guard v != volume, selected != nil else { return }
        volume = v
        holdUntil = Date().addingTimeInterval(2.5)
        pendingSend = true
        if !sending { Task { await flushVolume() } }
    }

    /// Sends the latest volume; drops the in-between values while one is in flight.
    /// On a main speaker, followers move by the same amount so a group keeps its balance.
    private func flushVolume() async {
        sending = true
        defer { sending = false }
        while pendingSend {
            pendingSend = false
            guard let sel = selected, let lead = leader else { return }
            let target = volume
            let delta = target - sentVolume
            if sel.isFollower {
                try? await client.ok(lead.host, "multiroom:SlaveVolume:\(sel.host):\(target)")
            } else {
                try? await client.ok(sel.host, "setPlayerCmd:vol:\(target)")
                if delta != 0, let i = speakers.firstIndex(where: { $0.id == sel.id }) {
                    for (j, f) in speakers[i].followers.enumerated() {
                        let nv = min(100, max(0, f.volume + delta))
                        try? await client.ok(sel.host, "multiroom:SlaveVolume:\(f.ip):\(nv)")
                        if j < speakers[i].followers.count { speakers[i].followers[j].volume = nv }
                    }
                }
            }
            sentVolume = target
            holdUntil = Date().addingTimeInterval(1.5)
        }
    }

    func toggleMute() {
        guard let sel = selected, let lead = leader else { return }
        let m = !muted
        muted = m
        holdUntil = Date().addingTimeInterval(2.5)
        Task {
            if sel.isFollower {
                try? await client.ok(lead.host, "multiroom:SlaveMute:\(sel.host):\(m ? 1 : 0)")
            } else {
                try? await client.ok(sel.host, "setPlayerCmd:mute:\(m ? 1 : 0)")
            }
        }
    }

    func togglePlay() {
        if var s = status {
            s.state = s.playing ? "pause" : "play"
            status = s
        }
        transport("setPlayerCmd:onepause")
    }

    func next() { transport("setPlayerCmd:next") }
    func previous() { transport("setPlayerCmd:prev") }

    private func transport(_ cmd: String) {
        guard let lead = leader else { return }
        Task {
            _ = try? await client.command(lead.host, cmd)
            try? await Task.sleep(for: .milliseconds(400))
            await refresh()
        }
    }
}
