import SwiftUI
import AppKit

struct SidebarView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if model.isScanning {
                    scanningCard
                } else if let root = model.root {
                    summaryCard(root)
                } else {
                    introCard
                }

                quickLocationsSection
                volumesSection
                cleanupSection

                Text("所有分析都在本机完成，不会上传任何数据。删除操作只会把项目移到废纸篓，可随时恢复。")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 4)
            }
            .padding(12)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    // MARK: 扫描概览

    private var introCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("尚未扫描", systemImage: "internaldrive")
                .font(.system(size: 12, weight: .semibold))
            Text("从下方选择一个位置，或点击工具栏「选择文件夹」。")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                model.pickFolder()
            } label: {
                Label("选择文件夹…", systemImage: "folder.badge.plus")
                    .font(.system(size: 11.5, weight: .medium))
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.regular)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
    }

    private var scanningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("正在扫描…").font(.system(size: 12, weight: .semibold))
            }
            Text(abbreviatePath(model.progress.currentPath))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
            HStack {
                Text("\(formatCount(model.progress.files)) 个文件").font(.system(size: 10.5)).foregroundStyle(.secondary)
                Spacer()
                Text(formatBytes(model.progress.bytes)).font(.system(size: 10.5, weight: .medium)).monospacedDigit()
            }
            Button("停止") { model.cancelScan() }
                .controlSize(.small)
                .frame(maxWidth: .infinity)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
    }

    private func summaryCard(_ root: FileNode) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "folder.fill").foregroundStyle(.tint)
                Text(root.name.isEmpty ? root.path : root.name)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
                Button {
                    model.rescan()
                } label: {
                    Image(systemName: "arrow.clockwise").font(.system(size: 11))
                }
                .buttonStyle(.plain)
                .help("重新扫描")
            }
            Text(formatBytes(root.size))
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .monospacedDigit()
            HStack(spacing: 10) {
                Label("\(formatCount(root.fileCount)) 文件", systemImage: "doc.on.doc")
                Label("\(formatCount(root.dirCount)) 文件夹", systemImage: "folder")
            }
            .font(.system(size: 10.5))
            .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Label(String(format: "用时 %.1f 秒", model.scanDuration), systemImage: "clock")
                if model.unreadableDirs > 0 {
                    Label("\(model.unreadableDirs) 个目录无权限", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help("在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中勾选 MacDirStat 后重新扫描可统计更完整。")
                }
            }
            .font(.system(size: 10.5))
            .foregroundStyle(.secondary)
            Text(abbreviatePath(root.path))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.045)))
    }

    // MARK: 快速扫描位置

    private var quickLocationsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionHeader("快速扫描")
            ForEach(model.quickLocations) { loc in
                let exists = FileManager.default.fileExists(atPath: loc.path)
                let isCurrent = model.root?.path == loc.path
                Button {
                    model.startScan(url: URL(fileURLWithPath: loc.path))
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: loc.icon)
                            .font(.system(size: 11))
                            .frame(width: 16)
                            .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                        Text(loc.name)
                            .font(.system(size: 12, weight: isCurrent ? .semibold : .regular))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 5)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 6).fill(isCurrent ? Color.accentColor.opacity(0.14) : Color.clear))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!exists || model.isScanning)
                .opacity(exists ? 1 : 0.4)
                .help(loc.path)
            }
        }
    }

    // MARK: 磁盘卷

    private var volumesSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("磁盘卷")
            if model.volumes.isEmpty {
                Text("未检测到磁盘卷").font(.system(size: 11)).foregroundStyle(.tertiary)
            }
            ForEach(model.volumes) { vol in
                VolumeRow(volume: vol, isCurrent: model.root?.path == vol.path) {
                    model.startScan(url: URL(fileURLWithPath: vol.path))
                }
                .disabled(model.isScanning)
            }
        }
    }

    // MARK: 快速清理

    private var cleanupSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                sectionHeader("快速清理")
                Spacer()
                Button {
                    model.scanCleanup()
                } label: {
                    if model.isScanningCleanup {
                        ProgressView().controlSize(.mini)
                    } else {
                        Text("计算大小").font(.system(size: 10.5))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tint)
                .disabled(model.isScanningCleanup)
                .help("统计各缓存目录占用的大小（只读）")
            }
            ForEach(model.cleanupItems) { item in
                CleanupRow(model: model, item: item, compact: true)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.horizontal, 4)
    }
}

// MARK: - 磁盘卷行

struct VolumeRow: View {
    let volume: VolumeInfo
    let isCurrent: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Image(systemName: volume.isInternal ? "internaldrive.fill" : "externaldrive.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(isCurrent ? Color.accentColor : Color.secondary)
                    Text(volume.name)
                        .font(.system(size: 12, weight: isCurrent ? .semibold : .regular))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(formatBytes(volume.free) + " 可用")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                GeometryReader { geo in
                    let frac = volume.total > 0 ? CGFloat(volume.used) / CGFloat(volume.total) : 0
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.10))
                        Capsule()
                            .fill(frac > 0.9 ? Color.red : (frac > 0.75 ? Color.orange : Color.accentColor))
                            .frame(width: max(geo.size.width * min(max(frac, 0), 1), frac > 0 ? 3 : 0))
                    }
                }
                .frame(height: 5)
                Text("已用 \(formatBytes(volume.used)) / 共 \(formatBytes(volume.total))")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8).fill(isCurrent ? Color.accentColor.opacity(0.14) : Color.primary.opacity(0.035)))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("点击扫描「\(volume.name)」（\(volume.path)）")
    }
}

// MARK: - 清理建议行（侧栏紧凑版 / 完整版共用）

struct CleanupRow: View {
    @ObservedObject var model: AppModel
    let item: CleanupItem
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 7) {
                Image(systemName: item.icon)
                    .font(.system(size: 11))
                    .frame(width: 16)
                    .foregroundStyle(.tint)
                Text(item.displayTitle)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if item.scanning {
                    ProgressView().controlSize(.mini)
                } else if let s = item.size {
                    Text(formatBytes(s))
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundStyle(s > 0 ? Color.primary : Color.secondary)
                } else if !item.exists {
                    Text(L.t("无权限或不存在", "Unavailable")).font(.system(size: 10)).foregroundStyle(.tertiary)
                } else {
                    Button(L.t("查看大小", "Check Size")) { model.scanCleanup() }
                        .buttonStyle(.plain)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.tint)
                        .disabled(model.isScanningCleanup)
                }
            }
            if !compact {
                Text(item.displayDetail)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(abbreviatePath(item.path))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            if item.size != nil || !compact {
                HStack(spacing: 8) {
                    Button {
                        model.startScan(url: URL(fileURLWithPath: item.path))
                    } label: {
                        Label(L.t("分析", "Analyze"), systemImage: "chart.bar.xaxis")
                    }
                    .controlSize(.small)
                    .disabled(!FileManager.default.fileExists(atPath: item.path) || model.isScanning)
                    .help(L.t("在矩形树图中分析这个目录", "Analyze this folder in the treemap"))

                    if item.canTrash {
                        Button(role: .destructive) {
                            model.requestCleanupTrash(item)
                        } label: {
                            Label(L.t("清空到废纸篓", "Move to Trash"), systemImage: "trash")
                                .foregroundStyle(.red)
                        }
                        .controlSize(.small)
                        .disabled(item.size == nil || (item.size ?? 0) == 0)
                        .help(L.t("把该目录里的内容移到废纸篓（可恢复）", "Move contents of this folder to Trash (recoverable)"))
                    }

                    Button {
                        model.openInFinder(item.path)
                    } label: {
                        Label(L.t("打开", "Open"), systemImage: "folder")
                    }
                    .controlSize(.small)
                    .help("在 Finder 中打开")
                }
            }
        }
        .padding(compact ? 7 : 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: compact ? 8 : 12).fill(Color.primary.opacity(0.035)))
    }
}
