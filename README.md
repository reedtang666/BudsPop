<div align="center">

<img src="docs/images/app-icon.png" width="88" height="88" alt="BudsPop App Icon" />

<h1>BudsPop</h1>

<p>
  <strong>AirPods-style native popups, live battery menu bar & hardware controls on macOS for OPPO, OnePlus, realme, and Sony (MDR v2) headphones.</strong>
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

## Popups, Notch Capsule & Custom Themes

Open your TWS charging case or connect your over-ear headphones for an instant AirPods-style floating card or a top notch capsule. TWS earbuds include 5 original themes, while over-ear headphones feature 4 dedicated pure-vector themes (**Glass / Studio White / Obsidian / Aurora Blue**) — both supporting custom local PNG, JPG, HEIC, WebP, or silent GIF animations with live in-settings preview.

<p align="center">
  <img src="docs/images/sony-over-ear-showcase.png" width="100%" alt="BudsPop Sony MDR v2 over-ear 4 vector themes, notch capsule, and single-ring menu bar" />
</p>

<p align="center">
  <img src="docs/images/themes-showcase.png" width="100%" alt="BudsPop 5 built-in TWS themes and top notch capsule" />
</p>

## Menu Bar Control Center

Built natively with SwiftUI and AppKit to match macOS Control Center — three focused views for daily noise control, hardware toggles, and appearance settings, paired with a live adaptive battery indicator in your menu bar.

<p align="center">
  <img src="docs/images/menubar-showcase.png" width="100%" alt="BudsPop macOS menu bar popover: More Controls, Settings, and Main Control Center" />
</p>

<p align="center">
  <img src="docs/images/menubar-states.png" width="100%" alt="BudsPop Ring-Trio menu bar states in Dark and Light macOS appearance" />
</p>

## Features

- **Dual-Engine Authoritative RFCOMM (Zero Battery Flicker)** — Speaks directly over Oplus RFCOMM (`0000079A-...` / `00001107-...`) and Sony MDR v2 RFCOMM (`956C7B26-...`, strictly avoiding legacy v1) for exact battery telemetry, model/firmware detection, and live hardware push events. Zero background BLE scanning drain.
- **Adaptive Menu Bar Battery Indicator** — Shows `Left ⭕ Right` Ring-Trio for TWS earbuds and automatically switches to a compact Single-Ring `⭕🎧 100` indicator for over-ear headphones. Auto-adapts to Dark and Light menu bars with an Icon-Only option.
- **Capability-Driven Hardware Controls** —
  - **Oplus (OPPO / OnePlus / realme)**: ANC / Adaptive / Transparency / Off, 4 ANC depths, Spatial Audio, Game Low-Latency, In-Ear Wear Detection, and Dual-Device Connection management.
  - **Sony (MDR v2)**: ANC / Ambient Sound (1–20 level slider + Focus on Voice) / Off, 9 EQ presets, DSEE upscaling, Bluetooth Connection Quality (Sound Quality / Stable Connection), Dual-Device Multipoint switch, and Remote Power Off with confirmation.
- **Unobtrusive Desktop Workflow** — Fullscreen Do Not Disturb, deduplicated low-battery alerts (20% / 10%), zero-permission Carbon global shortcuts (**`⌘⇧E`** to show/hide popup, **`⌘⇧N`** to toggle ANC ↔ Ambient/Transparency), native Launch at Login (`SMAppService`), and built-in update checker.

## Global Shortcuts

Powered by native macOS Carbon `RegisterEventHotKey` with **zero Accessibility permission required** (toggleable in Settings):

| Shortcut | Action |
| :--- | :--- |
| **`⌘ ⇧ E`** | Show / hide the battery popup anytime |
| **`⌘ ⇧ N`** | Instantly toggle **ANC ↔ Ambient / Transparency** (works on both Oplus & Sony) |

## Supported Models

Hardware-verified end-to-end on **OPPO Enco Free4 (Dynaudio Edition)** and **Sony WH-CH720N (FW 1.1.4)**. Any OPPO / OnePlus / realme earbud supporting Oplus RFCOMM and modern **Sony MDR v2** headphones (excluding legacy v1 models like XM3) work automatically:

<details>
<summary>View pre-configured OPPO / OnePlus / realme / Sony models</summary>

<br />

| Brand | Models |
| :--- | :--- |
| **OPPO** | Enco Free4 (Dynaudio Edition, verified), Enco Free3, Enco Free2, Enco X4, Enco X2, Enco X, Enco Air5 Pro, Enco Air5, Enco Air3 Pro, Enco Air2 Pro, Enco Buds3 Pro, Enco Buds2, Enco Buds |
| **OnePlus** | Buds Pro 4, Buds Pro 3, Buds Pro 2, Buds 4, Buds 3, Nord Buds 4 Pro, Nord Buds 3 Pro, Nord Buds 3, Nord Buds 3r, Buds Clip |
| **realme** | Buds Air8 Pro, Buds Air8, Buds Air7 Pro, Buds Air7, Buds Air6 Pro, Buds Air6, Buds T310, Buds T300, Buds T200 Lite |
| **Sony (MDR v2)** | **WH-CH720N (verified)**, plus standard MDR v2 models such as WH-1000XM5, WH-1000XM6, WF-1000XM5, ULT WEAR, LinkBuds (legacy v1 models excluded) |

</details>

## Installation

**Requirements:** macOS 14 Sonoma or later, and an OPPO / OnePlus / realme or Sony (MDR v2) headphone paired in **System Settings → Bluetooth**.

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
./build_dmg.sh 1.0.3
```

## Credits & License

BudsPop is an independent open-source project and is not affiliated with OPPO, OnePlus, realme, Sony, or Apple.

- Protocol documentation & community research: [QuickBuds](https://github.com/spizganed/QuickBuds), [OPPO-Pods-for-macOS](https://github.com/ssigpoy/OPPO-Pods-for-macOS), [OPPO-Pods-Connect](https://github.com/SleepyEr1c/OPPO-Pods-Connect), [buds-control](https://github.com/junedkhatri31/buds-control), and [SonyHeadphonesClient](https://github.com/mos9527/SonyHeadphonesClient).
- Menu bar Ring-Trio & restrained UI inspiration: [Status Trio](https://github.com/lingyired/status-trio).

Released under the [MIT License](LICENSE).
