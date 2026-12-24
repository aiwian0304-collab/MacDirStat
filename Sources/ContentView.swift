import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            AppToolbarBar(model: model)
            Divider()
            if model.unreadableDirs > 0 && model.root != nil && !model.isScanning && !model.unreadableBannerDismissed {
                UnreadableBanner(model: model)
            }
            mainContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            StatusBar(model: model)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .sheet(isPresented: $model.showPermissionPrompt) {
            PermissionPromptView(model: model)
        }
        .alert(item: $model.trashRequest) { req in
            Alert(
                title: Text(req.title),
                message: Text(req.message),
                primaryButton: .destructive(Text(L.t("移到废纸篓", "Move to Trash"))) { model.confirmTrash(req) },
                secondaryButton: .cancel(Text(L.t("取消", "Cancel")))
            )
        }
        .overlay(alignment: .bottom) { toastView }
        .onDrop(of: [UTType.fileURL], isTargeted: nil) { providers in
            handleDrop(providers)
        }
        .onAppear {
            model.handleLaunchArguments()
        }
    }

    @ViewBuilder private var mainContent: some View {
        if model.isScanning {
            ScanningView(model: model)
        } else if model.root == nil {
            if model.viewMode == .cleanup {
                CleanupView(model: model)
            } else {
                WelcomeView(model: model)
            }
        } else if !model.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            VStack(spacing: 0) {
                TopBar(model: model)
                Divider()
                SearchResultsView(model: model)
            }
        } else {
            switch model.viewMode {
            case .treemap:
                ClassicOverviewView(model: model)
            case .largest, .types, .duplicates, .cleanup:
                VStack(spacing: 0) {
                    TopBar(model: model)
                    Divider()
                    Group {
                        switch model.viewMode {
                        case .largest: LargestFilesView(model: model)
                        case .types: FileTypesView(model: model)
                        case .duplicates: DuplicatesView(model: model)
                        case .cleanup: CleanupView(model: model)
                        default: EmptyView()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
    }

    @ViewBuilder private var toastView: some View {
        if let t = model.toast {
            HStack(spacing: 8) {
                Image(systemName: t.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(t.isError ? .orange : .green)
                Text(t.text)
                    .font(.system(size: 12))
                    .lineLimit(3)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 3)
            .padding(.bottom, 44)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .animation(.easeOut(duration: 0.2), value: t.id)
        }
    }

    private func handleDrop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.canLoadObject(ofClass: URL.self) }) else { return false }
        _ = provider.loadObject(ofClass: URL.self) { url, _ in
            guard let url else { return }
            DispatchQueue.main.async {
                model.startScan(url: url)
            }
        }
        return true
    }
}

// MARK: - 顶部栏

struct TopBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            if let root = model.root {
                HStack(spacing: 6) {
                    Image(systemName: "folder.fill").foregroundStyle(.tint)
                    Text(abbreviatePath(root.path))
                        .font(.system(size: 12.5, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("· \(formatBytes(root.size))")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 12)
            if let cat = model.categoryFilter {
                Button { model.applyFilter(nil) } label: {
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 2).fill(Color(nsColor: cat.color)).frame(width: 11, height: 11)
                        Text(L.t("高亮：", "Highlight: ") + cat.displayName).font(.system(size: 11.5, weight: .semibold))
                        Image(systemName: "xmark.circle.fill")
                    }
                }
                .buttonStyle(.plain)
            }
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField(L.t("搜索文件或文件夹…", "Search files or folders…"), text: $model.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5))
                    .frame(width: 210)
                if !model.searchText.isEmpty {
                    Button { model.searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(nsColor: .separatorColor), lineWidth: 1))
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - 底部状态栏

struct StatusBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            if let h = model.hovered, model.root != nil, !model.isScanning {
                Circle().fill(Color(nsColor: h.isDirectory ? .systemBlue : (model.extColors[h.ext] ?? .systemGray)))
                    .frame(width: 10, height: 10)
                Text(h.name.isEmpty ? h.path : h.name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                Text(formatBytes(h.size))
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.primary)
                Text(abbreviatePath(h.path))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else if let sel = model.selection {
                Image(nsImage: NSWorkspace.shared.icon(forFile: sel.path))
                    .resizable()
                    .frame(width: 16, height: 16)
                Text(sel.name.isEmpty ? sel.path : sel.name)
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .frame(maxWidth: 230, alignment: .leading)
                Text(abbreviatePath(sel.path))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(maxWidth: 330, alignment: .leading)
                Text(formatBytes(sel.size))
                    .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                    .fixedSize()
                Spacer(minLength: 8)
                StatusPillButton(title: L.t("在 Finder 中显示", "Reveal in Finder"), bg: Color.accentColor, fg: .white) {
                    model.reveal(sel)
                }
                if sel.isDirectory && !sel.children.isEmpty && sel.id != model.zoomNode?.id {
                    StatusPillButton(title: L.t("放大查看", "Zoom In"), bg: Color.primary.opacity(0.13), fg: Color.primary) {
                        model.zoomInto(sel)
                    }
                }
                StatusPillButton(
                    title: L.t("移到废纸篓…", "Move to Trash…"),
                    bg: model.canTrash(sel) ? Color.red : Color.primary.opacity(0.10),
                    fg: model.canTrash(sel) ? Color.white : Color.secondary
                ) {
                    if model.canTrash(sel) { model.requestTrash([sel]) }
                }
            } else if let root = model.root, !model.isScanning {
                Text(L.t("\(formatCount(root.fileCount)) 个文件 · \(formatCount(root.dirCount)) 个文件夹 · 共 \(formatBytes(root.size))", "\(formatCount(root.fileCount)) files · \(formatCount(root.dirCount)) folders · \(formatBytes(root.size)) total"))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                Text(L.t("用时 \(String(format: "%.1f", model.scanDuration)) 秒", "Scanned in \(String(format: "%.1f", model.scanDuration))s"))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                if model.unreadableDirs > 0 {
                    Label(L.t("\(model.unreadableDirs) 个目录无权限", "\(model.unreadableDirs) folders unreadable"), systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.orange)
                        .help(L.t("在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中勾选 MacDirStat 后重新扫描可统计更完整。", "Enable Full Disk Access for MacDirStat in System Settings → Privacy & Security, then rescan for complete results."))
                }
                Spacer()
                if let vol = model.volumes.first {
                    Text(L.t("\(vol.name)：剩余 \(formatBytes(vol.free)) / 共 \(formatBytes(vol.total))", "\(vol.name): \(formatBytes(vol.free)) free / \(formatBytes(vol.total))"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(L.t("就绪 · 选择文件夹或磁盘开始分析", "Ready · Choose a folder or disk to analyze")).font(.system(size: 12)).foregroundStyle(.secondary)
                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct StatusPillButton: View {
    let title: String
    let bg: Color
    let fg: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(fg)
                .padding(.horizontal, 11)
                .frame(height: 25)
                .background(RoundedRectangle(cornerRadius: 6).fill(bg))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 欢迎页

struct WelcomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Spacer(minLength: 30)
                Image(systemName: "square.grid.3x3.square")
                    .font(.system(size: 54, weight: .light))
                    .foregroundStyle(.tint)
                VStack(spacing: 6) {
                    Text(L.t("看清磁盘空间都被谁占了", "See Where Your Disk Space Goes"))
                        .font(.system(size: 22, weight: .bold))
                    Text(L.t("选择任意文件夹或磁盘，生成 WinDirStat 风格的矩形树图、最大文件与文件类型统计，并安全清理缓存", "Analyze any folder or disk with a WinDirStat-style treemap, largest files, type breakdown, and safe cleanup"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 460)
                }

                Button {
                    model.pickFolder()
                } label: {
                    Label(L.t("选择文件夹开始分析…", "Choose Folder to Analyze…"), systemImage: "folder.badge.plus")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("或者直接扫描常用位置", "Or scan a common location"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                        ForEach(model.quickLocations) { loc in
                            Button {
                                model.startScan(url: URL(fileURLWithPath: loc.path))
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: loc.icon).frame(width: 16).foregroundStyle(.tint)
                                    Text(loc.displayName).font(.system(size: 12)).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
                            }
                            .buttonStyle(.plain)
                            .disabled(!FileManager.default.fileExists(atPath: loc.path))
                        }
                    }
                    .frame(maxWidth: 560)
                }

                HStack(spacing: 14) {
                    Label(L.t("全程只读分析", "Read-only scan"), systemImage: "lock.shield")
                    Label(L.t("删除只进废纸篓", "Trash-only delete"), systemImage: "trash")
                    Label(L.t("数据绝不上传", "No data uploaded"), systemImage: "icloud.slash")
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.top, 4)

                Text(L.t("提示：可以把文件夹直接拖进窗口开始扫描。系统受保护目录若显示无法访问，请在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中勾选 MacDirStat。", "Tip: Drag any folder into the window to scan. For protected system folders, enable Full Disk Access for MacDirStat in System Settings → Privacy & Security."))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 520)
                Spacer(minLength: 20)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 扫描中

struct ScanningView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            Text(L.t("正在扫描…", "Scanning…"))
                .font(.system(size: 16, weight: .semibold))
            Text(abbreviatePath(model.progress.currentPath))
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 520)

            HStack(spacing: 22) {
                statBlock(L.t("文件", "Files"), formatCount(model.progress.files))
                statBlock(L.t("文件夹", "Folders"), formatCount(model.progress.dirs))
                statBlock(L.t("已统计", "Size"), formatBytes(model.progress.bytes))
                if model.progress.errors > 0 {
                    statBlock(L.t("无法访问", "Unreadable"), formatCount(model.progress.errors))
                }
            }
            .padding(.top, 4)

            Button {
                model.cancelScan()
            } label: {
                Label(L.t("停止扫描", "Stop Scan"), systemImage: "stop.fill")
            }
            .controlSize(.large)
            .padding(.top, 6)

            Text(L.t("扫描过程只读取文件名与大小，不会修改、移动或删除任何文件。", "Scanning only reads names and sizes. Nothing is modified, moved, or deleted."))
                .font(.system(size: 11))
                .foregroundStyle(.tertiary)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func statBlock(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 15, weight: .semibold, design: .monospaced))
            Text(title).font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
        .frame(minWidth: 78)
    }
}

// MARK: - 搜索结果

struct SearchResultsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L.t("搜索“\(model.searchText)”", "Search: \"\(model.searchText)\""))
                    .font(.system(size: 12, weight: .semibold))
                Text(L.t("找到 \(formatCount(model.searchResults.count)) 项\(model.searchResults.count >= 500 ? "（仅显示最大的 500 项）" : "")", "\(formatCount(model.searchResults.count)) results\(model.searchResults.count >= 500 ? " (top 500 largest)" : "")"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            Divider()
            if model.searchResults.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass").font(.system(size: 30)).foregroundStyle(.tertiary)
                    Text(L.t("没有找到匹配的文件或文件夹", "No matching files or folders")).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.searchResults) { node in
                            FileRow(model: model, node: node, total: model.root?.size ?? 1, showPath: true)
                            Divider().opacity(0.4)
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}


// MARK: - 自定义独立工具栏（不依赖原生居中 ToolbarItem，杜绝标题与按钮穿模/截断）

struct AppToolbarBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Button {
                    model.pickFolder()
                } label: {
                    Label(L.t("选择文件夹", "Choose Folder"), systemImage: "folder.badge.plus")
                        .fontWeight(.semibold)
                        .fixedSize()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .help(L.t("选择任意文件夹或磁盘进行只读分析（⌘O）", "Choose a folder or disk to analyze (read-only, ⌘O)"))

                Menu {
                    Section(L.t("常用位置", "Quick Locations")) {
                        ForEach(model.quickLocations) { loc in
                            Button {
                                model.startScan(url: URL(fileURLWithPath: loc.path))
                            } label: {
                                Label(loc.displayName, systemImage: loc.icon)
                            }
                            .disabled(!FileManager.default.fileExists(atPath: loc.path))
                        }
                    }
                    if !model.volumes.isEmpty {
                        Section(L.t("磁盘", "Disks")) {
                            ForEach(model.volumes) { vol in
                                Button {
                                    model.startScan(url: URL(fileURLWithPath: vol.path))
                                } label: {
                                    Label(L.t("\(vol.name)（剩余 \(formatBytes(vol.free))）", "\(vol.name) (\(formatBytes(vol.free)) free)"), systemImage: vol.isInternal ? "internaldrive" : "externaldrive")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "internaldrive")
                        Text(L.t("扫描位置", "Scan Location"))
                    }
                    .fixedSize()
                }
                .menuStyle(.borderedButton)
                .controlSize(.large)
                .fixedSize()
                .help(L.t("快速扫描常用目录或整块磁盘", "Quickly scan common folders or an entire disk"))

                if model.isScanning {
                    Button {
                        model.cancelScan()
                    } label: {
                        Label(L.t("停止", "Stop"), systemImage: "stop.fill").fixedSize()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                } else {
                    Button {
                        model.rescan()
                    } label: {
                        Label(L.t("重新扫描", "Rescan"), systemImage: "arrow.clockwise").fixedSize()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(model.root == nil)
                    .help(L.t("重新扫描当前文件夹（⌘R）", "Rescan current folder (⌘R)"))
                }
            }
            .fixedSize()

            Spacer(minLength: 6)

            Picker("", selection: $model.viewMode) {
                ForEach(ViewMode.allCases) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 370)
            .id(model.language)
            .help(L.t("切换视图：矩形树图 / 最大文件 / 文件类型 / 重复文件 / 清理建议（⌘1–⌘5）", "Switch view: Treemap / Largest Files / File Types / Duplicates / Cleanup (⌘1–⌘5)"))

            Spacer(minLength: 6)

            HStack(spacing: 8) {
                Menu {
                    Button(L.t("查找重复文件", "Find Duplicates")) {
                        model.viewMode = .duplicates
                        model.findDuplicates()
                    }
                    .disabled(model.root == nil || model.isFindingDuplicates)
                    Button(L.t("统计可清理缓存", "Scan Cleanable Caches")) {
                        model.viewMode = .cleanup
                        model.scanCleanup()
                    }
                    Divider()
                    Button(L.t("在树图中放大上一级", "Zoom Out in Treemap")) { model.zoomOut() }
                        .disabled(model.zoomNode?.id == model.root?.id || model.root == nil)
                    Button(L.t("展开目录到第 3 层", "Expand Tree to Level 3")) { model.expandToDepth(2) }
                        .disabled(model.root == nil)
                    Button(L.t("收起全部目录", "Collapse All Folders")) {
                        if let r = model.root { model.expandedIDs = [r.id] }
                    }
                    .disabled(model.root == nil)
                    Divider()
                    Button(L.t("打开完全磁盘访问权限设置…", "Open Full Disk Access Settings…")) {
                        model.openFullDiskAccessSettings()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                        Text(L.t("工具", "Tools"))
                    }
                    .fixedSize()
                }
                .menuStyle(.borderedButton)
                .controlSize(.large)
                .fixedSize()
                .help(L.t("更多工具", "More tools"))

                Button {
                    model.openSettings()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "gearshape")
                        Text(L.t("设置", "Settings"))
                    }
                    .fixedSize()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .fixedSize()
                .help(L.t("打开设置（语言切换：中文 / English，快捷键 ⌘,）", "Open Settings (switch language: English / 中文, ⌘,)"))
            }
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .frame(height: 50)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - 扫描后权限不足提示横幅

struct UnreadableBanner: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("\(model.unreadableDirs) 个文件夹因权限限制未能读取（部分大小可能显示为 0）",
                         "\(model.unreadableDirs) folders could not be read due to permissions (some sizes may show as 0)"))
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(L.t("为 MacDirStat 开启「完全磁盘访问权限」，再点击重新扫描即可统计全部文件。",
                         "Enable Full Disk Access for MacDirStat, then click Rescan to include everything."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 10)
            Button(L.t("打开权限设置", "Open Permission Settings")) {
                model.openFullDiskAccessSettings()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.regular)
            Button(L.t("重新扫描", "Rescan")) {
                model.rescan()
            }
            .buttonStyle(.bordered)
            .controlSize(.regular)
            Button {
                model.unreadableBannerDismissed = true
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(L.t("本次隐藏提示", "Dismiss for now"))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(Color.orange.opacity(0.13))
        .overlay(alignment: .bottom) { Rectangle().fill(Color.orange.opacity(0.35)).frame(height: 1) }
    }
}

// MARK: - 扫描前权限引导弹窗

struct PermissionPromptView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("开启完全磁盘访问权限以获得完整结果", "Enable Full Disk Access for Complete Results"))
                        .font(.system(size: 16, weight: .bold))
                    Text(L.t("否则 macOS 会拦截部分受保护目录，导致扫描不全、大小显示为 0。", "Without it, macOS blocks protected folders, causing incomplete scans or 0 B sizes."))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 9) {
                stepRow(1, L.t("点击下方「打开权限设置」按钮。", "Click “Open Permission Settings” below."))
                stepRow(2, L.t("在「完全磁盘访问权限」列表中找到 MacDirStat 并打开开关（若列表里没有，点左下角「+」把 MacDirStat.app 添加进去）。", "Find MacDirStat in the Full Disk Access list and toggle it on (click “+” to add MacDirStat.app if missing)."))
                stepRow(3, L.t("回到本软件，点击「重新扫描」（或在首次弹窗中点「继续扫描」）。", "Return to MacDirStat and click “Rescan” (or click “Continue Scan” on the first prompt)."))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

            Text(L.t("提示：开启权限属于 macOS 系统级授权，必须由你在系统设置里亲自打开开关，软件不会自动修改任何系统权限。",
                     "Note: Full Disk Access is a macOS system permission and must be toggled on by you in System Settings."))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button(L.t("暂不设置，继续扫描", "Continue Scan")) {
                    model.continuePendingScan()
                }
                .buttonStyle(.bordered)
                Spacer()
                Button {
                    model.openFullDiskAccessSettings()
                } label: {
                    Label(L.t("打开权限设置", "Open Permission Settings"), systemImage: "gear")
                        .fontWeight(.semibold)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(22)
        .frame(width: 560)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func stepRow(_ num: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(num)")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.accentColor))
            Text(text)
                .font(.system(size: 12.5))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
