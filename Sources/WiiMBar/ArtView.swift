import SwiftUI

/// Whether Hyper (⌃⌥⇧⌘) is held while the panel is open.
final class HyperState: ObservableObject {
    // `--hyper` starts with the hotkey corners shown, to check them without a keyboard.
    @Published var held = CommandLine.arguments.contains("--hyper")
}

/// A record that spins while music plays, on a blurred copy of the art.
/// The corners show volume, source, speaker and song; holding Hyper swaps them for
/// the hotkeys. Hover shows the volume slider, the controls and the full track.
struct ArtView: View {
    @ObservedObject var store: Store
    @ObservedObject var hyper: HyperState
    var close: () -> Void = {}
    // `--hover` starts in the hover state, to check the layout without a mouse.
    @State private var hovering = CommandLine.arguments.contains("--hover")
    @State private var spinner = Spinner()

    private let side = ArtPanel.side
    private let discSide: CGFloat = 208
    private let labelSide: CGFloat = 116

    var body: some View {
        ZStack {
            background

            if store.speakers.isEmpty {
                emptyState
            } else {
                TimelineView(.animation(paused: !store.playing && !spinner.moving)) { ctx in
                    disc.rotationEffect(.degrees(spinner.angle(at: ctx.date, playing: store.playing)))
                }

                if hovering {
                    hoverOverlay
                } else if hyper.held {
                    hotkeyCorners
                } else {
                    infoCorners
                }
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .animation(.easeOut(duration: 0.12), value: hyper.held)
    }

    // MARK: Record

    @ViewBuilder
    private var background: some View {
        if let img = store.art {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: side, height: side)
                .blur(radius: 28)
                .scaleEffect(1.3)
                .clipped()
        } else {
            Rectangle().fill(.regularMaterial)
        }
        Rectangle().fill(.black.opacity(0.4))
    }

    private var disc: some View {
        ZStack {
            Circle().fill(Color(white: 0.07))
            ForEach([8.0, 20, 32, 40], id: \.self) { inset in
                Circle()
                    .inset(by: inset)
                    .stroke(.white.opacity(0.07), lineWidth: 0.5)
            }
            Group {
                if let img = store.art {
                    Image(nsImage: img).resizable().aspectRatio(contentMode: .fill)
                } else {
                    ZStack {
                        Rectangle().fill(Color(white: 0.22))
                        Image(systemName: "music.note")
                            .font(.system(size: 30, weight: .light))
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            .frame(width: labelSide, height: labelSide)
            .clipShape(Circle())
            Circle().fill(Color(white: 0.07)).frame(width: 9, height: 9)
        }
        .frame(width: discSide, height: discSide)
        .shadow(color: .black.opacity(0.35), radius: 10, y: 3)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "hifispeaker")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(.white.opacity(0.5))
            Text(store.scanning || !store.scannedOnce ? "Looking for speakers…" : "No speakers found")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.75))
            if store.scannedOnce && !store.scanning {
                Button("Scan again") { Task { await store.scan() } }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
            }
        }
    }

    // MARK: Corners

    private func corners<TL: View, TR: View, BL: View, BR: View>(
        _ tl: TL, _ tr: TR, _ bl: BL, _ br: BR
    ) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .top) { tl; Spacer(minLength: 8); tr }
            Spacer()
            HStack(alignment: .bottom) { bl; Spacer(minLength: 8); br }
        }
        .font(.system(size: 11))
        .foregroundStyle(.white.opacity(0.72))
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .transition(.opacity)
    }

    private var infoCorners: some View {
        corners(
            HStack(spacing: 4) {
                Image(systemName: store.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10))
                Text("\(store.volume)").monospacedDigit()
            },
            Text(store.source?.name ?? ""),
            // One line below the record, so the full name fits.
            HStack(spacing: 4) {
                Image(systemName: "hifispeaker.fill").font(.system(size: 10))
                Text(store.selected?.name ?? "").lineLimit(1)
            }
            .frame(maxWidth: 150, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true),
            // Two lines: kept narrow so they stay clear of the record.
            VStack(alignment: .trailing, spacing: 1) {
                if store.hasTrack {
                    Text(shortTitle(store.title))
                        .fontWeight(.medium)
                        .foregroundStyle(.white)
                    if !store.artist.isEmpty { Text(firstArtist(store.artist)) }
                }
            }
            .lineLimit(1)
            .frame(maxWidth: 98, alignment: .trailing)
        )
    }

    private var hotkeyCorners: some View {
        corners(
            HStack(spacing: 3) { key("↑"); key("↓"); Text("volume") },
            HStack(spacing: 3) { key("←"); key("→"); Text("skip") },
            HStack(spacing: 3) { key("S"); Text("speaker") },
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 3) { key("P"); Text("play") }
                HStack(spacing: 3) { key("M"); Text("mute") }
            }
        )
    }

    private func key(_ k: String) -> some View {
        Text(k)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 3)
            .frame(minWidth: 15, minHeight: 15)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(.white.opacity(0.45), lineWidth: 0.5))
    }

    // MARK: Hover

    private var hoverOverlay: some View {
        ZStack {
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
        .transition(.opacity)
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

/// Turns the record: one turn every 8 s while playing, easing to a stop on pause.
final class Spinner {
    private var angle = 0.0
    private var speed = 0.0 // degrees per second
    private var last: Date?
    private static let playingSpeed = 45.0

    var moving: Bool { speed > 0 }

    func angle(at date: Date, playing: Bool) -> Double {
        let dt = last.map { min(max(date.timeIntervalSince($0), 0), 0.1) } ?? 0
        last = date
        let target = playing ? Self.playingSpeed : 0
        speed += (target - speed) * (1 - exp(-dt / 0.6))
        if !playing && speed < 0.5 { speed = 0 }
        angle = (angle + speed * dt).truncatingRemainder(dividingBy: 360)
        return angle
    }
}
