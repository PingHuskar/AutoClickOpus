# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

AutoClick is a macOS auto-clicker written in SwiftUI. It clones the features of [inket/Autoclick](https://github.com/inket/Autoclick), an Objective-C app that is now archived, and adds a redesigned UI and a theme system. Like the original, it is licensed under GPL-2.0. It must keep the original's behavior:
- left, middle or right button
- a rate per second, minute or hour, capped at 900 clicks/s (`ClickConfig.maxPerSecond`)
- start-after delay, stop-after (a duration or a click count)
- "only click when the mouse is still"
- hold fn to pause
- a global start/stop hotkey
- a Dock icon that animates with the clicker's state

## Build & run

This is a SwiftPM package with no Xcode project. The machine has only the Command Line Tools, not Xcode.

```bash
swift build                      # debug compile check
./scripts/setup-signing.sh       # one-time: create "AutoClick Local Signing" cert in the login keychain
./scripts/build-app.sh           # release build → build/AutoClick.app (renders icon, signs)
CONFIG=debug ./scripts/build-app.sh
UNIVERSAL=1 ./scripts/build-app.sh   # arm64 + x86_64
open build/AutoClick.app
```

Running `swift run` alone gives you no app bundle, so the menu bar extra and the icon don't work properly. Use the bundle instead.

`build-app.sh` produces the app icon by running the binary with `--render-icon <dir>`. `Entry.main` handles that flag before it starts SwiftUI, and `iconutil` then turns the output into an `.icns` file. There is no icon asset in the repo; `IconRenderer` draws the icon in code.

There are no tests or lint configuration yet.

## Toolchain gotcha: no SwiftUI macros

The Command Line Tools SDK does not ship the `SwiftUIMacros` compiler plugin, so `@State`, `@Entry`, `#Preview` and `@Observable` **fail to compile**. Use these instead:
- for view-local state, use `@StateObject` with `ViewFlag` or a small `ObservableObject`. `HotKeyRecorderModel` in `Views/Components.swift` is an example.
- for models, use `ObservableObject` with `@Published`.
- `@Namespace`, `@Environment`, `@Binding`, `@StateObject` and `@ObservedObject` work fine.

The package uses `swift-tools-version:5.10`, so it builds in the Swift 5 language mode on purpose. That avoids strict-concurrency errors, and the code relies on `MainActor.assumeIsolated` in callbacks.

## Architecture

**Wiring.** `AppModel.shared` (in `AutoClickApp.swift`) is the single owner of `ConfigStore`, `ThemeStore`, `PermissionMonitor` and `ClickEngine`. The SwiftUI `App`, the `Commands`, the menu bar extra and `AppDelegate` all reach these objects through `AppModel.shared`. Views get them as `environmentObject`s. `AppDelegate` sets up three things: the Carbon hotkey, the theme's `NSApp.appearance`, and a Combine sink that redraws the Dock icon whenever the phase, theme or animation setting changes.

**Click engine: two layers, two threads.**
- `ClickWorker` runs entirely on a private serial `userInteractive` queue, using `DispatchSourceTimer`s. It has four timers:
  - a click timer that fires at the configured interval
  - a 30 ms "sensor" timer that polls the cursor position and fn state
  - one-shot start-delay and stop-after timers
- The worker shares state with the main thread only through a `Snapshot` and an exclusion rect, both protected by an `NSLock`. It calls `onFinish` on the main queue when it stops.
- `ClickEngine` is `@MainActor`. It polls the snapshot at 15 Hz, computes the published UI values (phase, clicks, elapsed time, a rolling 1-second clicks-per-second rate, ring progress, countdown), and pushes the exclusion rect to the worker. Don't publish from the click loop: it can run at 900 Hz.
- `RunPlan(config:advanced:)` turns the saved config into one run. **The advanced options (delay, auto-stop, stationary) apply only when `advanced == true`**, which matches the original app.

**Pause logic**, in `ClickWorker.pauseReason`, is checked on every tick:
1. fn held: polled through `CGEventSource.flagsState`
2. the mouse moved within the stationary window
3. the cursor is over AutoClick's own key window: an AppKit frame converted to CoreGraphics coordinates with a top-left origin, using the height of the primary screen

Polling avoids global event monitors, so the app needs only Accessibility permission, not Input Monitoring.

**Clicking.** `MouseClicker` posts `CGEvent`s to `.cghidEventTap` at the current cursor location. A double click sends down/up pairs with `mouseEventClickState` set to 1, then 2. `ClickEngine.start()` refuses to start until `AXIsProcessTrusted()` is true.

**Hotkey.** `HotKeyCenter` uses Carbon's `RegisterEventHotKey`, so it needs no permission. Setting `ConfigStore.shortcut` re-registers the hotkey in its `didSet`. The recorder calls `suspend()` and `resume()` around a capture so the old hotkey doesn't fire while you type the new one. A shortcut needs a modifier, unless the key is F1–F20.

**Persistence.** `ConfigStore` saves `ClickConfig` and `Shortcut` to `UserDefaults` as JSON in its `didSet` observers. If decoding fails, it falls back to the defaults. A `shortcutSet` flag tells "the user cleared the shortcut" apart from "first launch", which gets the default ⌥⌘K.

## Theme system

- `Theme` (`Theme/Theme.swift`) is a value type made of color and shape tokens. Its fields are:
  - background gradient, glow, texture
  - `surface`, `elevated`, `stroke`, `control`
  - `text`, `textMuted`
  - `accent`, `accent2`, `onAccent`, `warning`
  - `fontDesign`, `radius`
  - `appearance`
- `Theme.all` is the catalog. Its order is the order used by ⌘[ and ⌘] cycling and by the gallery.
- `ThemeStore` saves the current theme's id and sets `NSApp.appearance`, which also themes popovers and menus. Don't use `.preferredColorScheme`: it doesn't revert reliably to the system setting for the `native` theme.
- Views read the theme with `@Environment(\.theme)`. `ContentView` injects it, and so does each popover or settings root, because popovers don't inherit it from the window.
- Every control in `Views/Components.swift` (`Card`, `Segmented`, `ThemedSwitch`, `NumberStepper`, `Chip`, `HotKeyRecorder`, `ThemedButtonStyle`) is drawn from theme tokens. Native AppKit controls can't take the theme's colors, so new UI should be built from these controls, not stock `Toggle` or `Picker`.
- **To add a theme**, add a `static let` to `Theme` and include it in `Theme.all`. The swatch gallery, the menu-bar picker, the Theme menu and the Dock icon pick it up automatically. Set `appearance` to `.aqua` for light themes: `IconRenderer` and `ThemeSwatch` use that to choose cursor and ink colors.

## UI layout notes

- The main window uses `.hiddenTitleBar` and `.windowResizability(.contentSize)`, and `ContentView` applies `.fixedSize()`. The window therefore resizes itself to fit: Basic mode is a single 384 pt column, and Advanced mode is two columns. `HeaderBar` reserves about 58 pt on the left for the traffic-light buttons.
- `WindowConfigurator` reaches the `NSWindow` underneath. It sets the window to be draggable by its background and stores it in `AppModel.mainWindow` so the window can be reopened from the menu bar or the Dock.
- The app keeps running after its window closes (`applicationShouldTerminateAfterLastWindowClosed` returns `false`), because the menu bar extra can still control clicking.

## Signing & Accessibility permission

macOS ties the Accessibility grant to an app's code signature. Ad-hoc signatures change on every build, so with ad-hoc signing **each rebuild silently loses the grant**: System Settings still shows AutoClick switched on, but that entry belongs to an older build.

`build-app.sh` therefore signs with the self-signed "AutoClick Local Signing" certificate when it exists, and falls back to ad-hoc otherwise. With that certificate, the designated requirement is `identifier "dev.autoclick.AutoClick" and certificate leaf = H"…"`. It stays the same across rebuilds, so the grant persists.
- Check how a build was signed with `codesign -d -r- build/AutoClick.app`.
- If a build was ever signed ad-hoc, or the certificate was recreated, the grant has to be redone once. Remove AutoClick from System Settings → Privacy & Security → Accessibility with the **–** button, then add `build/AutoClick.app` again. Switching it off and on is not enough.

Before rebuilding, quit the running app (`pkill -f AutoClick.app`). If it's still running, `open` may just reactivate the old process.
