<p align="center">
  <img src="Resources/Brand/AppIcon-Default.png" width="120" alt="Dragenstrung app icon: a black eye on a white tile">
</p>

<h1 align="center">Dragenstrung</h1>

<p align="center">
  A dragon in the MacBook notch: your music, your notifications and a few tools, one hover away.
</p>

<p align="center">
  <img src="docs/screenshots/now.png" width="560" alt="The open notch with the music player, a visualizer and a row of buttons below it">
</p>

Dragenstrung is a personal fork of [Vorssaint](https://github.com/vorssaint/vorssaint-utils), a free macOS utility app. It keeps the parts I use, drops 45 tools I don't, and gives the notch a new design. It is not an official Vorssaint build and is not endorsed by its author.

The songs, people and messages in these screenshots are made up.

## What it does

### Music in the notch

While something plays, the closed notch shows the cover and a small visualizer. The accent colour follows the album art.

<img src="docs/screenshots/closed.png" width="560" alt="The closed notch with an album cover on the left and visualizer bars on the right">

Hover over it for a quick player.

<img src="docs/screenshots/peek.png" width="560" alt="The hover player with cover, title, playback buttons and a progress line">

Click to open the full view, shown at the top of this page.

### Song pill

When a new song starts, a small pill slides out from behind the notch for four seconds. It can also show synced lyrics line by line; that is off by default and has a switch in the menu.

<img src="docs/screenshots/song.png" width="560" alt="A pill below the notch showing a new song and its artist">

### Notification pill

Notifications drop out of the notch instead of the corner of the screen. The pill is plain black with large text, stays for five seconds, and waits while the pointer is on it. Click it to open the app.

<img src="docs/screenshots/pill.png" width="560" alt="A notification pill with the sender, the app name and one line of the message">

Rest the pointer on a longer message and the pill opens into a card with up to five lines of it.

<img src="docs/screenshots/card.png" width="560" alt="The same notification opened into a card with the whole message">

Everything that arrived since you unlocked the Mac is kept in a list in the notch.

<img src="docs/screenshots/list.png" width="560" alt="The notifications list in the open notch, with two messages as cards">

### Quick buttons

The row below the open notch has all sections, timer, music, volume, microphone mute, notifications, pin and settings.

### Menu

The eye in the menu bar opens a short menu.

<img src="docs/screenshots/menu.png" width="560" alt="The Dragenstrung menu with keep awake, mute microphone, lyrics pill, clipboard and screenshot">

### Other tools it keeps

| Area | Tools |
|---|---|
| Windows | Window tiling, quit apps when their last window closes |
| Mouse | Smooth scrolling |
| Clipboard and files | Clipboard history, link cleaner, disk image installer |
| Sound | Volume per app, microphone mute |
| Energy | Keep awake |
| Monitor | CPU, GPU, memory, network, disk and power |
| Other | Screenshots, camera preview, cleaner, cleaning mode, app update checks |

## Install

You need a Mac with Apple Silicon, macOS 14 or newer, and the Xcode Command Line Tools (`xcode-select --install`). A MacBook with a notch is what it is designed for.

There is no download yet, so you build it yourself:

```sh
git clone https://github.com/Harpu-H/dragenstrung.git
cd dragenstrung
./Tools/setup-signing.sh   # once: a local signing identity
./build.sh
open build/stage/Dragenstrung.app
```

The signing step matters. Without it, macOS forgets the permissions you granted each time you rebuild.

`setup-signing.sh` makes a self-signed identity in its own keychain, and that keychain's password is written in the script. Another program on your Mac could use it to sign itself as this app. If that worries you, sign with your own Apple Development certificate instead.

## Permissions

Each one is optional, and only the feature that needs it stops working without it.

| Permission | Used for |
|---|---|
| Accessibility | Reading notifications and hiding the native banner, window tiling, smooth scrolling |
| Screen Recording | Screenshots |
| Audio capture | Making the visualizer follow the real sound |
| Calendar | Events in the notch |

The [permissions guide](docs/PERMISSIONS.md) from Vorssaint has the details.

## Privacy

- There is no account, analytics or tracking.
- Notifications are read on this Mac, kept in memory only, and cleared when the screen locks.
- Both pills stay out of screen recordings unless you choose to show the notch in them.
- With lyrics on, the song's details are sent to an online lyrics service to find them.
- Nothing goes to Vorssaint's servers. Screenshot links and the feedback form are removed; the feedback button opens this repo's [issues](https://github.com/Harpu-H/dragenstrung/issues) in your browser. The AI Agents tool, if you turn it on, downloads its price list from Vorssaint's GitHub page.

## How it is built

It is a native Swift app, using SwiftUI inside AppKit panels, with no Xcode project. `build.sh` compiles, bundles and signs it. Files that belong to this fork start with `Dragon`:

| File | What it holds |
|---|---|
| `Services/Notch/DragonNotificationPill.swift` | When the notification pill shows, waits, opens and leaves |
| `UI/Notch/DragonNotificationPillView.swift` | How the pill and card look, and the motion both pills share |
| `Services/Notch/DragonFloatingLyrics.swift` | The song pill and lyrics |
| `UI/Notch/DragonNowView.swift` | The player and visualizer view |
| `UI/Notch/DragonMusicPeek.swift` | The hover player |
| `UI/Notch/DragonQuickPill.swift` | The buttons below the notch |
| `UI/Notch/DragonAccents.swift`, `DragonTones.swift` | Scales, ember and album colours |
| `UI/MenuPanel/DragonMenuView.swift` | The menu |

These paths are under `Sources/Vorssaint`. The dropped tools are still in the source, which makes merging changes from Vorssaint easier, but they can't be turned on. The list is `trimmedInDragenstrung` in `Core/FeatureCatalog.swift`.

Run the tests with:

```sh
./build.sh --test
```

If unrelated tests fail after a big change, remove `build/objects/tests` and run them again.

## Credits and license

Almost everything under the hood is the work of [Vorssaint](https://github.com/vorssaint/vorssaint-utils) and its contributors. If you want the full set of tools, a signed download and regular updates, use the original. You can also [support its author](https://buymeacoffee.com/vorssaint).

Dragenstrung is free software under the [GPL 3.0 or later](LICENSE), like the original. Copyright 2026 Vorssaint, and 2026 Harpu-H for the changes. The Vorssaint name and logo are [not covered by that license](TRADEMARKS.md) and are not used for this app. The remaining guides in `docs/`, plus the contributing, support and security files, come from Vorssaint and describe the original app.
