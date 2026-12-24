<div align="center">

<img src="docs/banner.png" alt="MacDirStat Banner" width="100%" />

<br/><br/>

![macOS](https://img.shields.io/badge/macOS-14.0%2B-blue?logo=apple)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)
![License](https://img.shields.io/badge/License-MIT-green)
![Price](https://img.shields.io/badge/Price-Free%20Forever-brightgreen)
[![Buy Me a Coffee](https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-Support-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/wianf1racing)

**A free, open-source disk space analyzer & safe cleaner built natively for MacBook (macOS).**

Inspired by [WinDirStat](https://windirstat.net/) / [windirstat/windirstat](https://github.com/windirstat/windirstat) — reimagined with native Swift, SwiftUI & AppKit.  
**100% open source · MIT licensed · Free forever · No ads · No telemetry · No network uploads**

[⬇️ Download Latest Release](https://github.com/aiwian0304-collab/MacDirStat/releases/latest) · [Features](#-features) · [Safety](#-safety-first) · [Build from Source](#-build-from-source) · [☕ Support](#-buy-me-a-coffee)

</div>

> **Platform note**: MacDirStat is a desktop app for **MacBook / Mac computers running macOS** — it is not an iPhone/iOS app. It is built natively for Apple Silicon (M1, M2, M3, M4 and newer, arm64).

---

## Screenshots

### Classic Three-Pane Overview (Dark Mode)
The classic WinDirStat layout: **directory tree grid (top-left) + extension color legend (top-right) + full-width treemap (bottom)**. Every extension gets its own vivid color that matches the treemap blocks 1:1.
![Dark Treemap](docs/screenshots/treemap-dark.png)

### Light Mode
Clean light theme with crisp borders and high-contrast labels.
![Light Treemap](docs/screenshots/treemap-light.png)

### Safe Cleanup Suggestions
One-click overview of caches, logs, Xcode DerivedData, Simulator caches, Trash and iOS backups. Everything is moved to the Trash, never permanently deleted.
![Cleanup](docs/screenshots/cleanup.png)

### Full Disk Access Guide
On the first scan, a step-by-step guide explains how to enable Full Disk Access. If any folders are still unreadable after scanning, a prominent banner appears with a direct button to macOS System Settings and a Rescan action.
![Permission Prompt](docs/screenshots/permission-prompt.png)

---

## ✨ Features

- **Directory Tree Grid** — expand/collapse folders, sort by Name, Size or File Count, read color-coded percentage-of-parent bars, double-click a folder to zoom into it in the treemap.
- **Extension Color Legend** — each top extension has a distinct, high-contrast color matching the treemap 1:1. Click any row to highlight that extension in the treemap (everything else dims); click again to clear.
- **Squarified Treemap** — area = size, color = extension, nested frames = folder hierarchy. Hover for a rich tooltip, click to select with a bold black-and-white outline, double-click to zoom, and navigate with breadcrumbs or the "Back" button.
- **Top 300 Largest Files** — instantly see the biggest space hogs and their share of the scan.
- **File Types Summary** — 12 categories (Video, Audio, Images, Documents, Code, Archives, Disk Images, etc.) plus the top 40 extensions.
- **Duplicate Finder** — groups candidates by size and compares content with **SHA-256** (never deletes same-name files with different content). Keeps the oldest copy in each group by default; move checked copies to the Trash in one click.
- **Safe Cleanup Suggestions** — measures user caches, logs, Xcode DerivedData, Simulator caches, Trash and iOS device backups. Cache-type folders can be emptied to the Trash (the folder itself is kept and recreated automatically).
- **Full Disk Access Guide** — a permission prompt before the first scan plus an unreadable-folders banner after scanning, with direct links to macOS System Settings.
- **Accurate Whole-Disk Stats** — deduplicates APFS firmlink anchors (like `/.nofollow`) and duplicate mount points by inode, so a 512 GB Mac never reports 800 GB.
- **English by default** — the interface starts in English; you can switch to Chinese (Simplified) anytime in Settings (`⌘,`), and your choice is remembered.
- **Extras** — real-time filename search, drag-and-drop a folder onto the window, disk volume capacity bars, Reveal in Finder, native macOS menus and shortcuts.

---

## 🛡️ Safety First

MacDirStat will never harm your Mac:

1. **Strictly read-only scanning** — it only reads file names and sizes. It never modifies, moves, or deletes files during a scan, and it never follows symbolic links.
2. **Trash-only deletion** — there is no "delete permanently" button anywhere. Every deletion asks for confirmation, lists the items and total size, and can be undone from the macOS Trash.
3. **Protected system locations** — `/System`, `/usr`, `/bin`, `/sbin`, `/private`, `/Library`, `/opt`, `/Applications` itself, your home folder itself, `~/Library`, and similar critical paths are hard-blocked from deletion.
4. **Cleanup only touches cache-type folders** — emptying a cache or log folder keeps the folder itself. Trash and iOS backups are analysis-only and have no delete button.
5. **Zero network code** — all analysis runs locally in memory; nothing is ever uploaded.

---

## ⬇️ Download & Install

Download the **`.dmg` installer** from the **[latest Release](https://github.com/aiwian0304-collab/MacDirStat/releases/latest)**:

👉 **[Download MacDirStat-1.1.0-arm64.dmg (1.6 MB)](https://github.com/aiwian0304-collab/MacDirStat/releases/latest/download/MacDirStat-1.1.0-arm64.dmg)**  
Or the smaller [`.zip` (880 KB)](https://github.com/aiwian0304-collab/MacDirStat/releases/latest/download/MacDirStat-macOS-arm64.zip).

1. Double-click the `.dmg` to mount it, then drag `MacDirStat` onto the **Applications** shortcut.
2. **"Apple could not verify MacDirStat" / "Unidentified developer" on first launch?**  
   This is a free community project, so the app is ad-hoc signed locally and **not notarized with a paid Apple Developer certificate** (which costs $99/year). macOS Gatekeeper therefore blocks the first open — this is normal for free open-source macOS apps, not malware. The `.dmg` format does not bypass this; Apple requires notarization to remove it. **One command clears it permanently:**
   ```bash
   xattr -dr com.apple.quarantine /Applications/MacDirStat.app
   ```
   Then reopen the app from Applications. Other options:
   - **Right-click** `MacDirStat.app` → **Open** → **Open** in the dialog.
   - **Build from source** yourself in under a minute — see [Build from Source](#-build-from-source).

---

## 🔐 About Full Disk Access

macOS protects certain folders (other apps' containers, Mail, Messages, etc.). Without permission, MacDirStat skips those folders and shows an unreadable-folders banner — all other folders are still analyzed normally.

For complete results: **System Settings → Privacy & Security → Full Disk Access → enable MacDirStat**, then click **Rescan**. You can jump straight to that settings pane from the in-app permission prompt, the orange banner, or the Settings window.

---

## 🛠️ Build from Source

Requires only the macOS Command Line Tools (run `xcode-select --install` if you don't have them). A full Xcode installation is not required.

```bash
git clone https://github.com/aiwian0304-collab/MacDirStat.git
cd MacDirStat
./build.sh
open MacDirStat.app
```

`build.sh` compiles all Swift sources with `swiftc`, assembles the `.app` bundle, copies the icon and `Info.plist`, and ad-hoc signs it locally.

**Optional command-line arguments:**

```bash
# Scan a folder automatically on launch
./MacDirStat.app/Contents/MacOS/MacDirStat --scan ~/Downloads

# Start in Chinese (zh) or English (en)
./MacDirStat.app/Contents/MacOS/MacDirStat --scan ~ --lang zh
```

---

## 🌐 Language

The app starts in **English** by default. To switch to Chinese (Simplified), open **Settings** (`⌘,`) and pick it in the Language section. Your manual choice is saved for future launches.

---

## ⌨️ Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `⌘,` | Open Settings (language switch) |
| `⌘O` | Choose a folder to scan |
| `⌘R` | Rescan current folder |
| `⌘1` – `⌘5` | Switch views (Treemap / Largest Files / File Types / Duplicates / Cleanup) |
| `⇧⌘F` | Reveal selected item in Finder |
| `⌘⌫` | Move selected item to Trash (with confirmation) |
| `⇧⌘D` | Find duplicate files |
| Double-click treemap / tree row | Zoom into that folder |

---

## 📂 Project Structure

```
├── build.sh                     # One-command build script (swiftc, no Xcode needed)
├── Resources/
│   ├── Info.plist               # App configuration and privacy usage descriptions
│   └── AppIcon.icns             # App icon
├── Sources/
│   ├── MacDirStatApp.swift      # App entry point and menu commands
│   ├── AppModel.swift           # Core state: scan, stats, duplicates, cleanup, Trash safety
│   ├── Scanner.swift            # Read-only recursive scanner (cancellable, inode dedup)
│   ├── TreemapLayout.swift      # Squarified treemap algorithm
│   ├── TreemapView.swift        # High-performance AppKit canvas and interactions
│   ├── ClassicView.swift        # WinDirStat-style three-pane view (tree + legend + treemap)
│   ├── ListViews.swift          # Largest files / File types / Duplicates views
│   ├── CleanupView.swift        # Safe cleanup suggestions view
│   ├── ContentView.swift        # Main window, custom toolbar, status bar, permission UI
│   ├── SettingsView.swift       # Settings window (language, Full Disk Access)
│   ├── L10n.swift               # English / Chinese localization
│   ├── Models.swift             # Data models, color palette, formatting helpers
│   └── SidebarView.swift        # Shared components (volume row, cleanup row)
├── scripts/make_icon.swift      # App icon generator script
└── .github/FUNDING.yml          # Sponsor link (Buy Me a Coffee)
```

---

## ☕ Buy Me a Coffee

MacDirStat is 100% free and open source. If it helped you reclaim disk space, you can support development with a coffee — completely optional:

<a href="https://buymeacoffee.com/wianf1racing" target="_blank"><img src="https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-wianf1racing-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy Me a Coffee" /></a>

👉 **https://buymeacoffee.com/wianf1racing**

---

## License

Released under the **[MIT License](LICENSE)** — free for personal and commercial use, open to modification and redistribution.

Inspired by the original [WinDirStat](https://windirstat.net/) project; this is an independent macOS implementation and is not affiliated with the WinDirStat project.
