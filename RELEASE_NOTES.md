## Version 1.0.3 (English + 中文，中文在下方)

### English

#### New Features
- **Sony MDR v2 Headphone Support**: Added native Classic Bluetooth RFCOMM support for Sony MDR v2 devices (`956C7B26-...`, hardware-verified on **Sony WH-CH720N**, also compatible with WH-1000XM5 / WF-1000XM5 / ULT WEAR / LinkBuds; legacy v1 devices such as XM3 are intentionally excluded).
- **Over-Ear Popup, Notch Capsule & Single-Ring Menu Bar**: Automatically adapts the UI when an over-ear headphone connects — featuring a pure SwiftUI vector headphone illustration, horizontal single-battery card, 4 dedicated over-ear themes (**Glass / Studio White / Obsidian / Aurora Blue**) plus custom PNG/GIF support, and a compact single-ring menu bar icon.
- **Sony Extended Controls**: Added **EQ Presets** (Off / Excited / Bright / Mellow / Relaxed / Vocal / Bass Boost / Treble Boost / Speech), **1–20 Ambient Sound Level & Focus on Voice**, **DSEE Upscaling**, **Bluetooth Connection Quality** (Sound Quality / Stable Connection), **Dual-Device Multipoint**, and **Remote Power Off** with confirmation.
- **One-Key ANC Toggle (`⌘⇧N`)**: Added a zero-permission Carbon global shortcut `⌘⇧N` to toggle **ANC ↔ Ambient/Transparency** instantly on both Oplus and Sony headphones, with live popup confirmation.
- **Live Theme Preview & Quality-of-Life Fixes**: Added an in-place **Preview** button in Settings so you can live-switch themes while the popup stays visible, prioritized active connected devices on launch, added silent RFCOMM auto-reconnect, and surfaced clear Launch-at-Login guidance when running outside `/Applications`.

#### Installation Note
If macOS Gatekeeper warns on first launch of an ad-hoc signed build, right-click `BudsPop.app` in Finder and choose **Open**, or run:
```bash
xattr -cr /Applications/BudsPop.app
```

---

### 中文

#### 新增功能
- **新增 Sony 耳机（MDR v2 协议）原生支持**：直连索尼标准 MDR v2 经典蓝牙 RFCOMM 通道（`956C7B26-...`），已在 **Sony WH-CH720N** 完成全流程实机验证，并兼容 WH-1000XM5、WF-1000XM5、ULT WEAR、LinkBuds 等现役 MDR v2 机型（不含老款 v1 机型）。
- **头戴式专属弹窗、刘海胶囊与单电环顶栏**：连上头戴耳机时自动切换为纯 SwiftUI 矢量头戴插画、横向单电圆环卡片、头戴式刘海胶囊与顶栏「单电环」图标；独立记忆 **4 套纯矢量头戴主题（毛玻璃 / 柔光白 / 曜石黑 / 极光蓝）**，并继续支持自定义图片 / GIF，与欧加充电盒主题互不串台。
- **索尼高频音质与连接控制**：新增 **9 档 EQ 均衡器预设**（关闭 / 激昂 / 欢快 / 柔和 / 放松 / 人声 / 低音增强 / 高音增强 / 演讲）、**1–20 档环境声通透滑块与关注语音**、**DSEE 声音增强**、**蓝牙连接质量（音质优先 / 稳定优先）**、**双设备连接开关** 以及带二次确认的 **远程关机**。
- **全局快捷键一键切降噪（`⌘⇧N`）**：新增免辅助功能权限的 `⌘⇧N` 快捷键，随时一键在 **降噪 ↔ 通透（环境声）** 之间切换并闪现弹窗提示（欧加与索尼均适用）。
- **体验细节优化**：设置页弹窗主题旁新增 **「预览效果」** 实时换肤预览；优化多副耳机启动优先级（已连接设备优先）；增加控制通道空闲回收自动重连与开机自启路径提示。

#### 首次打开提示
因开源版采用本地 Ad-Hoc 签名，若首次打开触发 macOS 系统拦截，请在访达右键 `BudsPop.app` 选择「打开」，或在终端执行一次：
```bash
xattr -cr /Applications/BudsPop.app
```
