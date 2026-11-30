# WiiMBar

A minimal macOS menu bar controller for WiiM speakers. The menu bar item is the
controller; the album art is the only window.

- **Menu bar:** shows what's playing, with the volume in the speaker icon.
  Click the track to play or pause. Scroll on it to change the volume.
- **Album art:** click the speaker icon. Hover the art for a volume slider,
  the controls, the track, the speaker and a link to the source (Spotify, TIDAL).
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
| Speaker icon | click | Album art |
| Menu bar item | right-click or ⌥-click | Speakers, hotkeys, Open at login, Quit |
| Album art | hover | Volume slider, controls, track, speaker, source |
| Album art | Esc or click outside | Close |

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
| Hyper W | Show album art |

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
