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

1. Download `WiiMBar.zip` from [Releases](../../releases/latest) and unzip it.
2. Move `WiiMBar.app` to Applications.
3. The first time, right-click it and choose **Open**. The app isn't notarised,
   so macOS asks once. If there's no Open button, go to System Settings >
   Privacy & Security and click **Open Anyway**.
4. Allow **Local Network** when macOS asks. WiiMBar needs it to find the speakers.

Needs macOS 14 or later. Your Mac must be on the same network as the speakers.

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
