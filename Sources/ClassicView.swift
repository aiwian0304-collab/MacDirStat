import SwiftUI
import AppKit

// MARK: - 经典 WinDirStat 三栏总览：左上目录树 + 右上颜色图例 + 下方大矩形树图

struct ClassicOverviewView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            BreadcrumbBar(model: model)
            Divider()
            VSplitView {
                HSplitView {
                    DirectoryTreePane(model: model)
                        .frame(minWidth: 440, idealWidth: 720, maxWidth: .infinity, maxHeight: .infinity)

                    ExtensionListPane(model: model)
                        .frame(minWidth: 310, idealWidth: 440, maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(minHeight: 200, idealHeight: 410, maxHeight: .infinity)

                VStack(spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "square.grid.3x3.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.tint)
                        Text(L.t("矩形树图", "Treemap"))
                            .font(.system(size: 12, weight: .semibold))
                        if let z = model.zoomNode {
                            Text("·  \(z.name.isEmpty ? z.path : z.name)  (\(formatBytes(z.size)))")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if model.extensionFilter != nil || model.categoryFilter != nil {
                            Button {
                                model.extensionFilter = nil
                                model.applyFilter(nil)
                            } label: {
                                Label(L.t("清除高亮筛选", "Clear Highlight"), systemImage: "xmark.circle.fill")
                                    .font(.system(size: 11.5, weight: .medium))
                            }
                            .buttonStyle(.borderless)
                        }
                        Text(L.t("悬停看详情 · 单击选中 · 双击文件夹放大", "Hover for details · Click to select · Double-click folder to zoom"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Color(nsColor: .windowBackgroundColor))
                    Divider()
                    TreemapView(model: model)
                }
                .frame(minHeight: 240, idealHeight: 440, maxHeight: .infinity)
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}

// MARK: - 面包屑导航条

struct BreadcrumbBar: View {
    @ObservedObject var model: AppModel

    private var breadcrumbs: [FileNode] {
        var arr: [FileNode] = []
        var cur = model.zoomNode
        while let c = cur {
            arr.append(c)
            if c.id == model.root?.id { break }
            cur = c.parent
        }
        return arr.reversed()
    }

    var body: some View {
        HStack(spacing: 8) {
            if model.zoomNode?.id != model.root?.id {
                Button {
                    model.zoomOut()
                } label: {
                    Label(L.t("上一级", "Up One Level"), systemImage: "arrow.up.left")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .controlSize(.small)
                .help(L.t("返回上一级文件夹", "Go up one folder"))
            }

            Image(systemName: "internaldrive.fill")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(Array(breadcrumbs.enumerated()), id: \.element.id) { idx, node in
                        if idx > 0 {
                            Text("›")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                        let isCurrent = node.id == model.zoomNode?.id
                        Button {
                            model.setZoom(node)
                        } label: {
                            Text(node.name.isEmpty ? "/" : node.name)
                                .font(.system(size: 12.5, weight: isCurrent ? .bold : .medium))
                                .foregroundStyle(isCurrent ? Color.primary : Color.accentColor)
                                .lineLimit(1)
                        }
                        .buttonStyle(.plain)
                        .help(L.t("在树图中查看：\(node.path)", "View in treemap: \(node.path)"))
                    }
                }
            }

            Spacer(minLength: 8)

            if let cat = model.categoryFilter {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 2).fill(Color(nsColor: cat.color)).frame(width: 11, height: 11)
                    Text(L.t("高亮类型：", "Highlight: ") + cat.displayName).font(.system(size: 11.5, weight: .semibold))
                    Button { model.applyFilter(nil) } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            }

            if let ext = model.extensionFilter {
                HStack(spacing: 5) {
                    Circle().fill(Color(nsColor: model.extColors[ext] ?? .systemBlue)).frame(width: 10, height: 10)
                    Text(L.t("高亮：", "Highlight: ") + (ext == "无扩展名" ? L.t("无扩展名", "No ext.") : "." + ext)).font(.system(size: 11.5, weight: .semibold))
                    Button { model.extensionFilter = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.accentColor.opacity(0.14)))
            }

            TextField(L.t("搜索文件名…", "Search names…"), text: $model.searchText)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .frame(width: 180)
        }
        .padding(.horizontal, 12)
        .frame(height: 38)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

// MARK: - 左上：目录树表格（名称 / 大小 / 占比色条 / 文件数）

private struct FlatTreeRow: Identifiable {
    let node: FileNode
    let depth: Int
    let parentSize: Int64
    var id: UUID { node.id }
}

struct DirectoryTreePane: View {
    @ObservedObject var model: AppModel

    private func sortedChildren(_ n: FileNode) -> [FileNode] {
        switch model.treeSort {
        case .size: return n.children.sorted { $0.size > $1.size }
        case .name: return n.children.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .files: return n.children.sorted { $0.fileCount > $1.fileCount }
        }
    }

    private var visibleRows: [FlatTreeRow] {
        guard let root = model.root else { return [] }
        var out: [FlatTreeRow] = []
        out.reserveCapacity(512)
        func walk(_ n: FileNode, _ depth: Int, _ parentSize: Int64) {
            if out.count >= 8000 { return }
            out.append(FlatTreeRow(node: n, depth: depth, parentSize: parentSize))
            if model.expandedIDs.contains(n.id) {
                for c in sortedChildren(n) {
                    walk(c, depth + 1, n.size)
                    if out.count >= 8000 { break }
                }
            }
        }
        walk(root, 0, root.size)
        return out
    }

    var body: some View {
        VStack(spacing: 0) {
            // 面板标题栏
            HStack(spacing: 8) {
                Image(systemName: "folder.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.tint)
                Text(L.t("目录列表", "Directory List"))
                    .font(.system(size: 12.5, weight: .bold))
                if let r = model.root {
                    Text(L.t("(", "(") + formatCount(r.fileCount) + L.t(" 个文件)", " files)"))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Button(L.t("展开前 2 层", "Expand Top 2 Levels")) { model.expandToDepth(1) }
                    Button(L.t("展开前 3 层", "Expand Top 3 Levels")) { model.expandToDepth(2) }
                    Button(L.t("全部展开（最多显示 8000 行）", "Expand All (up to 8000 rows)")) { model.expandToDepth(60) }
                    Divider()
                    Button(L.t("全部收起", "Collapse All")) {
                        if let r = model.root { model.expandedIDs = [r.id] }
                    }
                } label: {
                    Label(L.t("展开/收起", "Expand/Collapse"), systemImage: "arrow.up.and.down.text.horizontal")
                        .font(.system(size: 11))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(Color(nsColor: .controlBackgroundColor))

            // 列头
            HStack(spacing: 0) {
                headerButton(L.t("名称", "Name"), key: .name, align: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 10)
                headerButton(L.t("大小", "Size"), key: .size, align: .trailing)
                    .frame(width: 88, alignment: .trailing)
                Text(L.t("占比（相对父级）", "% of Parent"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 118, alignment: .center)
                headerButton(L.t("文件数", "Files"), key: .files, align: .trailing)
                    .frame(width: 68, alignment: .trailing)
                    .padding(.trailing, 10)
            }
            .frame(height: 25)
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .bottom) { Divider() }

            // 树内容
            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    LazyVStack(spacing: 0) {
                        ForEach(visibleRows) { row in
                            DirectoryTreeRow(
                                model: model,
                                node: row.node,
                                depth: row.depth,
                                parentSize: row.parentSize,
                                isExpanded: model.expandedIDs.contains(row.node.id)
                            )
                            .id(row.node.id)
                        }
                    }
                }
                .background(Color(nsColor: .textBackgroundColor))
                .onChange(of: model.selection?.id) {
                    if let id = model.selection?.id {
                        DispatchQueue.main.async {
                            proxy.scrollTo(id, anchor: nil)
                        }
                    }
                }
            }
        }
    }

    private func headerButton(_ title: String, key: TreeSortKey, align: Alignment) -> some View {
        Button {
            model.treeSort = key
        } label: {
            HStack(spacing: 3) {
                if align == .trailing { Spacer(minLength: 0) }
                Text(title).font(.system(size: 11, weight: .semibold))
                if model.treeSort == key {
                    Image(systemName: "arrow.down")
                        .font(.system(size: 8, weight: .bold))
                }
                if align == .leading { Spacer(minLength: 0) }
            }
            .foregroundStyle(.secondary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(L.t("点击排序", "Click to sort"))
    }
}

private struct DirectoryTreeRow: View {
    @ObservedObject var model: AppModel
    let node: FileNode
    let depth: Int
    let parentSize: Int64
    let isExpanded: Bool

    @StateObject private var hover = HoverBox()

    private var isSelected: Bool { model.selection?.id == node.id }
    private var fraction: CGFloat {
        guard parentSize > 0 else { return 0 }
        return min(max(CGFloat(Double(node.size) / Double(parentSize)), 0), 1)
    }

    private var pctText: String {
        guard parentSize > 0 else { return "100%" }
        let p = Double(node.size) / Double(parentSize) * 100
        if p >= 99.995 { return "100%" }
        if p < 0.01 { return "<0.01%" }
        return String(format: "%.2f%%", p)
    }

    private var fg: Color { isSelected ? .white : .primary }
    private var subFg: Color { isSelected ? Color(white: 0.92) : Color(nsColor: .labelColor) }

    var body: some View {
        HStack(spacing: 0) {
            // 缩进 + 展开三角 + 图标 + 名称
            HStack(spacing: 3) {
                Spacer().frame(width: CGFloat(min(depth, 24)) * 15)
                if node.isDirectory && !node.children.isEmpty {
                    Button {
                        model.toggleExpanded(node)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(subFg)
                            .frame(width: 14, height: 18)
                            .rotationEffect(.degrees(isExpanded ? 90 : 0))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer().frame(width: 14)
                }
                Image(nsImage: NSWorkspace.shared.icon(forFile: node.path))
                    .resizable()
                    .frame(width: 16, height: 16)
                    .padding(.horizontal, 2)
                Text(node.name.isEmpty ? node.path : node.name)
                    .font(.system(size: 12.5, weight: node.isDirectory ? .semibold : .regular))
                    .foregroundStyle(fg)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 6)

            Text(formatBytes(node.size))
                .font(.system(size: 12, weight: node.isDirectory ? .semibold : .regular, design: .monospaced))
                .foregroundStyle(fg)
                .frame(width: 88, alignment: .trailing)

            // 占比色条 + 百分比
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(isSelected ? Color.black.opacity(0.22) : Color.blue.opacity(0.09))
                RoundedRectangle(cornerRadius: 3)
                    .fill(isSelected ? Color.black.opacity(0.30) : Color(red: 0.22, green: 0.56, blue: 0.96).opacity(0.34))
                    .frame(width: max(106 * fraction, fraction > 0 ? 3 : 0))
            }
            .frame(width: 106, height: 17)
            .overlay(
                Text(pctText)
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(fg)
            )
            .frame(width: 118, alignment: .center)

            Text(node.isDirectory ? formatCount(node.fileCount) : "")
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(fg)
                .frame(width: 58, alignment: .trailing)
                .padding(.trailing, 10)
        }
        .frame(height: 25)
        .background(rowBg)
        .overlay(alignment: .bottom) {
            Rectangle().fill(isSelected ? Color.clear : Color.primary.opacity(0.045)).frame(height: 0.5)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if node.isDirectory && !node.children.isEmpty { model.zoomInto(node) }
        }
        .onTapGesture(count: 1) {
            model.select(node)
        }
        .onHover { hover.on = $0 }
        .help(L.t("\(node.name)\n大小：\(formatBytes(node.size)) · 占父级：\(pctText)\n双击在树图中放大此文件夹", "\(node.name)\nSize: \(formatBytes(node.size)) · Of parent: \(pctText)\nDouble-click to zoom into this folder"))
        .contextMenu {
            Button(L.t("在 Finder 中显示", "Reveal in Finder")) { model.reveal(node) }
            if node.isDirectory && !node.children.isEmpty {
                Button(L.t("在树图中放大查看", "Zoom in Treemap")) { model.zoomInto(node) }
                Button(isExpanded ? L.t("收起子项", "Collapse") : L.t("展开子项", "Expand")) { model.toggleExpanded(node) }
            }
            Button(L.t("复制路径", "Copy Path")) { model.copyPath(node) }
            Divider()
            Button(L.t("移到废纸篓…", "Move to Trash…")) { model.requestTrash([node]) }
                .disabled(!model.canTrash(node))
        }
    }

    private var rowBg: Color {
        if isSelected { return Color.accentColor }
        if hover.on { return Color.primary.opacity(0.065) }
        return depth % 2 == 1 ? Color.primary.opacity(0.022) : Color.clear
    }
}

// MARK: - 右上：扩展名颜色图例（与树图色块 1:1 对应）

struct ExtensionListPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "paintpalette.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.tint)
                Text(L.t("颜色图例（扩展名）", "Color Legend (Extensions)"))
                    .font(.system(size: 12.5, weight: .bold))
                Spacer()
                if model.extensionFilter != nil {
                    Button {
                        model.extensionFilter = nil
                    } label: {
                        Label(L.t("取消高亮", "Clear"), systemImage: "xmark.circle.fill")
                            .font(.system(size: 11, weight: .medium))
                    }
                    .buttonStyle(.borderless)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 32)
            .background(Color(nsColor: .controlBackgroundColor))

            HStack(spacing: 0) {
                Text(L.t("扩展名", "Extension"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 10)
                Text(L.t("占比", "Percent"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 112, alignment: .center)
                Text(L.t("大小", "Size"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 84, alignment: .trailing)
                Text(L.t("数量", "Count"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 56, alignment: .trailing)
                    .padding(.trailing, 10)
            }
            .frame(height: 25)
            .background(Color(nsColor: .windowBackgroundColor))
            .overlay(alignment: .bottom) { Divider() }

            ScrollView(.vertical) {
                LazyVStack(spacing: 0) {
                    ForEach(model.extStats) { stat in
                        ExtensionLegendRow(model: model, stat: stat, total: model.root?.size ?? 1)
                    }
                }
            }
            .background(Color(nsColor: .textBackgroundColor))
        }
    }
}

private struct ExtensionLegendRow: View {
    @ObservedObject var model: AppModel
    let stat: ExtensionStat
    let total: Int64
    @StateObject private var hover = HoverBox()

    private var active: Bool { model.extensionFilter == stat.ext }
    private var fraction: CGFloat {
        guard total > 0 else { return 0 }
        return CGFloat(stat.size) / CGFloat(total)
    }
    private var pctText: String {
        let p = Double(stat.size) / Double(max(total, 1)) * 100
        if p < 0.01 { return "<0.01%" }
        return String(format: "%.2f%%", p)
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(nsColor: stat.color))
                    .frame(width: 16, height: 16)
                    .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.black.opacity(0.22), lineWidth: 0.8))
                Text(stat.displayExt)
                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .padding(.leading, 10)
            .frame(maxWidth: .infinity, alignment: .leading)

            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color.primary.opacity(0.06))
                RoundedRectangle(cornerRadius: 3)
                    .fill(Color(nsColor: stat.color).opacity(0.75))
                    .frame(width: max(100 * min(max(fraction, 0), 1), fraction > 0 ? 3 : 0))
            }
            .frame(width: 100, height: 15)
            .overlay(
                Text(pctText)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.primary)
            )
            .frame(width: 112, alignment: .center)

            Text(formatBytes(stat.size))
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
                .frame(width: 84, alignment: .trailing)

            Text(formatCount(stat.count))
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 46, alignment: .trailing)
                .padding(.trailing, 10)
        }
        .frame(height: 25)
        .background(active ? Color.accentColor.opacity(0.20) : (hover.on ? Color.primary.opacity(0.06) : Color.clear))
        .overlay(alignment: .leading) {
            if active { Rectangle().fill(Color.accentColor).frame(width: 3.5) }
        }
        .overlay(alignment: .bottom) {
            Rectangle().fill(Color.primary.opacity(0.045)).frame(height: 0.5)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            model.applyExtensionFilter(stat.ext)
        }
        .onHover { hover.on = $0 }
        .help(stat.displayExt + L.t("  共 \(formatCount(stat.count)) 个文件，\(formatBytes(stat.size))\n点击在下方矩形树图中高亮此类文件（再次点击取消）", "  \(formatCount(stat.count)) files, \(formatBytes(stat.size))\nClick to highlight these in the treemap below (click again to clear)"))
        .contextMenu {
            Button(active ? L.t("取消树图高亮", "Clear Treemap Highlight") : L.t("在树图中高亮此扩展名", "Highlight This Extension")) {
                model.applyExtensionFilter(stat.ext)
            }
        }
    }
}
