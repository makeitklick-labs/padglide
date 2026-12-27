<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/logo-dark.svg">
    <img src="docs/assets/readme/logo.svg" width="120" alt="Padglide logo: the outline of a hand with a raised finger and an arc beside it">
  </picture>
</p>

<h1 align="center">Padglide</h1>

<p align="center">
  Hold a key. Slide on the edge of your trackpad.<br>
  Volume, brightness, tabs and 41 more actions on the four edges. The middle stays a trackpad.
</p>

<p align="center">
  <a href="#how-it-works">How it works</a> ·
  <a href="#everything-you-can-put-on-an-edge">Actions</a> ·
  <a href="#install">Install</a> ·
  <a href="#permissions">Permissions</a> ·
  <a href="#private-by-default">Privacy</a> ·
  <a href="#build-it-yourself">Build</a>
</p>

<p align="center">
  <a href="#what-you-need"><img src="https://img.shields.io/badge/macOS-26%2B-black" alt="macOS 26 and newer"></a>
  <a href="#install"><img src="https://img.shields.io/badge/version-0.1.1%20%C2%B7%20build%20from%20source-4c8dff" alt="Version 0.1.1, build from source"></a>
  <a href="#what-you-need"><img src="https://img.shields.io/badge/interface-English%20%C2%B7%20Deutsch-475569" alt="Interface in English and German"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="License MIT"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/hero-dark.svg">
    <img src="docs/assets/readme/hero.svg" width="820" alt="A held Command key, a finger sliding up the right edge of a trackpad, and a volume bar that follows. Then the left edge changes the brightness and a tap at the top plays and pauses.">
  </picture>
</p>

Padglide is a menu bar app for macOS. While you hold ⌘, ⌥, ⌃ or ⇧, the edges of the trackpad become sliders and buttons: slide up the right edge and the volume follows, tap the top and the music pauses. Let go of the key and the trackpad is a trackpad again. Which action sits where is up to you, for every combination of the four keys.

## How it works

- **A key arms it.** Nothing happens without a held modifier key. With the first setup that key is ⌘.
- **The edges are fields.** Each edge is a strip, 18% of the trackpad deep unless you change it, split into the fields you put there. The middle stays free for the pointer.
- **Slide or tap.** A slider follows one finger along the edge and holds the pointer still meanwhile. A key fires when you tap its field.
- **Corners go both ways.** A corner belongs to the top or bottom edge. Tap there and the key fires. Slide along the side instead, and a slider on the side edge beside it moves.

Ordinary use stays ordinary. A second finger ends a gesture, so scrolling with two fingers works while ⌘ is held. A click stays a click, ⌘-click included. Pressing another key, as in ⌘C, switches the edges off until you let go of all modifier keys. A finger that was already resting when you pressed the key can slide but never taps.

## Set it up from the menu bar

Click the symbol in the menu bar and you see your trackpad. The fields fill their edges. Point at an end of an edge and the fields there move together to let a "+" in. Click it and pick an action, and the new field lands at that end. Drag fields to reorder them or to move them to another edge.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/panel-gestures-dark.png">
    <img src="docs/assets/readme/panel-gestures.png" width="380" alt="The popover with the first setup: three music keys on top, brightness on the left edge, volume on the right">
  </picture>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/panel-actions-dark.png">
    <img src="docs/assets/readme/panel-actions.png" width="380" alt="The list of actions for the top edge, with a search field and the sliders first">
  </picture>
</p>

- **A layer per key combination.** ⌘ can do one thing and ⌥ another. All 15 combinations of ⌘ ⌥ ⌃ ⇧ can have their own layer.
- **Up to 16 fields per layer.** Six each on top and bottom, two on each side.
- **Per field:** sensitivity from a quarter to four times, and the direction reversed if you like.

What you set once is in the settings window, behind the gear in the popover or ⌘, while it is open:

- **Edge width** from 10% to 30% of the trackpad.
- **Export and import** your layers as a file, for a second Mac or a backup.
- **Start at login**, if you want it.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/settings-dark.png">
    <img src="docs/assets/readme/settings.png" width="620" alt="The settings window with the parts General, Layout, Permissions, Touch Inspector and About">
  </picture>
</p>

## Everything you can put on an edge

### Sliders

Slide along the edge. The first five move without steps, the others go step by step.

- **Volume**, **Brightness** and **Keyboard Brightness.**
- **Scroll.** Scrolls whatever is under the pointer, up and down or sideways depending on the edge.
- **Position in the Track.** Moves through the current track in Music or Spotify.
- **Zoom.** In and out, as ⌘+ and ⌘− do.
- **Switch Apps**, **Switch Tabs** and **Switch Desktops.**
- **Undo & Redo.** Back in one direction, forward in the other.
- **Two Actions of Your Own.** Any two of the keys below, one per direction.

### Keys

Tap the field.

- **Music and sound.** Play/Pause, Next Track, Previous Track, Mute.
- **Screen.** Display Sleep, Lock Screen, Screenshots.
- **Your Mac.** Mission Control, App Windows, Show Desktop, Spotlight.
- **Editing.** Copy, Paste, Cut, Undo, Redo, Select All.
- **Tabs and windows.** New Tab, Close Tab, Next Tab, Back, Forward, Reload, Minimize, Full Screen, Switch to the Last App.
- **Open something.** An app, a file, a folder or a link.
- **Everything else.** Any keyboard shortcut, text to type, or a shortcut from the Shortcuts app.

Shortcuts are looked up in your keyboard layout, so Undo is ⌘Z on a German keyboard too. Where an action cannot work, such as a monitor without a volume control, the on-screen display says why instead of doing nothing.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/panel-field-dark.png">
    <img src="docs/assets/readme/panel-field.png" width="380" alt="A layer with fields on all four edges and the settings of the volume field: sensitivity and reverse direction">
  </picture>
</p>

## You see and feel what happens

A small bar below the menu bar at the top right, where macOS shows volume and brightness, gives the level while you slide or the name of the key you tapped. The trackpad ticks once per tap, once per step of a stepped slider, and once when a stepless slider reaches its end. Both can be switched off.

While the popover is open and you hold the keys of the layer it shows, the picture follows your fingers: a dot for each one, a frame around the field you slide on, and the level in the middle.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/panel-live-dark.png">
    <img src="docs/assets/readme/panel-live.png" width="380" alt="The popover while ⌘ is held and a finger slides on the volume field: a dot on the field and 71 % in the middle">
  </picture>
</p>

## Touch inspector

A window that shows what the trackpad reports: every finger, the field under it, the held keys and what the recognition makes of it. It can record a session to a file, which helps when a gesture does not behave as expected.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/touch-inspector-dark.png">
    <img src="docs/assets/readme/touch-inspector.png" width="380" alt="The touch inspector with two fingers on the trackpad, one of them sliding on the volume field">
  </picture>
</p>

## Install

There is no download yet. Padglide is at version 0.1.1 and you [build it yourself](#build-it-yourself).

The first start opens a welcome window with three steps: what the app does, the permission it needs, and one try on a picture of your trackpad. "Show Welcome…" in the popover's "…" menu brings it back.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/readme/welcome-dark.png">
    <img src="docs/assets/readme/welcome.png" width="460" alt="The third step of the welcome window: a picture of the trackpad that follows the fingers">
  </picture>
</p>

So far it has been used by hand on one MacBook with macOS 27 and its built-in trackpad: volume, brightness and the music keys. Everything else is covered by 460 automated tests but not by fingers. [docs/manual-test.md](docs/manual-test.md) (German) lists what is still to be checked. Not tried on real hardware: macOS 26, and external trackpads such as the Magic Trackpad. The interface of 25 December 2026 has been looked at on that MacBook (the popover, the welcome window and the settings), but its checklist has not been worked through.

## Permissions

**Accessibility.** Padglide needs it to notice held modifier keys, key presses and the mouse button, to hold the pointer during a gesture, and to post key presses, scrolling and text. Without it the app only reads the touches on the trackpad, and no gesture does anything.

**Automation (Music, Spotify).** Asked for only if you use "Position in the Track", the first time you slide on it while one of the two players is running.

## Private by default

Padglide sends nothing over the network. It has no account, no analytics and no update check.

It keeps its files in `~/Library/Application Support/Padglide/`:

- `config.json`: your layers, fields and settings, including what you entered for actions, such as links, paths and text to type. A file that cannot be read is renamed to `config.corrupt-<time>.json`. If only parts of a file cannot be used, it is copied to such a name before the app writes it without them.
- `Recordings/`: only if you record in the touch inspector. A recording holds the shape of the trackpad, the positions of the fingers with their times, the held modifier keys, the state of the mouse button and the bare fact that a key was pressed while a modifier key was held. It holds no key codes and no characters.

"Import" takes the layers and the edge width from an exported file. Whether the app is on, the on-screen display and the haptics stay as they are. A file without a usable layer is refused.

## What you need

- macOS 26 or newer
- A Mac with a trackpad

The interface is in English and German.

## Build it yourself

You need Xcode 26 or newer and, to regenerate the project, [XcodeGen](https://github.com/yonaskolb/XcodeGen). The generated `Padglide.xcodeproj` is checked in; run `xcodegen generate` after changing `project.yml` or adding or removing files under `App/`.

```sh
xcodegen generate
xcodebuild -project Padglide.xcodeproj -scheme Padglide -configuration Debug -derivedDataPath .build/xcode build
```

The app ends up in `.build/xcode/Build/Products/Debug/Padglide.app`.

To sign with your own identity, create `Local.xcconfig` in the repository root. It is not checked in.

```
DEVELOPMENT_TEAM = <your team ID>
CODE_SIGN_IDENTITY = Apple Development
```

Without that file the build still succeeds, but the app is signed ad hoc and Xcode leaves the hardened runtime off. macOS then does not recognise a rebuilt app as the same one, so the Accessibility permission has to be granted again after a rebuild.

### Test

```sh
swift test --package-path Packages/PadglideKit
```

Some tests work against the real system and are skipped unless you ask for them:

```sh
PADGLIDE_SYSTEM_TESTS=1 swift test --package-path Packages/PadglideKit
```

They change the volume, the display brightness and the keyboard backlight for a moment and then set the old values again. They also post artificial key presses (⌃F18, once with ⌘ held), create event taps, start the trackpads and open their haptic actuator. The process that runs them (your terminal, say) needs the Accessibility permission.

### Command line

The binary inside the app bundle takes two arguments for checks without clicking:

```sh
APP=.build/xcode/Build/Products/Debug/Padglide.app/Contents/MacOS/Padglide
$APP --print-status              # one line: accessibility=… layers=… fields=… touch=…
$APP --render-previews /tmp/padglide-previews  # PNG pictures of the views, light and dark
```

Both exit when done. `accessibility` is the permission of the process as it was started, which from a terminal is the terminal's. The screenshots in this README come from `--render-previews` and `docs/assets/readme/make-screenshots.py`, the logo and the animation from `docs/assets/readme/make-pictures.py`. The pictures cannot show the glass of the popover, the sidebar and the on-screen display, and switches are grey in them where they are coloured in the running app. The environment variable `PADGLIDE_SUPPORT_DIR` names another folder for the app's files, so that a check does not touch your own configuration.

### Structure

- `Packages/PadglideKit/Sources/PadglideCore`: models, configuration and gesture recognition, without access to the system.
- `Packages/PadglideKit/Sources/PadglideInput`: finger data, modifier keys, event suppression, haptics and the permission.
- `Packages/PadglideKit/Sources/PadglideActions`: runs the actions; the system sits behind protocols.
- `Packages/PadglideKit/Sources/CMultitouch`: C declarations for `MultitouchSupport`.
- `App/`: the menu bar app itself (symbol, popover, settings window, welcome window, on-screen display, touch inspector, icon, strings).

## Private interfaces

Padglide uses parts of macOS that Apple does not document. Any macOS update can break them, and this is why there is no route to the Mac App Store.

- `MultitouchSupport.framework`: finger positions (`MTDeviceCreateList`, `MTDeviceStart` and related functions) and haptics (`MTActuator…`).
- `DisplayServices.framework`: `DisplayServicesGetBrightness` and `DisplayServicesSetBrightness`.
- `CoreBrightness.framework`: `KeyboardBrightnessClient`, for the keyboard backlight.
- `CoreDockSendNotification`: App Windows and Show Desktop.

It also relies on things that are not part of a documented API: the notifications `com.apple.screenIsLocked` and `com.apple.screenIsUnlocked`, the preferences domain `com.apple.symbolichotkeys` for your system shortcuts, and the event type numbers of trackpad gestures.

## Documentation

- [Design](docs/specs/2026-12-24-padglide-design.md), what the app does and why (German)
- [Checklist for testing by hand](docs/manual-test.md), everything that needs fingers, eyes or a real keyboard (German)
- [Measurements](docs/spikes.md), what was measured on a real Mac before and while building (German)
- [Building the download](docs/release.md), what `scripts/release.sh` does and what it needs from Apple (German)
- [Contributing](CONTRIBUTING.md), how to report a problem and what a pull request needs
- [Security](SECURITY.md), how to report a vulnerability in private

## License

[MIT](LICENSE)
