# WiiMBar

A minimal macOS menu bar controller for WiiM speakers. The menu bar item is the
controller; a spinning record is the only window.

- **Menu bar:** shows what's playing, with the volume in the speaker icon.
  Click the track to play or pause. Scroll on it to change the volume.
- **Record:** click the speaker icon. The album art spins on a record while
  music plays and eases to a stop when you pause. The corners show the volume,
  the source, the speaker and the song. Hold Hyper to see the hotkeys there instead.
- **Hover the record** for a volume slider, the controls, the full track, the
  speaker list and a link to the source (Spotify, TIDAL: the app, or the web
  player if the app isn't installed).
- **Hotkeys:** work from any app (see below).
- Finds your speakers by itself. No account, no cloud.

## Install

Paste this in Terminal. It builds WiiMBar on your Mac, puts it in Applications
and opens it:

```bash
curl -fsSL https://raw.githubusercontent.com/heshuowang/wiim-menubar/main/install.sh | sh
```

Then click **Allow** when macOS asks about Local Network. WiiMBar needs it to
find the speakers. Run the same line to update.

Needs macOS 14 or later and Apple's developer tools (`xcode-select --install`;
the full Xcode isn't needed). Your Mac must be on the same network as the speakers.

**Why build it?** WiiMBar isn't notarised by Apple. macOS blocks Local Network
for a downloaded app that isn't notarised, without asking, so the zip in
Releases finds no speakers. A build made on your own Mac doesn't have that problem.

### Troubleshooting

- **Plain box icon, no speakers:** check System Settings > Privacy & Security >
  Local Network and turn WiiMBar on. If it isn't listed, install with the line
  above instead of the zip.
- **Still nothing:** your Mac must be on the same Wi-Fi as the speakers. Guest
  Wi-Fi often blocks speaker discovery.

## Use

| Where | Do | Result |
| --- | --- | --- |
| Menu bar track | click | Play / pause |
| Menu bar item | scroll | Volume |
| Speaker icon | click | Record |
| Menu bar item | right-click or ⌥-click | Speakers, hotkeys, Open at login, Quit |
| Record | hover | Volume slider, controls, track, speaker, source |
| Record | hold Hyper | Hotkeys in the corners |
| Record | Esc or click outside | Close |

### Hotkeys

All hotkeys use Hyper (⌃⌥⇧⌘), so they don't clash with window managers that
use ⌃⌥. Raycast can map Caps Lock to Hyper (Settings > Advanced > Hyper Key).

| Hotkey | Does |
| --- | --- |
| Hyper P | Play / pause |
| Hyper ↑ ↓ | Volume up / down |
| Hyper ← → | Previous / next |
| Hyper M | Mute |
| Hyper S | Next speaker |
| Hyper W | Show the record |

### Groups

Playback goes to the group's main speaker. Changing the volume of a main
speaker moves its followers by the same amount, so the group keeps its balance.

## Build from source

Needs Xcode (Swift 5.10 or later).

```bash
./build.sh            # builds build/WiiMBar.app (universal, ad-hoc signed)
open build/WiiMBar.app
```

## How it works

WiiMBar uses the speakers' local HTTPS API and finds them with Bonjour
(`_linkplay._tcp`). The speaker client is a Swift port of `internal/wiim` from
[wiim-tui-controller](https://github.com/skrulling/wiim-tui-controller), a
terminal controller for WiiM speakers. Grouping commands aren't in WiiM's
official documentation; see that project for details.

## Licence

MIT. Not affiliated with WiiM or Linkplay.
