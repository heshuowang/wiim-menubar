import AppKit
import SwiftUI

/// A borderless panel under the menu bar item that is only the album art.
/// Closes on a click outside it or Esc.
@MainActor
final class ArtPanel {
    private final class Panel: NSPanel {
        var onEscape: (() -> Void)?
        override var canBecomeKey: Bool { true }
        override func cancelOperation(_ sender: Any?) { onEscape?() }
    }

    static let side: CGFloat = 280
    private let panel: Panel
    private var outsideMonitor: Any?
    private let hyper = HyperState()

    var window: NSWindow { panel }
    var isShown: Bool { panel.isVisible }

    init(store: Store) {
        panel = Panel(
            contentRect: NSRect(x: 0, y: 0, width: Self.side, height: Self.side),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isMovable = false
        panel.onEscape = { [weak self] in self?.close() }
        panel.contentView = NSHostingView(
            rootView: ArtView(store: store, hyper: hyper, close: { [weak self] in self?.close() })
        )

        // The panel is key while open, so a local monitor sees Hyper being held.
        let hyper = hyper
        NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { e in
            hyper.held = e.modifierFlags.intersection(.deviceIndependentFlagsMask)
                .isSuperset(of: [.control, .option, .shift, .command])
            return e
        }
    }

    func show(below button: NSStatusBarButton) {
        guard let bw = button.window else { return }
        let b = bw.convertToScreen(button.convert(button.bounds, to: nil))
        let screen = bw.screen ?? NSScreen.main
        var x = b.midX - Self.side / 2
        if let f = screen?.visibleFrame {
            x = min(max(x, f.minX + 8), f.maxX - Self.side - 8)
        }
        panel.setFrame(NSRect(x: x, y: b.minY - 6 - Self.side, width: Self.side, height: Self.side), display: true)

        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }

        outsideMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.close() }
        }
    }

    func close() {
        if let m = outsideMonitor { NSEvent.removeMonitor(m) }
        outsideMonitor = nil
        guard panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.1
            panel.animator().alphaValue = 0
        }, completionHandler: { [panel] in
            Task { @MainActor in panel.orderOut(nil) }
        })
    }
}
