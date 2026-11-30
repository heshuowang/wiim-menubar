import AppKit
import Combine
import ServiceManagement
import SwiftUI

/// The menu bar item is the controller:
/// - click the track: play / pause
/// - click the speaker icon: open the album art
/// - scroll: volume
/// - right-click or ⌥-click: speakers and settings
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    private let store: Store
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let artPanel: ArtPanel
    private var cancellable: AnyCancellable?
    private var scrollMonitor: Any?
    private var scrollAccumulator: CGFloat = 0
    private static let iconWidth: CGFloat = 26
    private static let maxTitle = 32

    init(store: Store) {
        self.store = store
        artPanel = ArtPanel(store: store)
        super.init()

        if let button = item.button {
            button.target = self
            button.action = #selector(clicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            button.imagePosition = .imageLeading
        }

        cancellable = store.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.update() }
        }

        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            guard let self else { return e }
            let onItem = e.window != nil && e.window === self.item.button?.window
            let onArt = self.artPanel.isShown && e.window === self.artPanel.window
            guard onItem || onArt else { return e }
            self.scrolled(e)
            return nil
        }
        update()
    }

    // MARK: Drawing

    private func update() {
        guard let button = item.button else { return }
        let symbol: String
        var value: Double?
        if store.speakers.isEmpty {
            symbol = "hifispeaker"
        } else if store.muted {
            symbol = "speaker.slash.fill"
        } else {
            symbol = "speaker.wave.3.fill"
            value = Double(store.volume) / 100
        }
        let desc = store.speakers.isEmpty ? "WiiM" : "Volume \(store.volume)"
        let img: NSImage?
        if let value {
            img = NSImage(systemSymbolName: symbol, variableValue: value, accessibilityDescription: desc)
        } else {
            img = NSImage(systemSymbolName: symbol, accessibilityDescription: desc)
        }
        img?.isTemplate = true
        button.image = img

        if store.hasTrack {
            var text = store.artist.isEmpty ? store.title : "\(store.title) · \(store.artist)"
            if text.count > Self.maxTitle { text = String(text.prefix(Self.maxTitle - 1)) + "…" }
            let color: NSColor = store.playing ? .labelColor : .secondaryLabelColor
            button.attributedTitle = NSAttributedString(
                string: " " + text,
                attributes: [.font: NSFont.menuBarFont(ofSize: 0), .foregroundColor: color]
            )
        } else {
            button.title = ""
        }
    }

    // MARK: Input

    @objc private func clicked(_ sender: NSStatusBarButton) {
        guard let e = NSApp.currentEvent else { return }
        if e.type == .rightMouseUp || e.modifierFlags.contains(.option) || e.modifierFlags.contains(.control) {
            showMenu(from: sender)
            return
        }
        let x = sender.convert(e.locationInWindow, from: nil).x
        if store.hasTrack && x > Self.iconWidth {
            store.togglePlay()
        } else {
            togglePopover()
        }
    }

    private func scrolled(_ e: NSEvent) {
        // Positive = wheel or fingers moved up, whatever the scroll direction setting.
        var d = e.scrollingDeltaY
        if e.isDirectionInvertedFromDevice { d = -d }
        if e.hasPreciseScrollingDeltas {
            scrollAccumulator += d / 6
        } else {
            scrollAccumulator += d > 0 ? 2 : (d < 0 ? -2 : 0)
        }
        let steps = Int(scrollAccumulator)
        guard steps != 0 else { return }
        scrollAccumulator -= CGFloat(steps)
        store.changeVolume(by: steps)
    }

    func togglePopover() {
        guard let button = item.button else { return }
        if artPanel.isShown {
            artPanel.close()
        } else {
            artPanel.show(below: button)
        }
    }

    // MARK: Menu

    private func showMenu(from button: NSStatusBarButton) {
        let menu = NSMenu()

        if store.speakers.isEmpty {
            let none = NSMenuItem(title: store.scanning ? "Looking for speakers…" : "No speakers found", action: nil, keyEquivalent: "")
            none.isEnabled = false
            menu.addItem(none)
        }
        for s in store.speakers {
            let mi = NSMenuItem(title: s.name, action: #selector(pickSpeaker(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = s.id
            mi.indentationLevel = s.isFollower ? 1 : 0
            mi.state = s.id == store.selected?.id ? .on : .off
            menu.addItem(mi)
        }
        menu.addItem(.separator())

        let scan = NSMenuItem(title: "Scan again", action: #selector(rescan), keyEquivalent: "")
        scan.target = self
        menu.addItem(scan)

        let keys = NSMenuItem(title: "Hotkeys", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for (k, what) in HotKeys.list {
            let mi = NSMenuItem(title: "\(k)\t\(what)", action: nil, keyEquivalent: "")
            mi.isEnabled = false
            sub.addItem(mi)
        }
        keys.submenu = sub
        menu.addItem(keys)

        let login = NSMenuItem(title: "Open at login", action: #selector(toggleLogin), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit WiiMBar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 5), in: button)
    }

    @objc private func pickSpeaker(_ sender: NSMenuItem) {
        if let id = sender.representedObject as? String { store.select(id) }
    }

    @objc private func rescan() {
        Task { await store.scan() }
    }

    @objc private func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
        } catch {
            NSSound.beep()
        }
    }
}
