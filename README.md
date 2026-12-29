# BudsPop

[![Platform](https://img.shields.io/badge/platform-macOS%2014%2B-111111.svg)](#系统要求)
[![Swift](https://img.shields.io/badge/Swift-6.0-F05138.svg)](Package.swift)
[![License](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

> Native macOS AirPods-style popup & menu bar controller for **OPPO / OnePlus / realme** earbuds — real-time L/Case/R battery ring, ANC, spatial audio, themes & GIF support.

让 **OPPO / 一加 / 真我** 耳机在 macOS 上拥有 AirPods 级开盒弹窗与「环形三电」顶栏——原生 SwiftUI 打造，轻量常驻、零后台 BLE 扫频耗电。

---

## 核心特性

- **权威 RFCOMM 协议（精准三电、零闪烁）**
  - 通过欧加系标准经典蓝牙 RFCOMM 控制通道（SDP UUID `0000079A-...` / `00001107-...`）完成握手（`0x0100`）、型号识别（`0x0103`）、精确三电查询（`0x0106`）、佩戴/开合盖检测（`0x0109`）与实时事件推送订阅（`0x0204`）。
  - 耳机离盒合盖后自动保留充电盒上次读数并标注「上次」；合盖或断连自动收起弹窗，再次开盒必弹。
- **「环形三电」顶部导航栏**
  - 连接时顶栏以 `左耳 ⭕ 右耳` 样式直观呈现三电：左侧为左耳、中间彩色外环为充电盒电量、右侧为右耳；低电量自动变橙红预警，盒离盒显示柔和灰环，自动适配深色/浅色顶栏。
  - 亦支持在设置中切换为「简洁单值」或「纯图标」。
- **双弹窗样式 + 5 套原创内置主题 + 自定义图片 / GIF**
  - 支持 **底部悬浮卡片** 与 **顶部刘海胶囊** 双样式自由切换。
  - 内置 5 套无版权原创主题：**原生毛玻璃 / 经典丹拿银 / 深空暗夜 / 国潮迎喜 / 萌宠橘猫**，并支持选择本地 **PNG / JPG / HEIC / WebP / GIF 动图**（无声播放，不抢蓝牙音频）。
- **高频耳机控制（按型号能力自动显隐）**
  - **噪声控制**：降噪 / 自适应 / 通透 / 关闭四模式直切，支持 4 档降噪深度（智能 / 深度 / 中度 / 轻度），未佩戴时切换友好轻提示。
  - **更多控制**（菜单栏可折叠）：空间音频三档（关闭 / 固定 / 头部跟踪）、游戏低延迟、佩戴检测、设备双连开关与双联设备列表。
  - **多设备支持**：自动识别全部已配对欧加耳机并支持菜单栏切换；内置 30+ 款 OPPO / OnePlus / realme 型号能力表。
- **零打扰桌面体验**
  - **全屏时不打扰**、**低电量自动提醒（20% / 10%）**、**全局快捷键 `⌘⇧E` 随时呼出弹窗**（原生 Carbon 热键，无需辅助功能权限）、**原生开机自启（`SMAppService`）**。

---

## 系统要求

- macOS 14 Sonoma 或更高版本
- 已在「系统设置 → 蓝牙」配对的 OPPO / OnePlus / realme 蓝牙耳机（已在 **OPPO Enco Free4 丹拿版** 完成全流程实机验证）

## 安装使用

1. 前往 [Releases](https://github.com/reedtang666/BudsPop/releases) 下载最新 `BudsPop-*-macOS.dmg`。
2. 双击镜像，将 **BudsPop** 拖入 **Applications** 文件夹。
3. 首次启动请允许 **蓝牙权限**（因采用本地 ad-hoc 签名，首次若被 Gatekeeper 提示，请在 Finder 中右键 App 选择「打开」）。

## 从源码构建与打包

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
./build_dmg.sh 1.0.0
```

推送语义化标签（如 `git tag v1.0.0 && git push origin v1.0.0`）时，GitHub Actions 会自动执行单元测试、构建 `.dmg` 并发布到 GitHub Releases。

## 协议致谢

本项目为独立开源工具，与 OPPO / OnePlus / realme / Apple 无关联。协议实现参考了社区开源研究：[QuickBuds](https://github.com/spizganed/QuickBuds)、[OPPO-Pods-for-macOS](https://github.com/ssigpoy/OPPO-Pods-for-macOS)、[OPPO-Pods-Connect](https://github.com/SleepyEr1c/OPPO-Pods-Connect) 与 [buds-control](https://github.com/junedkhatri31/buds-control)。

## License

[MIT License](LICENSE)
