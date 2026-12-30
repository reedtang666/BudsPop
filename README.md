<div align="center">

<img src="docs/images/menubar-states.png" width="100%" alt="BudsPop Ring-Trio menu bar states in Dark and Light macOS appearance" />

<br /><br />

<img src="docs/images/app-icon.png" width="88" height="88" alt="BudsPop App Icon" />

<h1>BudsPop</h1>

<p>
  <strong>AirPods-style popups & a live Ring-Trio battery bar on macOS for OPPO, OnePlus, and realme earbuds.</strong>
</p>

<p>
  <a href="https://github.com/reedtang666/BudsPop/releases/latest/download/BudsPop-macOS.dmg">
    <img src="https://img.shields.io/badge/Download_for_macOS-DMG-0071E3?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS" />
  </a>
  &nbsp;
  <a href="https://budspop.vercel.app/">
    <img src="https://img.shields.io/badge/Live_Demo-budspop.vercel.app-1D1D1F?style=for-the-badge&logo=vercel&logoColor=white" alt="Live Interactive Demo" />
  </a>
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square" alt="Swift 6.0" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" /></a>
</p>

<p>
  <strong>English</strong> &nbsp;·&nbsp; <a href="README.zh-CN.md">简体中文</a> &nbsp;·&nbsp; <a href="https://budspop.vercel.app/">Interactive Simulator</a>
</p>

</div>

<br />

## Menu Bar Control Center

Built natively with SwiftUI and AppKit to match macOS Control Center — three focused views for daily noise control, hardware toggles, and appearance settings.

<p align="center">
  <img src="docs/images/menubar-showcase.png" width="100%" alt="BudsPop macOS menu bar popover: More Controls, Settings, and Main Control Center" />
</p>

## Popups, Notch Capsule & Custom Themes

Open your charging case for an instant AirPods-style floating card or a top notch capsule. Pick from 5 built-in themes or drop in your own PNG, JPG, HEIC, WebP, or silent GIF animation.

<p align="center">
  <img src="docs/images/themes-showcase.png" width="100%" alt="BudsPop 5 built-in themes and top notch capsule" />
</p>

## Features

- **Authoritative RFCOMM Telemetry (Zero Battery Flicker)** — Communicates directly over the standard Oplus Classic Bluetooth RFCOMM control channel (`0000079A-...` / `00001107-...`) for handshake (`0x0100`), model detection (`0x0103`), exact L/Case/R battery (`0x0106`), wear & lid state (`0x0109`), and live push events (`0x0204`). Zero background BLE scanning drain.
- **Ring-Trio Menu Bar Indicator** — Displays `Left ⭕ Right` directly in the macOS menu bar: left/right percentages flank a color-coded charging-case battery ring (green / orange / red, plus soft gray for cached case readings after removing both buds). Auto-adapts to Dark and Light menu bars, with optional Compact and Icon-Only styles.
- **Capability-Driven Earbud Controls** — Reads your earbud's live `0x0100` capability bitmap to show only supported controls: ANC / Adaptive / Transparency / Off, 4 ANC depths (Smart / Deep / Moderate / Light), Spatial Audio (Off / Fixed / Head Tracking), Game Low-Latency, In-Ear Wear Detection, and Dual-Device Connection management.
- **Unobtrusive Desktop Workflow** — Fullscreen Do Not Disturb, deduplicated low-battery alerts (20% / 10%), zero-permission global shortcut (`⌘⇧E` via Carbon `RegisterEventHotKey`, no Accessibility permission required), and native Launch at Login (`SMAppService`).

## Supported Models

Hardware-verified end-to-end on **OPPO Enco Free4 (Dynaudio Edition)**. Any OPPO / OnePlus / realme earbud supporting the standard Oplus RFCOMM protocol works automatically via live capability discovery, with 32 models pre-configured:

<details>
<summary>View 32 pre-configured OPPO / OnePlus / realme models</summary>

<br />

| Brand | Models |
| :--- | :--- |
| **OPPO** | Enco Free4 (Dynaudio Edition), Enco Free3, Enco Free2, Enco X4, Enco X2, Enco X, Enco Air5 Pro, Enco Air5, Enco Air3 Pro, Enco Air2 Pro, Enco Buds3 Pro, Enco Buds2, Enco Buds |
| **OnePlus** | Buds Pro 4, Buds Pro 3, Buds Pro 2, Buds 4, Buds 3, Nord Buds 4 Pro, Nord Buds 3 Pro, Nord Buds 3, Nord Buds 3r, Buds Clip |
| **realme** | Buds Air8 Pro, Buds Air8, Buds Air7 Pro, Buds Air7, Buds Air6 Pro, Buds Air6, Buds T310, Buds T300, Buds T200 Lite |

</details>

## Installation

**Requirements:** macOS 14 Sonoma or later, and an OPPO / OnePlus / realme earbud paired in **System Settings → Bluetooth**.

1. Download the latest `BudsPop-*-macOS.dmg` from [Releases](https://github.com/reedtang666/BudsPop/releases/latest).
2. Open the disk image and drag **BudsPop** into **Applications**.
3. On first launch, allow **Bluetooth** access. Because releases are ad-hoc signed without an Apple Developer notarization certificate, if macOS Gatekeeper warns on first open, right-click `BudsPop.app` in Finder and choose **Open**, or run:
   ```bash
   xattr -cr /Applications/BudsPop.app
   ```

## Build from Source

Requires macOS 14+ and Xcode 15.3+ (Swift 5.10 / 6.0+):

```bash
git clone https://github.com/reedtang666/BudsPop.git
cd BudsPop

# Run unit tests
swift test

# Build native .app bundle
chmod +x build_app.sh build_dmg.sh
./build_app.sh

# Package distributable .dmg with SHA256 checksums
./build_dmg.sh 1.0.2
```

## Credits & License

BudsPop is an independent open-source project and is not affiliated with OPPO, OnePlus, realme, or Apple.

- Protocol documentation & community research: [QuickBuds](https://github.com/spizganed/QuickBuds), [OPPO-Pods-for-macOS](https://github.com/ssigpoy/OPPO-Pods-for-macOS), [OPPO-Pods-Connect](https://github.com/SleepyEr1c/OPPO-Pods-Connect), and [buds-control](https://github.com/junedkhatri31/buds-control).
- Menu bar Ring-Trio & restrained UI inspiration: [Status Trio](https://github.com/lingyired/status-trio).

Released under the [MIT License](LICENSE).
