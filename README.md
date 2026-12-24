<div align="center">

<img src="docs/banner.png" alt="MacDirStat Banner" width="100%" />

<br/><br/>

![macOS](https://img.shields.io/badge/macOS-14.0%2B-blue?logo=apple)
![Apple Silicon](https://img.shields.io/badge/Apple%20Silicon-arm64-black?logo=apple)
![Swift](https://img.shields.io/badge/Swift-5-orange?logo=swift)
![License](https://img.shields.io/badge/License-MIT-green)
![Price](https://img.shields.io/badge/Price-Free%20Forever-brightgreen)
[![Buy Me a Coffee](https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-Support-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/wianf1racing)

**专为 MacBook 设计的免费开源磁盘空间分析与安全清理工具**  
**A free, open-source disk space analyzer & safe cleaner built natively for MacBook (macOS).**

Inspired by [WinDirStat](https://windirstat.net/) / [windirstat/windirstat](https://github.com/windirstat/windirstat) — reimagined with native Swift, SwiftUI & AppKit.  
**100% 源码公开 · MIT 开源协议 · 完全免费 · 无广告 · 无网络上传**

[English](#english) · [中文](#中文) · [⬇️ 直接下载成品 / Download](#download--下载)

</div>

> **平台说明 / Platform Note**：MacDirStat 是给 **MacBook / Mac 电脑（macOS）** 使用的桌面软件，不是 iPhone 上的 iOS App。原生适配 Apple Silicon（M1/M2/M3/M4 等 arm64 芯片），无需安装完整版 Xcode 即可从源码构建。

---

## 界面预览 / Screenshots

### 经典三栏总览（深色模式）· Classic Three-Pane Overview (Dark)
参照 WinDirStat 经典布局：**左上目录树表格 + 右上扩展名颜色图例 + 底部整宽大矩形树图**。每种扩展名拥有独立鲜明颜色，与树图色块 1:1 对应。
![Dark Treemap](docs/screenshots/treemap-dark.png)

### 浅色模式 · Light Mode
白色底色 + 清晰分隔描边 + 大号高对比标签，同样清爽易读。
![Light Treemap](docs/screenshots/treemap-light.png)

### 英文界面 · English Interface
支持 **简体中文 / English** 一键实时切换，界面、菜单、弹窗提示同步更新。
![English UI](docs/screenshots/treemap-en.png)

### 安全清理建议 · Safe Cleanup Suggestions
自动统计用户缓存、日志、Xcode 派生数据、模拟器缓存、iOS 备份等“空间大户”，清理只进废纸篓。
![Cleanup](docs/screenshots/cleanup.png)

### 首次扫描权限引导 · Full Disk Access Guide
首次扫描前自动弹出权限引导，扫描后若仍有受保护目录无法读取，会在顶部显示醒目提示横幅，一键跳转系统设置或重新扫描。
![Permission Prompt](docs/screenshots/permission-prompt.png)

### 设置窗口：语言与权限 · Settings: Language & Permissions
按 `⌘,` 或点击工具栏「Settings」打开，可切换语言并一键跳转 macOS 完全磁盘访问权限设置。
<img src="docs/screenshots/settings-language.png" alt="Settings" width="460" />

---

## 中文

### ✨ 功能亮点

- **目录列表（目录树表格）**：可展开/收起文件夹，显示大小、占比色条（相对父级）、文件数；支持按名称 / 大小 / 文件数排序，双击文件夹在树图中放大。
- **颜色图例（扩展名表）**：每种扩展名一种高辨识度颜色，色块与树图严格一致；点击任意扩展名即可在树图中**高亮该类型文件**（其余自动变淡）。
- **Squarified 矩形树图**：面积代表大小、颜色代表扩展名、嵌套方框代表文件夹层级；悬停弹出详情浮层，选中显示黑白双层高亮框，双击放大，面包屑与「返回上一级」自由导航。
- **最大文件**：自动列出体积最大的前 300 个文件及占比。
- **文件类型统计**：12 大类别（视频、音频、图片、文档、代码、压缩包、磁盘镜像等）汇总卡片 + 扩展名 Top 40。
- **重复文件查找**：按大小分组 + **SHA-256 内容哈希**比对（不会误删内容不同的同名文件），默认每组保留最早的一份，勾选副本一键移到废纸篓。
- **清理建议**：用户缓存、日志、Xcode DerivedData、模拟器缓存、废纸篓、iOS 设备备份体积统计，缓存类目录可安全清空到废纸篓（目录保留，系统自动重建）。
- **中英文切换**：默认英文界面，可在设置窗口实时切换为简体中文（手动选择自动保存）。
- **权限引导与整盘精准统计**：首次扫描前弹出「完全磁盘访问权限」引导；扫描后如有受保护目录未读取会显示橙色提示横幅；对 APFS 链接锚点（`/.nofollow` 等）与重复挂载卷按 inode 自动去重，整盘容量统计准确不翻倍。
- **其它视图快捷入口**：实时文件名搜索、拖拽文件夹进窗口扫描、磁盘卷容量条、Finder 右键定位。

### 🛡️ 为什么不会弄坏电脑？

1. **扫描全程只读**：只读取文件名和大小，绝不修改、移动或删除文件；不跟随符号链接，避免循环与重复计数。
2. **删除只有“移到废纸篓”一种方式**：没有永久删除按钮；每次删除都弹出二次确认框列明项目与大小，随时可在废纸篓恢复。
3. **系统关键位置硬保护**：`/System`、`/usr`、`/bin`、`/sbin`、`/private`、`/Library`、`/opt`、`/Applications` 本身、用户主目录本身、`~/Library` 等一律禁止删除。
4. **清理只碰缓存类目录**：清空缓存/日志目录里的内容时保留目录本身；废纸篓和 iOS 备份只提供「分析 / 打开」，不提供删除按钮。
5. **零网络代码、零数据上传**：所有分析都在本机内存中完成。

### ⬇️ 下载与安装

从右侧 **[Releases](https://github.com/aiwian0304-collab/MacDirStat/releases/latest)** 下载 `MacDirStat-macOS-arm64.zip`，或直接点击：
👉 **[下载 MacDirStat-macOS-arm64.zip（最新版）](https://github.com/aiwian0304-collab/MacDirStat/releases/latest/download/MacDirStat-macOS-arm64.zip)**

1. 解压得到 `MacDirStat.app`，拖入「应用程序」文件夹（也可以直接双击运行）。
2. **首次打开提示“未验证的开发者”？**  
   本软件由社区个人免费开源分发，未使用付费的 Apple 开发者证书做公证（Notarization），且使用本机 ad-hoc 签名，这是 macOS Gatekeeper 的正常提示，不代表软件有毒。
   - **方法一（推荐）**：在 Finder 中**右键点击** `MacDirStat.app` → 选择**「打开」** → 在弹窗中再点**「打开」**。
   - **方法二（终端命令）**：
     ```bash
     xattr -cr /Applications/MacDirStat.app
     open /Applications/MacDirStat.app
     ```
   - **最放心的方式**：不放心任何第三方编译包？查看下面「从源码自行构建」，1 分钟在自己电脑上编译，100% 透明可控。

### ☕ 打赏支持 / Support This Project

MacDirStat 完全免费开源，如果它帮你找回了宝贵的磁盘空间，欢迎请作者喝一杯咖啡（打赏完全自愿，不影响任何功能）：

<a href="https://buymeacoffee.com/wianf1racing" target="_blank"><img src="https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-wianf1racing-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy Me a Coffee" /></a>

👉 **打赏链接：https://buymeacoffee.com/wianf1racing**

### 🔐 关于「完全磁盘访问权限」

macOS 默认保护部分目录（如其他 App 的容器数据、邮件、信息等）。未授权时软件会把这些目录标记为“无法访问”并跳过，不影响其它目录统计。  
想看完整磁盘占用：**系统设置 → 隐私与安全性 → 完全磁盘访问权限 → 勾选 MacDirStat**，然后点击「重新扫描」（软件设置窗口里提供了一键打开该设置的按钮）。

### 🛠️ 从源码自行构建（无需完整 Xcode）

只需要 macOS 自带的 Command Line Tools（如果没有，先运行 `xcode-select --install`）：

```bash
git clone https://github.com/aiwian0304-collab/MacDirStat.git
cd MacDirStat
./build.sh
open MacDirStat.app
```

构建脚本会用 `swiftc` 编译全部 Swift 源码、组装 `.app` Bundle、复制图标与 `Info.plist` 并完成本机临时签名。

**命令行参数（可选）**：

```bash
# 启动后自动扫描指定目录
./MacDirStat.app/Contents/MacOS/MacDirStat --scan ~/Downloads

# 指定启动语言（zh 中文 / en 英文）
./MacDirStat.app/Contents/MacOS/MacDirStat --scan ~ --lang en
```

### ⌨️ 快捷键

| 快捷键 | 功能 |
|---|---|
| `⌘,` | 打开设置（切换中 / 英文） |
| `⌘O` | 选择文件夹扫描 |
| `⌘R` | 重新扫描 |
| `⌘1` – `⌘5` | 切换五个视图（矩形树图 / 最大文件 / 文件类型 / 重复文件 / 清理建议） |
| `⇧⌘F` | 在 Finder 中显示所选文件 |
| `⌘⌫` | 把所选文件移到废纸篓（有确认弹窗） |
| `⇧⌘D` | 查找重复文件 |
| 双击树图 / 目录行 | 放大到该文件夹 |

### 📂 代码结构

```
├── build.sh                     # 一键构建脚本（swiftc 直接编译）
├── Resources/
│   ├── Info.plist               # 应用配置与隐私权限说明文案
│   └── AppIcon.icns             # 应用图标
├── Sources/
│   ├── MacDirStatApp.swift      # App 入口与菜单命令
│   ├── AppModel.swift           # 核心状态：扫描/统计/重复文件/清理/废纸篓保护
│   ├── Scanner.swift            # 只读递归扫描器（可取消、不跟随符号链接）
│   ├── TreemapLayout.swift      # Squarified Treemap 矩形树图算法
│   ├── TreemapView.swift        # AppKit 高性能画布绘制与交互
│   ├── ClassicView.swift        # WinDirStat 经典三栏（目录树 + 颜色图例 + 树图）
│   ├── ListViews.swift          # 最大文件 / 文件类型 / 重复文件视图
│   ├── CleanupView.swift        # 清理建议视图
│   ├── ContentView.swift        # 主窗口框架、工具栏、底部状态栏、欢迎页
│   ├── SettingsView.swift       # 设置窗口（语言切换）
│   ├── L10n.swift               # 中英文多语言文案
│   ├── Models.swift             # 数据模型、分类色板、格式化工具
│   └── SidebarView.swift        # 通用组件（磁盘行、清理卡片行等）
├── scripts/make_icon.swift      # Logo 图标生成脚本
└── .github/FUNDING.yml          # GitHub 打赏（Buy Me a Coffee）入口
```

---

## English

### Overview

MacDirStat brings the classic WinDirStat experience to macOS with a native, high-contrast three-pane interface:

- **Top-left — Directory Tree Grid**: Expand/collapse folders, sort by Name, Size or File Count, and read color-coded percentage-of-parent bars.
- **Top-right — Color Legend (Extensions)**: Each top extension gets a distinct color that matches the treemap blocks 1:1. Click any row to highlight that extension in the treemap.
- **Bottom — Full-Width Treemap**: Vivid squarified rectangles with crisp borders, filename + size labels, rich hover tooltips, double-click zoom, and a thick black-and-white selection outline.
- **More tools**: Top 300 Largest Files, File Type summary, SHA-256 Duplicate Finder, Safe Cleanup Suggestions (caches, logs, Xcode DerivedData), and real-time filename search.
- **Language**: English by default, switch to 简体中文 instantly in Settings (`⌘,`).
- **Accurate whole-disk stats**: Guides you to enable Full Disk Access, shows a clear banner for unreadable folders, and deduplicates APFS firmlink anchors (like `/.nofollow`) by inode so totals never double-count.
- **Safe by design**: Read-only scanning, Trash-only deletion with confirmation, protected system paths.

### Safety First

- Scanning is **strictly read-only** and never follows symbolic links.
- Deletion **only moves items to the macOS Trash** and asks for confirmation every time.
- Critical system paths (`/System`, `/usr`, `~/Library`, root home folder, etc.) are protected from deletion.
- Zero networking code — nothing ever leaves your Mac.

### Download & Build

Download `MacDirStat-macOS-arm64.zip` from [Releases](https://github.com/aiwian0304-collab/MacDirStat/releases/latest).  
If macOS warns about an unidentified developer, **right-click → Open** once, or run `xattr -cr /Applications/MacDirStat.app`.

Build from source (only Command Line Tools required):

```bash
git clone https://github.com/aiwian0304-collab/MacDirStat.git
cd MacDirStat && ./build.sh && open MacDirStat.app
```

### ☕ Buy Me a Coffee

MacDirStat is 100% free and open source. If it helped you free up disk space, you can support development with a coffee (completely optional):

<a href="https://buymeacoffee.com/wianf1racing" target="_blank"><img src="https://img.shields.io/badge/%E2%98%95%20Buy%20Me%20a%20Coffee-wianf1racing-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=black" alt="Buy Me a Coffee" /></a>

👉 **https://buymeacoffee.com/wianf1racing**

### License

Released under the **[MIT License](LICENSE)** — free for personal and commercial use, open to modification and redistribution.
