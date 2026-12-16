# S-XMTray

Control **Sony WF-1000XM5** earbuds from the Windows system tray or the Mac menu bar. Click the headphones to switch between noise cancelling, ambient sound and off. Right-click for settings.

[Русский](README.ru.md) · [All releases](https://github.com/maks421400-lgtm/S-XMTray/releases)

| Windows 10/11 · x64 | macOS 13+ · Apple Silicon |
| :---: | :---: |
| [**Download Windows 0.5.3**](https://github.com/maks421400-lgtm/S-XMTray/releases/download/v0.5.3/S-XMTray-v0.5.3-windows-x64.zip) | [**Download Mac 0.6.0**](https://github.com/maks421400-lgtm/S-XMTray/releases/download/v0.6.0/S-XMTray-v0.6.0-macos-arm64.zip) |
| <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/panel-dark-en.png"><img src="docs/images/panel-light-en.png" width="315" alt="Windows tray panel"></picture> | <picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/mac-dark-en.png"><img src="docs/images/mac-light-en.png" width="315" alt="Mac menu bar panel"></picture> |

## Getting started

Connect your WF-1000XM5 in Bluetooth settings, then unzip the download.

- **Windows** — keep the extracted folder in a permanent location and run `S-XMTray.exe`. The app uses Bluetooth Classic (RFCOMM). The executable is unsigned.
- **Mac** — drag `S-XMTray.app` to Applications, open it and allow Bluetooth access. Look for the headphones in the menu bar. The app is ad hoc signed and has no Apple notarization. macOS may block the first launch. [Build from source](macos/README.md).

Only WF-1000XM5 is supported. Both versions were tested with firmware **6.1.0**.

## Controls

- **Battery** — check each earbud and the last reported case charge. A dash means no reading is available.
- **Sound** — toggle Speak-to-Chat and sidetone during calls. Choose an EQ preset and click Apply. To edit the five bands and Clear Bass, apply Custom, Custom 1 or Custom 2 first. Closing the panel discards unapplied changes.
- **Hotkeys** — assign a shortcut per mode and enable the switch. On Windows, use Ctrl or Alt with a key and save. On Mac, use ⌘, ⌥ or ⌃. Changes save automatically on Mac.
- **Preferences** — choose English or Russian, follow the system theme or select light or dark, and optionally start at login.

If controls are unavailable, check the Bluetooth connection and choose **Reconnect**. On Mac, check Privacy & Security → Bluetooth. If needed, close Sound Connect on your phone. The app retries every 15 seconds. Adaptive Sound Control on the phone may override a mode.

[Report an issue](https://github.com/maks421400-lgtm/S-XMTray/issues) with your OS version, firmware and the error shown in Diagnostics.

## Development

[Windows build and diagnostics](docs/DEVELOPMENT.md) · [macOS build](macos/README.md) · [MIT license](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)

Independent project, unaffiliated with Sony. The protocol implementation references [SonyHeadphonesClient](https://github.com/mos9527/SonyHeadphonesClient).
