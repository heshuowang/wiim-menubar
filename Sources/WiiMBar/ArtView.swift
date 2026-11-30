import SwiftUI

/// Only the album art, edge to edge. Hover shows a volume slider across the top,
/// the controls in the centre and the track at the bottom. Scroll also sets the volume.
struct ArtView: View {
    @ObservedObject var store: Store
    var close: () -> Void = {}
    // `--hover` starts in the hover state, to check the layout without a mouse.
    @State private var hovering = CommandLine.arguments.contains("--hover")

    var body: some View {
        ZStack {
            artwork

            if hovering && !store.speakers.isEmpty {
                Rectangle().fill(.black.opacity(0.42))

                HStack(spacing: 30) {
                    control("backward.fill", 22) { store.previous() }
                    control(store.playing ? "pause.fill" : "play.fill", 34) { store.togglePlay() }
                    control("forward.fill", 22) { store.next() }
                }

                VStack(alignment: .leading, spacing: 0) {
                    volumeSlider
                    Spacer()
                    Text(store.hasTrack ? store.title : "Nothing playing")
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(2)
                    if store.hasTrack && !store.artist.isEmpty {
                        Text(store.artist)
                            .font(.system(size: 11))
                            .opacity(0.75)
                            .lineLimit(1)
                    }
                    speakerSourceRow
                        .padding(.top, 6)
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
            }
        }
        .frame(width: ArtPanel.side, height: ArtPanel.side)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }

    private var volumeSlider: some View {
        HStack(spacing: 8) {
            Button { store.toggleMute() } label: {
                Image(systemName: store.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 12))
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.25))
                    Capsule()
                        .fill(.white.opacity(store.muted ? 0.4 : 1))
                        .frame(width: g.size.width * CGFloat(store.volume) / 100)
                }
                .frame(height: 5)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { v in
                            store.setVolume(Int((v.location.x / g.size.width * 100).rounded()))
                        }
                )
            }
            .frame(height: 18)

            Text("\(store.volume)")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .frame(width: 22, alignment: .trailing)
        }
    }

    /// Speaker (opens the speaker list) on the left, source (opens the app or web player) on the right.
    private var speakerSourceRow: some View {
        HStack(spacing: 4) {
            Button { SpeakerMenu.shared.show(store: store) } label: {
                HStack(spacing: 4) {
                    Image(systemName: "hifispeaker.fill").font(.system(size: 10))
                    Text(store.selected?.name ?? "").lineLimit(1)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 8)

            if let source = store.source {
                if source.canOpen {
                    Button {
                        store.openSource()
                        close()
                    } label: {
                        HStack(spacing: 2) {
                            Text(source.name)
                            Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .semibold))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(source.name)
                }
            }
        }
        .font(.system(size: 11))
        .opacity(0.75)
    }

    @ViewBuilder
    private var artwork: some View {
        if let img = store.art {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ZStack {
                Rectangle().fill(.regularMaterial)
                VStack(spacing: 10) {
                    Image(systemName: store.speakers.isEmpty ? "hifispeaker" : "music.note")
                        .font(.system(size: 44, weight: .light))
                        .foregroundStyle(.tertiary)
                    if store.speakers.isEmpty {
                        Text(store.scanning || !store.scannedOnce ? "Looking for speakers…" : "No speakers found")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        if store.scannedOnce && !store.scanning {
                            Button("Scan again") { Task { await store.scan() } }
                                .buttonStyle(.link)
                                .font(.system(size: 11))
                        }
                    }
                }
            }
        }
    }

    private func control(_ symbol: String, _ size: CGFloat, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size))
                .foregroundStyle(.white)
                .frame(width: size + 16, height: size + 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
