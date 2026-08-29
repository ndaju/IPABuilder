# IPABuilder

A small macOS app (SwiftUI) that automates building **unsigned** iOS `.ipa`
files from an Xcode project. Fill in your scheme and project folder, click
**Build & Create IPA**, and it packages the built `.app` into an `.ipa` on your
Desktop (or any folder you choose).

## Features

- Modern SwiftUI window with Scheme, Project Folder, and Output Folder fields.
- **Browse** button (`NSOpenPanel`) and **drag-and-drop** a project folder onto the window.
- **Recent projects** menu and a **build history** sidebar.
- **Menu-bar** quick build ("Build Last Project").
- **Output folder picker** — choose where the `.ipa` lands.
- **Local notifications** when the build succeeds or fails.
- **No administrator password required** — see [How it works](#how-it-works).
- First-launch onboarding + an always-visible "How to use" help panel.

## Requirements

- macOS 14.0 or later
- Xcode installed at `/Applications/Xcode.app` (or selected via `xcode-select`)

## Build & run

Open `IPABuilder.xcodeproj` in Xcode and press **⌘R**, or from the terminal:

```bash
xcodebuild -project IPABuilder.xcodeproj -scheme IPABuilder \
  -configuration Debug -destination 'platform=macOS' build
```

The built app appears in `~/Library/Developer/Xcode/DerivedData/IPABuilder-*/Build/Products/Debug/IPABuilder.app`.

> The app is ad-hoc signed for local use. On first launch macOS may show a
> Gatekeeper warning — right-click the app and choose **Open** to run it.

## Usage

1. Enter your **Project Scheme Name** (e.g. `MyApp`).
2. Choose the **Project Folder** (Browse, Recent menu, or drop a folder on the window).
3. Pick an **Output Folder** for the `.ipa` (defaults to Desktop).
4. Click **Build & Create IPA** (⌘B). The build runs automatically — no password prompt.

## How it works

The build runs as your normal user (no `sudo`, no `osascript` admin privileges),
so macOS never asks for a password. The only step that traditionally needs root
is selecting the Xcode toolchain; instead of `sudo xcode-select -s …`, the app
sets the `DEVELOPER_DIR` environment variable (from `xcode-select -p`) before
running `xcodebuild`. The sequence is:

```sh
export DEVELOPER_DIR="$(xcode-select -p)"
xcodebuild -scheme <SCHEME> -configuration Debug -sdk iphoneos CODE_SIGNING_ALLOWED=NO
# copy <SCHEME>.app from ~/Library/Developer/Xcode/DerivedData into Payload/
# zip -r <SCHEME>.ipa Payload
# rm -rf Payload
```

## Project structure

```
IPABuilder/
├── IPABuilder.xcodeproj
└── IPABuilder/
    ├── IPABuilderApp.swift     # App entry + status-bar delegate
    ├── AppDelegate.swift       # Menu-bar item + notification auth
    ├── BuildViewModel.swift    # State, settings, history, recent projects
    ├── BuildRunner.swift       # Build automation (Process / shell)
    ├── ContentView.swift       # UI: form, history sidebar, help
    ├── Notifications.swift     # UNUserNotificationCenter helpers
    └── Assets.xcassets         # App icon (AppIcon.appiconset)
```

## License

[MIT](LICENSE)
