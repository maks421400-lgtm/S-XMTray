# S-XMTray for Apple Silicon

Requires macOS 13 or later and Sony WF-1000XM5 paired in Bluetooth settings.
This is a local, ad hoc signed build. It has no Developer ID signature or Apple notarization.

Run `bash macos/build.sh` from the repository root with Apple's Command Line Tools installed.
The script runs the shared protocol and feature tests, builds an arm64 app in
`build/mac/S-XMTray.app`, verifies its signature and creates a ZIP plus SHA-256 in `out/`.
Copy the app to Applications and allow Bluetooth access at first launch.
The app lives in the menu bar and has no Dock icon.

- Click the headphones to view battery readings and change noise control. A dash means no reading. Case charge is the last value reported.
- Right-click for Settings. Select and apply a Custom preset before editing the six EQ values. Closing the panel discards unapplied changes.
- Record a shortcut with Command, Option or Control, then enable hotkeys. Escape cancels recording. Hotkeys and login launch are off by default.
- In Diagnostics, check the firmware and connection status. If necessary, close Sound Connect on your phone and reconnect. Automatic retries run every 15 seconds.

## Русский

Для Mac с процессором Apple и macOS 13 или новее. Подключите WF-1000XM5 в настройках Bluetooth.
Для сборки установите Command Line Tools и выполните `bash macos/build.sh` из корня проекта.
Перенесите `build/mac/S-XMTray.app` в «Программы» и разрешите доступ к Bluetooth.
У локальной сборки нет подписи Developer ID и нотариального заверения Apple.

Нажмите на наушники в строке меню для выбора режима. Правый клик открывает настройки.
Прочерк означает отсутствие данных, заряд кейса берётся из последнего сообщения наушников.
Для ручной настройки эквалайзера сначала выберите и примените пресет Custom.
Для горячих клавиш запишите сочетание с ⌘, ⌥ или ⌃ и включите общий переключатель.
При проблемах проверьте раздел «Диагностика» и доступ к Bluetooth в настройках macOS.
