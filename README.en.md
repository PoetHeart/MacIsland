<p align="center"><a href="README.md">简体中文</a> · <strong>English</strong></p>

<h1 align="center"><img src="docs/assets/macisland-header.svg" width="100%" alt="MacIsland illustrated with the top toolbar and a window arranged on the left."></h1>

<p align="center">Drag a window to the top of your display to arrange it. Check battery, Wi-Fi, and volume from one menu bar icon.</p>

<p align="center">
  <strong><a href="https://github.com/PoetHeart/MacIsland/releases/latest"><img src="docs/assets/macisland-icon.png" width="32" height="32" align="center" alt=""> Download for Mac</a></strong>
  &nbsp; · &nbsp; <a href="https://github.com/PoetHeart/MacIsland/releases">Release notes</a>
  &nbsp; · &nbsp; <a href="https://github.com/PoetHeart/MacIsland/issues">Report an issue</a>
</p>

## Arrange windows at the top of your display

Move the pointer to the notch or the top center of any display to reveal the toolbar. When idle, the island is transparent and clicks pass through. External displays without a notch work too.

| Gesture | Result |
| --- | --- |
| Drag a window by its title bar to the top edge | Drop it on **Left Half**, **Center**, or **Right Half**. A translucent preview shows where it will land. Move away or press `Esc` to cancel. |
| Hover, then click a layout | Move the focused window left, center, or right, or fill the screen. Focus stays with the current app. |
| Click the same layout again | Restore the same window to its previous position and size. Moving or resizing it manually sets a new restore point. |

Centered windows use **60%** of the available width and height by default, adjustable from **30% to 100%**. On a multi-display setup, MacIsland prefers a notched display. You can also select a specific monitor.

## Check status and manage connections

The icon adapts to light and dark menu bars. The **outer arc** shows battery level, with a bolt for charging and a plug for external power. The **Wi-Fi symbol** shows connection and signal strength, with a slash when Wi-Fi is off. The **dots below** show output volume, with a cross when muted. The design draws on [Status Trio](https://github.com/lingyired/status-trio) and iPhone Duo.

- **Left-click for connections.** Read battery, Wi-Fi, and volume status, toggle Wi-Fi, or connect and disconnect paired Bluetooth devices. Disconnecting a mouse or keyboard requires confirmation. Choose networks and enter passwords in System Settings.
- **Right-click for the app menu.** Show or hide the island, open window control permissions, or quit. Settings include language, hover delay, launch at login, and reduced motion.

## Install

1. Download the universal DMG from the [latest release](https://github.com/PoetHeart/MacIsland/releases/latest).
2. Open the DMG and drag **MacIsland.app** into **Applications**, then launch it from there.
3. To upgrade, quit the running copy from the menu bar first, then replace it in Applications.

Requires **macOS 14.0 or later** (Universal binary for Apple Silicon and Intel; runtime testing has mainly been done on Apple Silicon, with Intel compile-tested only).

> [!NOTE]
> Releases are currently ad-hoc signed without an Apple Developer ID or notarization, so macOS may warn or block the downloaded app on first launch. You can build directly from source with Xcode if you prefer; SHA-256 checksums are included on the release page.

## Permissions & Limitations

- **Hovering and basic status:** no extra permissions required.
- **Window management:** requires **Accessibility** permission (right-click the menu bar icon → **Window Control Permission…**), and does not need Screen Recording. Apps with non-standard custom title bars, strict minimum window sizes, or windows inside a native full-screen Space may ignore resizing.
- **Wi-Fi & Bluetooth:** everything is read locally using public APIs — no audio capture, and no Wi-Fi passwords are ever read or stored. Location permission is only requested if you opt in to displaying the current Wi-Fi name. Bluetooth controls cover compatible paired devices exposed by public APIs (not every BLE peripheral), and connecting headphones won't necessarily switch your active audio output automatically.

## Building from Source

MacIsland uses Swift, SwiftUI, and AppKit with public Apple APIs and no third-party dependencies.

Open `MacIsland.xcodeproj` in a version of Xcode with Icon Composer support (tested with Xcode 27.3) to build and run, or use the included scripts from the terminal:

- `./Tests/run-checks.sh` — run the built-in regression checks
- `./scripts/release-dmg.sh` — build the universal `.app`, DMG, and SHA-256 checksum

Architecture notes and test details are in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) (in Chinese).
