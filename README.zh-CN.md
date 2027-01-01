<div align="center">

<img src="docs/images/app-icon.png" width="88" height="88" alt="BudsPop 应用图标" />

<h1>BudsPop</h1>

<p>
  <strong>让 OPPO / 一加 / 真我与 Sony（MDR v2）耳机在 macOS 上拥有 AirPods 级原生弹窗、精准电量顶栏与高频硬件控制。</strong>
</p>

<p>
  <a href="https://github.com/reedtang666/BudsPop/releases/latest/download/BudsPop-macOS.dmg">
    <img src="https://img.shields.io/badge/下载_macOS_版本-DMG-0071E3?style=for-the-badge&logo=apple&logoColor=white" alt="下载 macOS 版本" />
  </a>
  &nbsp;
  <a href="https://budspop.vercel.app/">
    <img src="https://img.shields.io/badge/在线体验-budspop.vercel.app-1D1D1F?style=for-the-badge&logo=vercel&logoColor=white" alt="在线交互体验" />
  </a>
</p>

<p>
  <img src="https://img.shields.io/badge/macOS-14%2B-111111?style=flat-square" alt="macOS 14+" />
  <img src="https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square" alt="Swift 6.0" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" /></a>
</p>

<p>
  <a href="README.md">English</a> &nbsp;·&nbsp; <strong>简体中文</strong> &nbsp;·&nbsp; <a href="https://budspop.vercel.app/">在线模拟官网</a>
</p>

</div>

<br />

## 开盒 / 连接弹窗、刘海胶囊与自定义主题

TWS 耳机开盖即弹 AirPods 风格毛玻璃卡片或顶部刘海胶囊（内置 5 套原创主题）；头戴式耳机连接即弹纯矢量头戴卡片（内置 **毛玻璃 / 柔光白 / 曜石黑 / 极光蓝** 4 套独立主题）。两种形态均支持导入本地 PNG / JPG / HEIC / WebP 与无声 GIF 动图，并可在设置页实时预览换肤。

<p align="center">
  <img src="docs/images/sony-over-ear-showcase.png" width="100%" alt="BudsPop Sony MDR v2 头戴式 4 套纯矢量主题、刘海胶囊与单电环顶栏" />
</p>

<p align="center">
  <img src="docs/images/themes-showcase.png" width="100%" alt="BudsPop 5 套内置 TWS 弹窗主题与顶部刘海胶囊" />
</p>

## 菜单栏控制中心

纯原生 SwiftUI + AppKit 打造，贴合 macOS 控制中心视觉节奏——主控页、更多控制与偏好设置三页分层，高频操作一触即达，顶部状态栏按耳机形态自动切换「环形三电」与「单电环」。

<p align="center">
  <img src="docs/images/menubar-showcase.png" width="100%" alt="BudsPop 菜单栏面板：更多控制、偏好设置与主控页" />
</p>

<p align="center">
  <img src="docs/images/menubar-states.png" width="100%" alt="BudsPop 环形三电顶栏深浅色全状态预览" />
</p>

## 核心特性

- **欧加 + 索尼双引擎 RFCOMM 协议（零闪烁、零 BLE 扫频）** — 欧加系直连 `0000079A-...` / `00001107-...` 通道读取精确三电与硬件位图；索尼系直连 MDR v2 控制通道（`956C7B26-...`，绝不触碰旧款 v1），支持型号/固件读取、精准电量与按键事件实时推送。
- **自适应顶栏电量图标** — 连接欧加 TWS 自动展示「环形三电（`左耳 ⭕ 右耳`）」；连接索尼头戴自动切换为「单电环（`⭕🎧 100`）」，均支持自动适配深浅顶栏及「纯图标」模式。
- **按硬件能力驱动的高频控制** —
  - **欧加系**：降噪 / 自适应 / 通透 / 关闭四模式、4 档降噪深度、空间音频、游戏低延迟、佩戴检测与设备双连管理。
  - **索尼 MDR v2**：降噪 / 环境声（1–20 档通透滑块 + 关注语音）/ 关闭、9 档均衡器 EQ 预设、DSEE 声音增强、蓝牙连接质量（音质优先 / 稳定优先）、双设备连接开关与防误触远程关机。
- **零打扰桌面体验** — 全屏看剧/游戏自动静默、低电量自动提醒（20% / 10% 去重）、原生 Carbon 免权限双全局快捷键（**`⌘⇧E`** 随时呼出弹窗、**`⌘⇧N`** 一键切换降噪 ↔ 通透）、原生 `SMAppService` 开机自启与内置检查更新。

## 全局快捷键

基于 macOS 原生 Carbon `RegisterEventHotKey` 实现，**无需开启系统「辅助功能」权限**（可在设置页随时关闭）：

| 快捷键 | 功能 |
| :--- | :--- |
| **`⌘ ⇧ E`** | 随时呼出 / 收起耳机电量弹窗 |
| **`⌘ ⇧ N`** | 一键切换 **降噪 ↔ 通透（环境声）**（欧加与索尼均适用） |

## 支持型号

已在 **OPPO Enco Free4（丹拿版）** 与 **Sony WH-CH720N（固件 1.1.4）** 完成全流程实机验证。凡支持标准欧加 RFCOMM 协议的 OPPO / OnePlus / realme 耳机，以及支持 **Sony MDR v2** 协议的主流新款索尼耳机（不含 XM3 等老款 v1 机型）均可自动适配：

<details>
<summary>展开查看预置支持的 OPPO / OnePlus / realme / Sony 机型</summary>

<br />

| 品牌 | 支持型号 |
| :--- | :--- |
| **OPPO** | Enco Free4（丹拿版，实机验证）、Enco Free3、Enco Free2、Enco X4、Enco X2、Enco X、Enco Air5 Pro、Enco Air5、Enco Air3 Pro、Enco Air2 Pro、Enco Buds3 Pro、Enco Buds2、Enco Buds |
| **OnePlus** | Buds Pro 4、Buds Pro 3、Buds Pro 2、Buds 4、Buds 3、Nord Buds 4 Pro、Nord Buds 3 Pro、Nord Buds 3、Nord Buds 3r、Buds Clip |
| **realme** | Buds Air8 Pro、Buds Air8、Buds Air7 Pro、Buds Air7、Buds Air6 Pro、Buds Air6、Buds T310、Buds T300、Buds T200 Lite |
| **Sony (MDR v2)** | **WH-CH720N（实机验证）**，以及兼容标准 MDR v2 协议的 WH-1000XM5、WH-1000XM6、WF-1000XM5、ULT WEAR、LinkBuds 等（不支持老款 v1 机型） |

</details>

## 安装使用

**系统要求**：macOS 14 Sonoma 及以上，且已在「系统设置 → 蓝牙」配对 OPPO / OnePlus / realme 或 Sony（MDR v2）耳机。

1. 前往 [Releases](https://github.com/reedtang666/BudsPop/releases/latest) 下载最新 `BudsPop-*-macOS.dmg`。
2. 双击镜像，将 **BudsPop** 拖入 **Applications** 文件夹。
3. 首次启动请允许 **蓝牙权限**。因开源版本采用本地 Ad-Hoc 签名，若首次触发系统 Gatekeeper 提示，请在 Finder 中右键 `BudsPop.app` 选择「打开」，或在终端执行：
   ```bash
   xattr -cr /Applications/BudsPop.app
   ```

## 从源码构建

需要 macOS 14+ 与 Xcode 15.3+（Swift 5.10 / 6.0+）：

```bash
git clone https://github.com/reedtang666/BudsPop.git
cd BudsPop

# 运行单元测试
swift test

# 打包为原生 .app
chmod +x build_app.sh build_dmg.sh
./build_app.sh

# 打包为可分发 .dmg 安装镜像（含 SHA256 校验）
./build_dmg.sh 1.0.3
```

## 致谢与协议

本项目为独立开源工具，与 OPPO / OnePlus / realme / Sony / Apple 无关联。

- 协议研究参考：[QuickBuds](https://github.com/spizganed/QuickBuds)、[OPPO-Pods-for-macOS](https://github.com/ssigpoy/OPPO-Pods-for-macOS)、[OPPO-Pods-Connect](https://github.com/SleepyEr1c/OPPO-Pods-Connect)、[buds-control](https://github.com/junedkhatri31/buds-control) 与 [SonyHeadphonesClient](https://github.com/mos9527/SonyHeadphonesClient)。
- 顶栏环形图标与克制风格灵感参考：[Status Trio](https://github.com/lingyired/status-trio)。

基于 [MIT License](LICENSE) 开源。
