import SwiftUI
import AppKit

/// 由于命令行工具链缺少 SwiftUI 宏插件（@State 宏），这里用轻量 ObservableObject 承载局部状态
final class HoverBox: ObservableObject {
    @Published var on = false
}

final class SelectionBox: ObservableObject {
    @Published var ids: Set<UUID> = []
}

// MARK: - 通用文件行

struct FileRow: View {
    @ObservedObject var model: AppModel
    let node: FileNode
    var total: Int64 = 1
    var showPath = true
    @StateObject private var hover = HoverBox()

    private var isSelected: Bool { model.selection?.id == node.id }

    private var percentText: String {
        guard total > 0, node.size > 0 else { return "—" }
        let p = Double(node.size) / Double(total) * 100
        if p < 0.01 { return "<0.01%" }
        return String(format: "%.2f%%", p)
    }

    var body: some View {
        HStack(spacing: 9) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: node.path))
                .resizable()
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(node.name.isEmpty ? node.path : node.name)
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .truncationMode(.middle)
                if showPath {
                    Text(abbreviatePath(node.path))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }
            Spacer(minLength: 8)
            Text(percentText)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .trailing)
            Text(formatBytes(node.size))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .frame(width: 88, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(rowBackground)
        .contentShape(Rectangle())
        .onTapGesture { model.select(node) }
        .onHover { hover.on = $0 }
        .contextMenu {
            Button(L.t("在 Finder 中显示", "Reveal in Finder")) { model.reveal(node) }
            if node.isDirectory && !node.children.isEmpty {
                Button(L.t("在树图中放大查看", "Zoom in Treemap")) { model.zoomInto(node) }
            }
            Button(L.t("复制路径", "Copy Path")) { model.copyPath(node) }
            Divider()
            Button(L.t("移到废纸篓…", "Move to Trash…")) { model.requestTrash([node]) }
                .disabled(!model.canTrash(node))
        }
    }

    private var rowBackground: Color {
        if isSelected { return Color.accentColor.opacity(0.20) }
        if hover.on { return Color.primary.opacity(0.05) }
        return Color.clear
    }
}

// MARK: - 最大文件

struct LargestFilesView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L.t("最大的文件", "Largest Files"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(L.t("按大小排序，显示前 \(model.topFiles.count) 个（共 \(formatCount(model.root?.fileCount ?? 0)) 个文件）· 点击查看详情，右键可移到废纸篓", "Top \(model.topFiles.count) by size (of \(formatCount(model.root?.fileCount ?? 0)) files) · Click to select, right-click for actions"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            Divider()
            if model.topFiles.isEmpty {
                emptyHint(L.t("没有文件", "No files"))
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(model.topFiles) { f in
                            FileRow(model: model, node: f, total: model.root?.size ?? 1, showPath: true)
                            Divider().opacity(0.35)
                        }
                    }
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 文件类型

struct FileTypesView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L.t("按文件类型", "By File Type"))
                        .font(.system(size: 13, weight: .semibold))
                    Text(L.t("点击任意类型可在矩形树图中高亮显示该类文件；再次点击取消。", "Click a category to highlight its files in the treemap; click again to clear."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 10)], spacing: 10) {
                    ForEach(model.typeStats) { stat in
                        TypeCard(model: model, stat: stat, total: model.root?.size ?? 1)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(L.t("按扩展名（前 \(min(model.extStats.count, 40)) 项）", "By Extension (Top \(min(model.extStats.count, 40)))"))
                        .font(.system(size: 13, weight: .semibold))
                    VStack(spacing: 0) {
                        ForEach(model.extStats.prefix(40)) { e in
                            ExtRow(stat: e, total: model.root?.size ?? 1)
                            Divider().opacity(0.35)
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.03)))
                }
            }
            .padding(16)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

struct TypeCard: View {
    @ObservedObject var model: AppModel
    let stat: TypeStat
    let total: Int64
    @StateObject private var hover = HoverBox()

    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(stat.size) / CGFloat(total)
    }

    private var active: Bool { model.categoryFilter == stat.category }

    var body: some View {
        Button {
            model.applyFilter(active ? nil : stat.category)
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 7) {
                    RoundedRectangle(cornerRadius: 3).fill(Color(nsColor: stat.category.color)).frame(width: 12, height: 12)
                    Image(systemName: stat.category.iconName).font(.system(size: 10)).foregroundStyle(.secondary).frame(width: 14)
                    Text(stat.category.displayName).font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(formatBytes(stat.size)).font(.system(size: 12, weight: .semibold, design: .monospaced))
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.primary.opacity(0.08))
                        Capsule().fill(Color(nsColor: stat.category.color)).frame(width: max(geo.size.width * min(max(fraction, 0), 1), 2))
                    }
                }
                .frame(height: 5)
                HStack {
                    Text(L.t("\(formatCount(stat.count)) 个文件", "\(formatCount(stat.count)) files"))
                    Spacer()
                    Text(String(format: "%.2f%%", fraction * 100))
                }
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .monospacedDigit()
            }
            .padding(11)
            .background(RoundedRectangle(cornerRadius: 10).fill(active ? Color.accentColor.opacity(0.14) : Color.primary.opacity(hover.on ? 0.075 : 0.045)))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? Color.accentColor : Color.clear, lineWidth: 1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hover.on = $0 }
        .help(L.t("点击在矩形树图中高亮「\(stat.category.displayName)」", "Click to highlight \"\(stat.category.displayName)\" in the treemap"))
    }
}

struct ExtRow: View {
    let stat: ExtensionStat
    let total: Int64

    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(stat.size) / CGFloat(total)
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 3).fill(Color(nsColor: stat.color)).frame(width: 13, height: 13)
                Text(stat.displayExt)
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .lineLimit(1)
            }
            .frame(width: 110, alignment: .leading)

            Text(formatCount(stat.count))
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(width: 82, alignment: .trailing)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.06))
                    Capsule().fill(Color(nsColor: stat.category.color).opacity(0.85)).frame(width: max(geo.size.width * min(max(fraction, 0), 1), 2))
                }
            }
            .frame(height: 6)

            Text(String(format: "%.2f%%", fraction * 100))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 58, alignment: .trailing)

            Text(formatBytes(stat.size))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .frame(width: 88, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }
}

// MARK: - 重复文件

struct DuplicatesView: View {
    @ObservedObject var model: AppModel
    @StateObject private var selection = SelectionBox()

    private var selectedNodes: [FileNode] {
        var out: [FileNode] = []
        for g in model.duplicates {
            for f in g.files where selection.ids.contains(f.id) { out.append(f) }
        }
        return out
    }

    private var selectedBytes: Int64 {
        selectedNodes.reduce(0) { $0 + $1.size }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            content
            if !model.duplicates.isEmpty && !model.isFindingDuplicates {
                Divider()
                footer
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .onReceive(model.$duplicates) { groups in
            var s = Set<UUID>()
            for g in groups { for f in g.files.dropFirst() { s.insert(f.id) } }
            selection.ids = s
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L.t("重复文件", "Duplicate Files"))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(L.t("按内容（SHA-256）比较，找出内容完全相同、浪费空间的文件副本。每组默认保留最早的一个。", "Compares file contents (SHA-256) to find identical copies wasting space. The oldest copy in each group is kept by default."))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
            if model.isFindingDuplicates {
                ProgressView(value: model.duplicateProgress)
                    .frame(width: 140)
                Text("\(model.duplicateScanned)/\(model.duplicateCandidates)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                Button(L.t("停止", "Stop")) { model.cancelDuplicateSearch() }
            } else {
                Button {
                    model.findDuplicates()
                } label: {
                    Label(model.duplicates.isEmpty ? L.t("开始查找重复文件", "Find Duplicates") : L.t("重新查找", "Search Again"), systemImage: "doc.on.doc")
                }
                .disabled(model.root == nil)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    @ViewBuilder private var content: some View {
        if model.root == nil {
            emptyHint(L.t("先扫描一个文件夹，再查找重复文件", "Scan a folder first, then find duplicates"))
        } else if model.isFindingDuplicates && model.duplicates.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                Text(L.t("正在比对文件内容…", "Comparing file contents…"))
                    .font(.system(size: 12, weight: .medium))
                Text(L.t("先按大小筛选候选文件，再计算 SHA-256。只读取文件，不会修改任何内容。", "Groups candidates by size, then computes SHA-256. Read-only; nothing is modified."))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.duplicates.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "checkmark.seal")
                    .font(.system(size: 34))
                    .foregroundStyle(.green)
                Text(L.t("还没有查找，或没有发现重复文件", "Not searched yet, or no duplicates found"))
                    .font(.system(size: 12.5, weight: .medium))
                Text(L.t("点击右上角「开始查找重复文件」，对 64 KB 以上的文件按大小分组并计算哈希。", "Click \"Find Duplicates\" above to group files ≥ 64 KB by size and compare hashes."))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 10) {
                    ForEach(model.duplicates) { group in
                        DuplicateGroupCard(group: group, selected: $selection.ids, model: model)
                    }
                }
                .padding(12)
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            let wasted = model.duplicates.reduce(0) { $0 + $1.wasted }
            Text(L.t("共 \(model.duplicates.count) 组重复 · 全部保留一份可释放 \(formatBytes(wasted))", "\(model.duplicates.count) groups · up to \(formatBytes(wasted)) reclaimable"))
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
            Text(L.t("已选 \(selectedNodes.count) 个副本，共 \(formatBytes(selectedBytes))", "\(selectedNodes.count) copies selected (\(formatBytes(selectedBytes)))"))
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
            Button(role: .destructive) {
                model.requestTrash(selectedNodes, title: L.t("移除所选重复副本？", "Remove Selected Duplicates?"), customMessage: L.t("将把所选的 \(selectedNodes.count) 个重复副本（共 \(formatBytes(selectedBytes))）移到废纸篓。\n\n每组中未被勾选的那份会保留。所有内容都会先进入废纸篓，可随时恢复。", "This will move \(selectedNodes.count) duplicate copies (\(formatBytes(selectedBytes))) to the Trash.\n\nUnchecked copies in each group will be kept. Everything goes to the Trash first and can be restored."))
            } label: {
                Label(L.t("移到废纸篓所选副本", "Move Selected to Trash"), systemImage: "trash")
                    .foregroundStyle(.red)
            }
            .disabled(selectedNodes.isEmpty)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

struct DuplicateGroupCard: View {
    let group: DuplicateGroup
    @Binding var selected: Set<UUID>
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "doc.on.doc.fill").font(.system(size: 11)).foregroundStyle(.tint)
                Text(L.t("\(group.files.count) 个相同文件 × \(formatBytes(group.size))", "\(group.files.count) identical files × \(formatBytes(group.size))"))
                    .font(.system(size: 11.5, weight: .semibold))
                Spacer()
                Text(L.t("可释放 \(formatBytes(group.wasted))", "Reclaimable: \(formatBytes(group.wasted))"))
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.orange)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            Divider().opacity(0.5)
            ForEach(Array(group.files.enumerated()), id: \.element.id) { idx, f in
                HStack(spacing: 8) {
                    Toggle("", isOn: Binding(
                        get: { selected.contains(f.id) },
                        set: { on in
                            if on { selected.insert(f.id) } else { selected.remove(f.id) }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.checkbox)
                    .help(selected.contains(f.id) ? L.t("将移到废纸篓", "Will be moved to Trash") : L.t("保留此文件", "Keep this file"))

                    Image(nsImage: NSWorkspace.shared.icon(forFile: f.path))
                        .resizable()
                        .frame(width: 18, height: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(f.name)
                                .font(.system(size: 11.5))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if !selected.contains(f.id) {
                                Text(L.t("保留", "Keep"))
                                    .font(.system(size: 9, weight: .semibold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Capsule().fill(Color.green.opacity(0.18)))
                                    .foregroundStyle(.green)
                            }
                        }
                        Text(abbreviatePath(f.path))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer(minLength: 6)
                    Button {
                        model.reveal(f)
                    } label: {
                        Image(systemName: "folder").font(.system(size: 11))
                    }
                    .buttonStyle(.borderless)
                    .help(L.t("在 Finder 中显示", "Reveal in Finder"))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(selected.contains(f.id) ? Color.red.opacity(0.06) : Color.clear)
                if idx < group.files.count - 1 { Divider().opacity(0.25) }
            }
        }
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.035)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.07), lineWidth: 0.5))
    }
}

// MARK: - 通用空状态

func emptyHint(_ text: String) -> some View {
    VStack(spacing: 8) {
        Image(systemName: "tray").font(.system(size: 30)).foregroundStyle(.tertiary)
        Text(text).font(.system(size: 12)).foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
}
