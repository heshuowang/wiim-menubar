import AppKit
import SwiftUI

/// A small pill near the bottom of the screen, shown after a hotkey.
@MainActor
final class HUD {
    final class Model: ObservableObject {
        @Published var symbol = "speaker.wave.2.fill"
        @Published var text = ""
        @Published var value: Double?
    }

    private let model = Model()
    private let panel: NSPanel
    private var hideWork: DispatchWorkItem?

    init() {
        panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 260, height: 48),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: true
        )
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.contentView = NSHostingView(rootView: HUDView(model: model))
    }

    func show(symbol: String, text: String = "", value: Double? = nil) {
        model.symbol = symbol
        model.text = text
        model.value = value

        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            let size = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: f.midX - size.width / 2, y: f.minY + 90))
        }
        hideWork?.cancel()
        panel.alphaValue = 1
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.3
                self.panel.animator().alphaValue = 0
            }, completionHandler: {
                Task { @MainActor in
                    if self.panel.alphaValue == 0 { self.panel.orderOut(nil) }
                }
            })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }
}

private struct HUDView: View {
    @ObservedObject var model: HUD.Model

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: model.symbol)
                .font(.system(size: 15, weight: .medium))
                .frame(width: 20)
            if let v = model.value {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.primary.opacity(0.15))
                        Capsule().fill(.primary).frame(width: g.size.width * v)
                    }
                }
                .frame(width: 150, height: 4)
            } else {
                Text(model.text)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 190, alignment: .leading)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: 40)
        .background(.regularMaterial, in: Capsule())
        .frame(width: 260, height: 48)
    }
}
