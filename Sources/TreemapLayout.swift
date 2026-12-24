import Foundation
import CoreGraphics
import AppKit

/// 矩形树图布局单元
struct TreemapCell {
    let node: FileNode
    let rect: CGRect
    let color: NSColor
    let depth: Int
    let isDir: Bool
    let label: String?
    let area: CGFloat
}

struct TreemapLayoutResult {
    var dirCells: [TreemapCell] = []
    var fileCells: [TreemapCell] = []
    var skippedFiles: Int = 0
    var skippedBytes: Int64 = 0
}

/// Squarified Treemap 算法（Bruls, Huizing, van Wijk）
enum Squarify {
    static func layout(values: [Double], in rect: CGRect) -> [CGRect] {
        let n = values.count
        guard n > 0 else { return [] }
        var result = [CGRect](repeating: .zero, count: n)
        let total = values.reduce(0, +)
        guard total > 0, rect.width > 0, rect.height > 0 else { return result }

        let scale = Double(rect.width * rect.height) / total

        func worst(_ range: Range<Int>, _ side: Double) -> Double {
            var sum = 0.0
            var mx = 0.0
            var mn = Double.greatestFiniteMagnitude
            for i in range {
                let a = values[i] * scale
                sum += a
                if a > mx { mx = a }
                if a < mn { mn = a }
            }
            guard sum > 0, mn > 0, side > 0 else { return .greatestFiniteMagnitude }
            let s2 = sum * sum
            let side2 = side * side
            return max((side2 * mx) / s2, s2 / (side2 * mn))
        }

        var remaining = rect
        var start = 0
        while start < n {
            let side = Double(min(remaining.width, remaining.height))
            guard side > 0 else { break }

            var end = start + 1
            var curWorst = worst(start..<end, side)
            while end < n {
                let nextWorst = worst(start..<(end + 1), side)
                if nextWorst > curWorst { break }
                curWorst = nextWorst
                end += 1
            }

            let range = start..<end
            var rowArea = 0.0
            for i in range {
                rowArea += values[i] * scale
            }
            // 该行沿短边铺开：厚度 = 行面积 / 短边长度
            let thickness = CGFloat(rowArea / side)

            if remaining.width >= remaining.height {
                // 左侧竖条
                var y = remaining.minY
                for i in range {
                    let a = CGFloat(values[i] * scale)
                    let h = thickness > 0 ? a / thickness : 0
                    result[i] = CGRect(x: remaining.minX, y: y, width: thickness, height: h)
                    y += h
                }
                remaining = CGRect(x: remaining.minX + thickness, y: remaining.minY,
                                   width: max(remaining.width - thickness, 0), height: remaining.height)
            } else {
                // 顶部横条
                var x = remaining.minX
                for i in range {
                    let a = CGFloat(values[i] * scale)
                    let w = thickness > 0 ? a / thickness : 0
                    result[i] = CGRect(x: x, y: remaining.minY, width: w, height: thickness)
                    x += w
                }
                remaining = CGRect(x: remaining.minX, y: remaining.minY + thickness,
                                   width: remaining.width, height: max(remaining.height - thickness, 0))
            }
            start = end
        }
        return result
    }
}

enum TreemapBuilder {
    static let maxFileCells = 9000
    static let minCellArea: CGFloat = 2.2

    static func dirColor(_ node: FileNode) -> NSColor {
        // 文件夹只提供干净的深色/浅色中性底，避免叠加半透明色导致底色浑浊
        return NSColor(name: nil) { appearance in
            let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(calibratedWhite: dark ? 0.15 : 0.88, alpha: 1)
        }
    }

    static func build(root: FileNode, size: CGSize, colorMap: [String: NSColor] = [:]) -> TreemapLayoutResult {
        var result = TreemapLayoutResult()
        guard size.width > 8, size.height > 8, root.size > 0 else { return result }
        layoutDir(node: root, rect: CGRect(origin: .zero, size: size), depth: 0, colorMap: colorMap, into: &result)
        return result
    }

    private static func skip(_ node: FileNode, _ result: inout TreemapLayoutResult) {
        result.skippedFiles += node.isDirectory ? node.fileCount : 1
        result.skippedBytes += node.size
    }

    private static func layoutDir(node: FileNode, rect: CGRect, depth: Int, colorMap: [String: NSColor], into result: inout TreemapLayoutResult) {
        if result.fileCells.count >= maxFileCells {
            skip(node, &result)
            return
        }
        // 每层文件夹留清晰的边框间距，形成 WinDirStat 标志性的嵌套方框结构
        let pad: CGFloat = depth == 0 ? 1 : 3
        let inner = rect.insetBy(dx: pad, dy: pad)
        guard inner.width >= 1, inner.height >= 1 else {
            skip(node, &result)
            return
        }

        if depth > 0 {
            let area = rect.width * rect.height
            // 文件夹只作为背景分组，不绘制文字标签（避免与内部文件标签重叠）
            result.dirCells.append(TreemapCell(node: node, rect: rect, color: dirColor(node), depth: depth, isDir: true, label: nil, area: area))
        }

        let kids = node.children.filter { $0.size > 0 }
        guard !kids.isEmpty else { return }

        let values = kids.map { Double($0.size) }
        let rects = Squarify.layout(values: values, in: inner)

        for (i, kid) in kids.enumerated() {
            let r = rects[i]
            let area = r.width * r.height
            if r.width < 0.9 || r.height < 0.9 || area < minCellArea {
                skip(kid, &result)
                continue
            }
            if kid.isDirectory && !kid.children.isEmpty && depth < 16 {
                layoutDir(node: kid, rect: r, depth: depth + 1, colorMap: colorMap, into: &result)
            } else {
                if result.fileCells.count >= maxFileCells {
                    skip(kid, &result)
                    continue
                }
                let label: String? = (r.width > 50 && r.height > 17) ? kid.name : nil
                let key = kid.ext.isEmpty ? "无扩展名" : kid.ext
                let color = kid.isDirectory ? dirColor(kid) : (colorMap[key] ?? kid.category.color)
                result.fileCells.append(TreemapCell(node: kid, rect: r, color: color, depth: depth + 1, isDir: kid.isDirectory, label: label, area: area))
            }
        }
    }
}
