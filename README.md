# GlassNotch

A minimal, clean, native macOS **Liquid Glass** notch utility built with **Swift 6, SwiftUI, AppKit, and EventKit** — turning your MacBook notch into a compact interactive hub for **Now Playing media**, **Calendar**, and a persistent **File Box**.

---

## Features

- **Now Playing (iPhone-style controls & seek bar)**
  - Supports **Apple Music**, **Spotify**, **Apple TV**, and **YouTube / YouTube Music** tabs in **Safari**, **Brave**, and **Chrome**.
  - Live interactive timeline scrubber with elapsed / `-remaining` timestamps, **Previous / Play-Pause / Next** controls, artwork thumbnail (16:9 for YouTube, 1:1 for music), ambient blurred color bloom, and animated audio equalizer.
  - Uses official macOS Automation/AppleScript and `DistributedNotificationCenter` APIs (no private `MediaRemote` workarounds).
- **Calendar**
  - Mini month grid with event dots, `Today` quick-jump, and selected day's upcoming events via native `EventKit`.
  - One-click **Join** buttons automatically detected for **Zoom**, **Google Meet**, **Microsoft Teams**, and **Webex** links.
- **File Box (Drop Shelf)**
  - Drag any file or folder onto the **closed** notch to open straight into the File Box.
  - Stores lightweight file bookmarks (no duplication), persists across restarts, and supports **AirDrop**, **Copy**, **Quick Look** (`Space`), **multi-select**, **multi-file drag-out** to Finder or any app, and **Prune** (removes missing file references when any item becomes unavailable).
- **Native macOS Polish**
  - Seamless obsidian closed notch with live indicators (artwork badge + equalizer, upcoming event dot, or file count badge).
  - Smooth spring bounce animation when opening and closing out of the hardware notch, with configurable **hover open and close delays** in **Settings** (when expand-on-hover is enabled).
  - Dynamic panel resizing — when closed, the window shrinks strictly to the notch strip so **zero area below the menu bar is blocked**.
  - Automatic floating pill fallback on external or non-notch displays.
  - Optional **Launch at Login** (`SMAppService`) and minimal menu bar icon for **Settings...**, **Pin Notch Open**, and **Quit**.

---

## Requirements

- **macOS 26 (Tahoe) or later** *(built & tested on macOS 27.2)*
- **Apple Silicon** Mac (MacBook with notch recommended; external/non-notch displays supported via pill fallback)
- Building from source requires **Swift 6.2+** (Command Line Tools or Xcode — full `Xcode.app` is **not** required)

---

## Install

### Option 1: Install from `.dmg` (Recommended for users)

1. Download the latest `GlassNotch-<version>.dmg` from the **Releases** page.
2. Open the `.dmg` and drag **GlassNotch.app** into **Applications**.
3. Open **GlassNotch** from **Applications** or Spotlight.

> **First launch note (unsigned / ad-hoc build):**
> If macOS shows *"GlassNotch cannot be opened because the developer cannot be verified"*, either:
> - **Right-click** `GlassNotch.app` → **Open** → **Open**, **or**
> - Run in Terminal:
>   ```bash
>   xattr -cr /Applications/GlassNotch.app
>   open /Applications/GlassNotch.app
>   ```

### Option 2: Build & Install from Source

```bash
git clone https://github.com/<your-username>/glassnotch.git
cd glassnotch

# Build and ad-hoc sign build/GlassNotch.app
./scripts/build-app.sh

# Install to /Applications and launch
rm -rf /Applications/GlassNotch.app
ditto build/GlassNotch.app /Applications/GlassNotch.app
open /Applications/GlassNotch.app
```

### Build a Distributable `.dmg`

```bash
./scripts/build-app.sh
./scripts/make-dmg.sh 1.0.0
```

The compressed installer is created at `build/GlassNotch-1.0.0.dmg` (contains `GlassNotch.app` + an `Applications` shortcut for drag-and-drop install).

---

## First-Run Permissions & Tips

Because GlassNotch uses official macOS APIs, macOS will ask for consent once:

1. **Calendars** — click **Allow** inside the Calendar tab to view events and meeting Join links.
2. **Automation** — approve the prompt per media app/browser you play from (Music, Spotify, Apple TV, Safari, Brave, Chrome). You can toggle individual sources in **Settings**.
3. **YouTube Timeline & Seek Controls in Browsers (optional)**
   - **Safari:** Enable **Safari → Settings → Advanced → Show features for web developers**, then turn on **Develop → Allow JavaScript from Apple Events**.
   - **Brave:** Turn on **View → Developer → Allow JavaScript from Apple Events**.
   - **Chrome:** Turn on **View → Developer → Allow JavaScript from Apple Events**.
   - *Apple Music and Spotify show the live seek timeline automatically without this setting.*

### Launch at Login

Click the **GlassNotch** icon in the top menu bar → toggle **Launch at Login** on.

---

## Uninstall

1. Click the **GlassNotch** menu bar icon → **Quit GlassNotch**.
2. Drag **GlassNotch.app** from **Applications** to the **Trash**.
3. *(Optional)* Remove saved File Box references and settings:
   ```bash
   rm -rf ~/Library/Application\ Support/GlassNotch
   defaults delete com.glassnotch.app
   ```

---

## Running Tests

```bash
swift test
```

Unit tests cover `NotchGeometry`, `YouTubeParser`, `MeetingLinkParser`, and `FileShelfManager` persistence/bookmark deduplication.

---

## Project Structure

```text
├── Package.swift
├── Resources/Info.plist
├── scripts/
│   ├── build-app.sh        # Builds, packages, generates AppIcon.icns, and ad-hoc signs
│   ├── make-dmg.sh         # Creates distributable build/GlassNotch-<version>.dmg
│   └── make-icon.swift     # Procedural icon generator (CGImageDestination -> .icns)
├── Sources/
│   ├── GlassNotch/         # @main SwiftUI MenuBarExtra entry point
│   └── GlassNotchCore/
│       ├── App/            # AppDelegate, NotchViewModel (hover/drag/bounce state)
│       ├── Calendar/       # EventKit manager & Zoom/Meet/Teams/Webex parser
│       ├── Files/          # Bookmark-backed File Shelf & Quick Look coordinator
│       ├── Media/          # Music/Spotify/TV/YouTube AppleScript & media keys
│       ├── Settings/       # UserDefaults settings, SettingsView, SMAppService
│       ├── Views/          # NotchShape, Closed/Expanded views, Media/Calendar/FileBox
│       └── Windowing/      # NotchGeometry, NotchPanel, dynamic-resize WindowController
└── Tests/GlassNotchTests/
```

---

## Contributing

Issues and pull requests are welcome! Before opening a PR, please run `swift test` and `./scripts/build-app.sh`.

---

## License

GlassNotch is released under the [MIT License](LICENSE).
