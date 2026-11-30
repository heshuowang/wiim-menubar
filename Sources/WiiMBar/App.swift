import AppKit
import Carbon

@main
enum WiiMBarApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = Store()
    private var statusItem: StatusItemController?
    private var hotKeys: HotKeys?
    private var hud: HUD?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let status = StatusItemController(store: store)
        let hud = HUD()
        let keys = HotKeys()
        statusItem = status
        self.hud = hud
        hotKeys = keys

        let store = store
        func showVolume() {
            hud.show(symbol: store.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", value: Double(store.volume) / 100)
        }
        func showTrackSoon() {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                hud.show(symbol: "music.note", text: store.title.isEmpty ? "Nothing playing" : store.title)
            }
        }

        keys.register(kVK_ANSI_P) {
            store.togglePlay()
            hud.show(symbol: store.playing ? "play.fill" : "pause.fill", text: store.title)
        }
        keys.register(kVK_UpArrow) { store.changeVolume(by: 2); showVolume() }
        keys.register(kVK_DownArrow) { store.changeVolume(by: -2); showVolume() }
        keys.register(kVK_RightArrow) { store.next(); hud.show(symbol: "forward.fill", text: "Next"); showTrackSoon() }
        keys.register(kVK_LeftArrow) { store.previous(); hud.show(symbol: "backward.fill", text: "Previous"); showTrackSoon() }
        keys.register(kVK_ANSI_M) { store.toggleMute(); showVolume() }
        keys.register(kVK_ANSI_S) {
            store.selectNext()
            hud.show(symbol: "hifispeaker.fill", text: store.selected?.name ?? "No speakers")
        }
        keys.register(kVK_ANSI_W) { status.togglePopover() }

        store.start()

        // `open WiiMBar.app --args --show` opens the album art at launch.
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { status.togglePopover() }
        }
    }
}
