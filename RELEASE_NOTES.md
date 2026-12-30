## Version 1.0.2 (English + 中文，中文在下方)

### English

#### New Features
- **Built-in Software Updater**: Added **Check for Updates…** in the menu bar `⋯` menu and Settings footer. Displays release notes natively, verifies DMG SHA-256 checksums, and supports **Automatically download and install updates**, **Install on Quit**, **Skip This Version**, and one-click **Install and Relaunch**.
- **About BudsPop Window**: Added a native **About BudsPop** window with version/build info and direct links to the official website ([budspop.vercel.app](https://budspop.vercel.app/)), GitHub repository, update checker, and issue tracker.

#### Installation Note
If macOS Gatekeeper warns on first launch of an ad-hoc signed build, right-click `BudsPop.app` in Finder and choose **Open**, or run:
```bash
xattr -cr /Applications/BudsPop.app
```

---

### 中文

#### 新增功能
- **原生检查更新与自动升级**：在菜单栏底栏 `⋯` 菜单及设置页新增 **「检查更新…」**。支持展示中文更新日志、下载进度与 SHA-256 校验，可勾选 **「以后自动下载并安装更新」**，并支持 **「跳过这个版本」**、**「退出应用时安装」** 与一键 **「安装并重启应用」**。
- **关于 BudsPop 窗口与官网直达**：新增原生 **「关于 BudsPop」** 窗口与菜单快捷入口，用户可在应用内查看当前版本号，并一键前往官方网站（[budspop.vercel.app](https://budspop.vercel.app/)）、GitHub 仓库及问题反馈页。

#### 首次打开提示
因开源版采用本地 Ad-Hoc 签名，若首次打开触发 macOS 系统拦截，请在访达右键 `BudsPop.app` 选择「打开」，或在终端执行一次：
```bash
xattr -cr /Applications/BudsPop.app
```
