import SwiftUI
import AppKit

// MARK: - SwiftUI 包装

struct TreemapView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            TreemapRepresentable(model: model)
            if let zoom = model.zoomNode, let root = model.root, zoom.id != root.id {
                Button {
                    model.zoomOut()
                } label: {
                    Label(L.t("返回上一级", "Back to Parent"), systemImage: "arrow.uturn.backward")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Color.primary.opacity(0.15), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(12)
                .help("返回上一级文件夹")
            }
        }
    }
}

struct TreemapRepresentable: NSViewRepresentable {
    @ObservedObject var model: AppModel

    func makeNSView(context: Context) -> TreemapNSView {
        let v = TreemapNSView()
        v.model = model
        return v
    }

    func updateNSView(_ nsView: TreemapNSView, context: Context) {
        nsView.model = model
        nsView.update(
            root: model.zoomNode,
            version: model.dataVersion,
            selected: model.selection,
            filter: model.categoryFilter,
            extFilter: model.extensionFilter,
            colorMap: model.extColors
        )
    }
}

// MARK: - AppKit 画布（高对比色块 + 白边分隔 + 大字号标签 + 悬停信息浮层）

final class TreemapNSView: NSView {
    weak var model: AppModel?

    private var result = TreemapLayoutResult()
    private var rootNode: FileNode?
    private var layoutVersion = -1
    private var lastSize: CGSize = .zero
    private var selectedID: UUID?
    private var filter: FileCategory?
    private var extFilter: String?
    private var colorMap: [String: NSColor] = [:]
    private var hoveredID: UUID?
    private var hoveredRect: CGRect?
    private var hoveredNode: FileNode?
    private var lastMousePoint: CGPoint = .zero
    private var menuNode: FileNode?
    private var tracking: NSTrackingArea?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    func update(root: FileNode?, version: Int, selected: FileNode?, filter: FileCategory?, extFilter: String?, colorMap: [String: NSColor]) {
        let selChanged = selected?.id != selectedID
        let filterChanged = filter != self.filter || extFilter != self.extFilter
        let colorCountChanged = colorMap.count != self.colorMap.count
        self.filter = filter
        self.extFilter = extFilter
        self.colorMap = colorMap
        selectedID = selected?.id

        let sizeChanged = bounds.size != lastSize
        let rootChanged = root?.id != rootNode?.id || version != layoutVersion

        if rootChanged || sizeChanged || colorCountChanged {
            rootNode = root
            layoutVersion = version
            rebuild()
        } else if selChanged || filterChanged {
            needsDisplay = true
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if newSize != lastSize { rebuild() }
    }

    private func rebuild() {
        lastSize = bounds.size
        if let root = rootNode, bounds.width > 1, bounds.height > 1 {
            result = TreemapBuilder.build(root: root, size: bounds.size, colorMap: colorMap)
        } else {
            result = TreemapLayoutResult()
        }
        needsDisplay = true
    }

    // MARK: 绘制

    private func isDark() -> Bool {
        effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let dark = isDark()

        let bg = dark
            ? NSColor(srgbRed: 0.09, green: 0.095, blue: 0.11, alpha: 1)
            : NSColor(srgbRed: 0.96, green: 0.965, blue: 0.975, alpha: 1)
        ctx.setFillColor(bg.cgColor)
        ctx.fill(bounds)

        if result.fileCells.isEmpty && result.dirCells.isEmpty {
            drawEmptyHint(dark: dark)
            return
        }

        // 1. 文件夹嵌套框：浅色底 + 清晰灰色边框（WinDirStat 的层级方框感）
        for c in result.dirCells {
            ctx.setFillColor(NSColor(calibratedWhite: dark ? 0.15 : 0.88, alpha: 1).cgColor)
            ctx.fill(c.rect)
            if c.node.isPackage {
                ctx.setStrokeColor(c.node.category.color.withAlphaComponent(0.65).cgColor)
                ctx.setLineWidth(1.5)
            } else {
                ctx.setStrokeColor(NSColor(white: dark ? 1 : 0, alpha: dark ? 0.28 : 0.26).cgColor)
                ctx.setLineWidth(1.0)
            }
            ctx.stroke(c.rect.insetBy(dx: 0.75, dy: 0.75))
        }

        // 2. 文件单元：高饱和色块 + 白色描边分隔
        let hasFilter = filter != nil || extFilter != nil
        let borderCG = (dark ? NSColor(white: 0.05, alpha: 0.65) : NSColor(white: 1, alpha: 0.9)).cgColor
        for c in result.fileCells {
            let dimmed = !matchesFilter(c.node)
            if dimmed {
                let muted = NSColor(calibratedWhite: dark ? 0.24 : 0.86, alpha: 1)
                ctx.setFillColor(muted.blended(withFraction: 0.14, of: c.color)?.cgColor ?? muted.cgColor)
            } else {
                ctx.setFillColor(c.color.cgColor)
            }
            ctx.fill(c.rect)
            if c.area > 8 {
                ctx.setStrokeColor(borderCG)
                ctx.setLineWidth(c.area > 900 ? 1.0 : 0.5)
                ctx.stroke(c.rect.insetBy(dx: 0.5, dy: 0.5))
            }
        }

        // 3. 文字标签（按背景亮度自动黑/白字，大块附带大小副标签）
        for c in result.fileCells where c.label != nil {
            let isDimmed = hasFilter && !matchesFilter(c.node)
            ctx.saveGState()
            ctx.clip(to: c.rect)
            let baseColor = isDimmed ? (dark ? NSColor(white: 0.82, alpha: 1) : NSColor(white: 0.2, alpha: 1)) : ExtensionPalette.labelColor(on: c.color)
            let titleSize: CGFloat = c.area > 16000 ? 13 : (c.area > 4000 ? 11.5 : 10.5)
            let padX: CGFloat = 6
            let maxW = c.rect.width - padX * 2
            let titleAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: titleSize, weight: .semibold),
                .foregroundColor: baseColor
            ]
            let name = c.label ?? c.node.name
            let topY = c.rect.minY + (c.area > 4500 && c.rect.height > 34 ? 6 : 3)
            drawClippedText(name, at: CGPoint(x: c.rect.minX + padX, y: topY), width: maxW, attrs: titleAttrs)
            if c.rect.height >= 34 && c.rect.width >= 76 {
                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.monospacedDigitSystemFont(ofSize: max(9.5, titleSize - 1.5), weight: .medium),
                    .foregroundColor: baseColor.withAlphaComponent(0.85)
                ]
                drawClippedText(formatBytes(c.node.size), at: CGPoint(x: c.rect.minX + padX, y: topY + titleSize + 4), width: maxW, attrs: subAttrs)
            }
            ctx.restoreGState()
        }

        // 4. 选中高亮：外层白框 + 内层黑框，任何底色上都醒目
        if let sid = selectedID, let rect = rectForSelection(id: sid) {
            ctx.saveGState()
            ctx.setStrokeColor(NSColor(white: 1, alpha: 0.98).cgColor)
            ctx.setLineWidth(5)
            ctx.stroke(rect.insetBy(dx: 2.5, dy: 2.5))
            ctx.setStrokeColor(NSColor(white: 0, alpha: 0.95).cgColor)
            ctx.setLineWidth(2.5)
            ctx.stroke(rect.insetBy(dx: 2.5, dy: 2.5))
            ctx.restoreGState()
        }

        // 5. 悬停描边 + 信息浮层
        if let hr = hoveredRect {
            ctx.setStrokeColor(NSColor(calibratedRed: 1, green: 0.85, blue: 0.1, alpha: 1).cgColor)
            ctx.setLineWidth(2)
            ctx.stroke(hr.insetBy(dx: 1, dy: 1))
            if let node = hoveredNode {
                drawTooltip(for: node, near: lastMousePoint, rootTotal: rootNode?.size ?? 0)
            }
        }
    }

    private func matchesFilter(_ node: FileNode) -> Bool {
        if let f = filter, node.category != f { return false }
        if let e = extFilter {
            let key = node.ext.isEmpty ? "无扩展名" : node.ext
            if key != e { return false }
        }
        return true
    }

    private func drawClippedText(_ s: String, at point: CGPoint, width: CGFloat, attrs: [NSAttributedString.Key: Any]) {
        guard width > 6 else { return }
        let str = NSAttributedString(string: s, attributes: attrs)
        str.draw(with: CGRect(x: point.x, y: point.y, width: width, height: 24), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
    }

    private func drawTooltip(for node: FileNode, near p: CGPoint, rootTotal: Int64) {
        let nameAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let subAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: NSColor(white: 1, alpha: 0.88)
        ]
        let pct: Double = rootTotal > 0 ? Double(node.size) / Double(rootTotal) * 100 : 0
        let line1 = node.name.isEmpty ? node.path : node.name
        let line2 = L.t("\(formatBytes(node.size))  ·  占扫描总计 \(String(format: "%.2f", pct))%\(node.isDirectory ? "  ·  \(formatCount(node.fileCount)) 个文件" : "")", "\(formatBytes(node.size))  ·  \(String(format: "%.2f", pct))% of scan\(node.isDirectory ? "  ·  \(formatCount(node.fileCount)) files" : "")")
        let line3 = abbreviatePath(node.path)

        let maxW = min(bounds.width - 24, 520)
        let a1 = NSAttributedString(string: line1, attributes: nameAttr)
        let a2 = NSAttributedString(string: line2, attributes: subAttr)
        let a3 = NSAttributedString(string: line3, attributes: subAttr)
        let w = min(maxW - 20, max(a1.size().width, max(a2.size().width, a3.size().width)))
        let boxW = w + 22
        let boxH: CGFloat = 66
        var x = p.x + 16
        var y = p.y + 20
        if x + boxW > bounds.width - 6 { x = p.x - boxW - 14 }
        if y + boxH > bounds.height - 6 { y = p.y - boxH - 14 }
        x = max(6, x); y = max(6, y)
        let box = CGRect(x: x, y: y, width: boxW, height: boxH)

        let path = CGPath(roundedRect: box, cornerWidth: 7, cornerHeight: 7, transform: nil)
        NSGraphicsContext.current?.cgContext.saveGState()
        NSGraphicsContext.current?.cgContext.setShadow(offset: CGSize(width: 0, height: -2), blur: 10, color: NSColor(white: 0, alpha: 0.35).cgColor)
        NSGraphicsContext.current?.cgContext.addPath(path)
        NSGraphicsContext.current?.cgContext.setFillColor(NSColor(white: 0.12, alpha: 0.95).cgColor)
        NSGraphicsContext.current?.cgContext.fillPath()
        NSGraphicsContext.current?.cgContext.restoreGState()

        NSGraphicsContext.current?.cgContext.saveGState()
        NSGraphicsContext.current?.cgContext.addRect(box)
        NSGraphicsContext.current?.cgContext.clip()
        a1.draw(with: CGRect(x: x + 11, y: y + 8, width: w, height: 16), options: [.truncatesLastVisibleLine])
        a2.draw(with: CGRect(x: x + 11, y: y + 26, width: w, height: 15), options: [.truncatesLastVisibleLine])
        a3.draw(with: CGRect(x: x + 11, y: y + 44, width: w, height: 15), options: [.truncatesLastVisibleLine])
        NSGraphicsContext.current?.cgContext.restoreGState()
    }

    private func drawEmptyHint(dark: Bool) {
        let s = L.t("此文件夹为空或没有可显示的内容", "This folder is empty or has nothing to display")
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 14, weight: .medium),
            .foregroundColor: dark ? NSColor(calibratedWhite: 1, alpha: 0.6) : NSColor(calibratedWhite: 0, alpha: 0.6)
        ]
        let str = NSAttributedString(string: s, attributes: attrs)
        let sz = str.size()
        str.draw(at: CGPoint(x: (bounds.width - sz.width) / 2, y: (bounds.height - sz.height) / 2))
    }

    private func rectForSelection(id: UUID) -> CGRect? {
        for c in result.fileCells where c.node.id == id { return c.rect }
        var best: CGRect?
        var bestArea = CGFloat.greatestFiniteMagnitude
        for c in result.dirCells where c.node.id == id {
            if c.area < bestArea { bestArea = c.area; best = c.rect }
        }
        return best
    }

    // MARK: 命中测试

    private func hitTestNode(_ p: CGPoint) -> TreemapCell? {
        for c in result.fileCells.reversed() where c.rect.contains(p) { return c }
        var best: TreemapCell?
        for c in result.dirCells where c.node.size > 0 && c.area >= 600 && c.rect.contains(p) {
            if best == nil || c.area < best!.area { best = c }
        }
        return best
    }

    // MARK: 鼠标事件

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        lastMousePoint = p
        let cell = hitTestNode(p)
        hoveredNode = cell?.node
        let newID = cell?.node.id
        hoveredRect = cell?.rect
        if newID != hoveredID || cell != nil {
            hoveredID = newID
            model?.hover(cell?.node)
            needsDisplay = true
        } else {
            needsDisplay = true
        }
    }

    override func mouseExited(with event: NSEvent) {
        if hoveredID != nil || hoveredRect != nil {
            hoveredID = nil
            hoveredRect = nil
            hoveredNode = nil
            model?.hover(nil)
            needsDisplay = true
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let p = convert(event.locationInWindow, from: nil)
        guard let cell = hitTestNode(p) else {
            model?.select(nil)
            return
        }
        if event.clickCount == 2 && cell.node.isDirectory && !cell.node.children.isEmpty {
            model?.zoomInto(cell.node)
        } else {
            model?.select(cell.node)
        }
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let p = convert(event.locationInWindow, from: nil)
        guard let cell = hitTestNode(p) else { return nil }
        let node = cell.node
        menuNode = node
        model?.select(node)

        let menu = NSMenu()
        let reveal = NSMenuItem(title: L.t("在 Finder 中显示", "Reveal in Finder"), action: #selector(menuReveal), keyEquivalent: "")
        reveal.target = self
        menu.addItem(reveal)

        if node.isDirectory && !node.children.isEmpty {
            let zoom = NSMenuItem(title: L.t("放大查看此文件夹", "Zoom into This Folder"), action: #selector(menuZoom), keyEquivalent: "")
            zoom.target = self
            menu.addItem(zoom)
        }

        menu.addItem(.separator())
        let copy = NSMenuItem(title: L.t("复制路径", "Copy Path"), action: #selector(menuCopy), keyEquivalent: "")
        copy.target = self
        menu.addItem(copy)

        let trash = NSMenuItem(title: L.t("移到废纸篓…", "Move to Trash…"), action: #selector(menuTrash), keyEquivalent: "")
        trash.target = self
        trash.isEnabled = model?.canTrash(node) ?? false
        menu.addItem(trash)
        return menu
    }

    @objc private func menuReveal() { if let n = menuNode { model?.reveal(n) } }
    @objc private func menuZoom() { if let n = menuNode { model?.zoomInto(n) } }
    @objc private func menuCopy() { if let n = menuNode { model?.copyPath(n) } }
    @objc private func menuTrash() { if let n = menuNode { model?.requestTrash([n]) } }
}
