## Version 1.0.1 (English + 中文，中文在下方)

### English

#### Highlights
- **Redesigned Native Menu Bar Control Center**: Rebuilt the menu bar popover into three restrained macOS Control Center views (**Main / More Controls / Settings**), removing redundant row icons and native gray dropdown pickers.
- **Visual Theme Selector**: Replaced the theme dropdown with a horizontal 5-theme miniature thumbnail picker plus one-click custom PNG / JPG / HEIC / WebP / silent GIF import.
- **Interactive Web Simulator**: Launched [budspop.vercel.app](https://budspop.vercel.app/) to preview Ring-Trio states, 5 themes, and open-lid popups directly in the browser.

#### Fixes
- Propagated release version cleanly through `build_app.sh` and `build_dmg.sh` so `Info.plist` reports `1.0.1`.
- Upgraded GitHub Actions release workflow to `macos-latest` and published a permanent direct-download `BudsPop-macOS.dmg` asset alongside the versioned DMG.

#### Installation Note
Because open-source releases are ad-hoc signed without an Apple Developer notarization certificate, if macOS Gatekeeper warns on first launch, right-click `BudsPop.app` in Finder and choose **Open**, or run:
```bash
xattr -cr /Applications/BudsPop.app
```

---

### 中文

#### 核心更新
- **菜单栏控制中心重构**：全面精简冗余装饰与原生灰条下拉框，拆分为贴合 macOS 控制中心的 **「主控页 / 更多控制 / 设置」** 三页结构。
- **可视化主题选卡**：设置页改用分段控件与 5 套内置主题真实微缩图选卡，并支持一键导入本地 PNG / JPG / HEIC / WebP / 无声 GIF 动图。
- **在线交互模拟官网**：上线 [budspop.vercel.app](https://budspop.vercel.app/)，无需下载即可在浏览器实时体验环形三电顶栏、5 套主题与开盒弹窗。

#### 修复与优化
- 修复 `build_app.sh` 与 `build_dmg.sh` 版本透传，打包生成的 `Info.plist` 正确显示 `1.0.1`。
- 升级 GitHub Actions 自动构建环境为 `macos-latest`，同步提供固定直链 `BudsPop-macOS.dmg`（官网点击按钮即可直接下载 DMG）。

#### 首次打开提示
因开源版采用本地 Ad-Hoc 签名，若首次打开触发 macOS 系统拦截，请在访达右键 `BudsPop.app` 选择「打开」，或在终端执行一次：
```bash
xattr -cr /Applications/BudsPop.app
```
