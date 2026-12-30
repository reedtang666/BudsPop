<div align="center">

<img src="docs/images/menubar-states.png" width="100%" alt="BudsPop 环形三电顶栏深浅色全状态预览" />

<br /><br />

<img src="docs/images/app-icon.png" width="88" height="88" alt="BudsPop 应用图标" />

<h1>BudsPop</h1>

<p>
  <strong>让 OPPO / 一加 / 真我耳机在 macOS 上拥有 AirPods 级开盒弹窗与「环形三电」顶栏。</strong>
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

## 菜单栏控制中心

纯原生 SwiftUI + AppKit 打造，贴合 macOS 控制中心视觉节奏——主控页、更多控制与偏好设置三页分层，高频操作一触即达。

<p align="center">
  <img src="docs/images/menubar-showcase.png" width="100%" alt="BudsPop 菜单栏面板：更多控制、偏好设置与主控页" />
</p>

## 开盒弹窗、刘海胶囊与自定义主题

开盖即弹 AirPods 风格毛玻璃卡片或顶部刘海胶囊；内置 5 套原创主题，并支持导入本地 PNG / JPG / HEIC / WebP 与无声 GIF 动图。

<p align="center">
  <img src="docs/images/themes-showcase.png" width="100%" alt="BudsPop 5 套内置弹窗主题与顶部刘海胶囊" />
</p>

## 核心特性

- **权威 RFCOMM 协议（精准三电、零闪烁）** — 直连欧加系标准经典蓝牙 RFCOMM 控制通道（`0000079A-...` / `00001107-...`），完整握手（`0x0100`）、型号识别（`0x0103`）、精确三电（`0x0106`）、佩戴与开合盖检测（`0x0109`）及事件推送订阅（`0x0204`）。电量与欢律 App 一致，零后台 BLE 扫频耗电。
- **「环形三电」顶部导航栏** — 顶栏以 `左耳 ⭕ 右耳` 直观呈现三电：左右数字对应双耳，中间彩色进度环代表充电盒（绿 / 橙 / 红分级预警，耳机离盒合盖后自动保留上次盒电并显示柔和灰环）。自动适配深浅顶栏，亦可切换为「单值」或「纯图标」。
- **按硬件能力驱动的高频控制** — 自动读取耳机 `0x0100` 能力位图动态显隐：降噪 / 自适应 / 通透 / 关闭四模式、4 档降噪深度（智能 / 深度 / 中度 / 轻度）、未佩戴切换降噪轻提示、空间音频（关闭 / 固定 / 头部跟踪）、游戏低延迟、佩戴检测与设备双连管理。
- **零打扰桌面体验** — 全屏看剧/游戏自动静默、低电量自动提醒（20% / 10% 去重）、原生 Carbon 全局快捷键 `⌘⇧E` 随时呼出弹窗（无需辅助功能权限）、原生 `SMAppService` 开机自启。

## 支持型号

已在 **OPPO Enco Free4（丹拿版）** 完成全流程实机验证。凡支持标准欧加 RFCOMM 协议的 OPPO / OnePlus / realme 耳机均可通过能力位图自动适配，并内置 32 款常见型号档案：

<details>
<summary>展开查看 32 款预置 OPPO / OnePlus / realme 型号</summary>

<br />

| 品牌 | 支持型号 |
| :--- | :--- |
| **OPPO** | Enco Free4（丹拿版）、Enco Free3、Enco Free2、Enco X4、Enco X2、Enco X、Enco Air5 Pro、Enco Air5、Enco Air3 Pro、Enco Air2 Pro、Enco Buds3 Pro、Enco Buds2、Enco Buds |
| **OnePlus** | Buds Pro 4、Buds Pro 3、Buds Pro 2、Buds 4、Buds 3、Nord Buds 4 Pro、Nord Buds 3 Pro、Nord Buds 3、Nord Buds 3r、Buds Clip |
| **realme** | Buds Air8 Pro、Buds Air8、Buds Air7 Pro、Buds Air7、Buds Air6 Pro、Buds Air6、Buds T310、Buds T300、Buds T200 Lite |

</details>

## 安装使用

**系统要求**：macOS 14 Sonoma 及以上，且已在「系统设置 → 蓝牙」配对 OPPO / OnePlus / realme 耳机。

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
./build_dmg.sh 1.0.2
```

## 致谢与协议

本项目为独立开源工具，与 OPPO / OnePlus / realme / Apple 无关联。

- 协议研究参考：[QuickBuds](https://github.com/spizganed/QuickBuds)、[OPPO-Pods-for-macOS](https://github.com/ssigpoy/OPPO-Pods-for-macOS)、[OPPO-Pods-Connect](https://github.com/SleepyEr1c/OPPO-Pods-Connect) 与 [buds-control](https://github.com/junedkhatri31/buds-control)。
- 顶栏环形图标与克制风格灵感参考：[Status Trio](https://github.com/lingyired/status-trio)。

基于 [MIT License](LICENSE) 开源。
