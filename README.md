# AutoClick

AutoClick is a macOS auto-clicker built with SwiftUI. It rebuilds the archived [inket/Autoclick](https://github.com/inket/Autoclick) with a redesigned interface and 10 themes.

## Features

- Clicks with the **left, middle or right** button, as **single or double** clicks
- **Rate** per second, minute or hour, up to 900 clicks/s, with one-tap presets
- **Start after** a delay, and **stop automatically** after a number of clicks or a duration
- **Only clicks while the mouse is still**, and pauses while you move it
- **Hold fn** to pause instantly. Clicks also pause while the cursor is over the AutoClick window.
- A **global hotkey** to start and stop, which works while other apps are in front
- Live stats: click count, elapsed time and actual clicks per second
- A **Dock icon and menu bar item** that show whether it's idle, waiting, clicking or paused
- **Basic** mode for quick use, and **Advanced** mode, which opens a second column with the timing options

## Themes

| Theme | Look |
|---|---|
| Native | Follows macOS light & dark |
| Midnight | Deep indigo, electric violet |
| Aurora | Northern lights over teal |
| Ember | Warm coals and molten orange |
| Forest | Moss, pine and fresh lime |
| Synthwave | Neon perspective grid |
| Terminal | Green phosphor with scanlines |
| Paper | Ink on warm cream, serif type |
| Sakura | Soft blossom pink |
| Arctic | Crisp, cool and clean |

To switch themes, click the palette button. You can also press ⌘] or ⌘[ to cycle, or use the **Theme** menu or the menu bar item. The theme also restyles the Dock icon.

## Install

1. Download `AutoClick-<version>.dmg` and drag **AutoClick** into **Applications**.
2. The app is signed with a local self-signed certificate and is **not notarized**, so macOS blocks it the first time. Right-click the app and choose **Open**, or run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/AutoClick.app
   ```
3. When prompted, allow AutoClick in **System Settings → Privacy & Security → Accessibility**. macOS needs this permission before an app can post mouse clicks.

The app requires macOS 14 or later.

## Build from source

You need only the Xcode Command Line Tools; the full Xcode app isn't required.

```bash
./scripts/setup-signing.sh   # once: creates a local code-signing certificate
./scripts/build-app.sh       # → build/AutoClick.app
./scripts/make-dmg.sh        # → build/AutoClick-<version>.dmg
```

`setup-signing.sh` gives every build the same signature. Without it, macOS treats each rebuild as a new app and you have to grant Accessibility again.

## Credits & license

Based on [Autoclick](https://github.com/inket/Autoclick) by inket. Licensed under the [GPL-2.0](LICENSE), like the original.
