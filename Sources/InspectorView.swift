import SwiftUI
import AppKit

struct InspectorView: View {
    @ObservedObject var model: AppModel
    let node: FileNode

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 10) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: node.path))
                        .resizable()
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(node.name.isEmpty ? node.path : node.name)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(2)
                            .truncationMode(.middle)
                            .textSelection(.enabled)
                        Text(typeDescription)
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Text(node.path)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(4)
                    .truncationMode(.middle)

                Divider()

                infoRow("大小", formatBytes(node.size))
                if node.allocated > 0 && node.allocated != node.size {
                    infoRow("占用空间", formatBytes(node.allocated))
                }
                if let root = model.root, root.size > 0 {
                    infoRow("占当前扫描", String(format: "%.2f%%", Double(node.size) / Double(root.size) * 100))
                }
                if let m = node.modified {
                    infoRow("修改时间", formatDate(m))
                }
                if node.isDirectory {
                    infoRow("包含", "\(formatCount(node.fileCount)) 个文件 · \(formatCount(node.dirCount)) 个文件夹")
                } else {
                    infoRow("类型", node.category.rawValue)
                }

                Divider()

                VStack(spacing: 8) {
                    Button {
                        model.reveal(node)
                    } label: {
                        Label("在 Finder 中显示", systemImage: "folder")
                            .frame(maxWidth: .infinity)
                    }

                    if node.isDirectory && !node.children.isEmpty && node.id != model.zoomNode?.id {
                        Button {
                            model.zoomInto(node)
                        } label: {
                            Label("在树图中放大查看", systemImage: "arrow.up.left.and.arrow.down.right")
                                .frame(maxWidth: .infinity)
                        }
                    }

                    Button(role: .destructive) {
                        model.requestTrash([node])
                    } label: {
                        Label("移到废纸篓…", systemImage: "trash")
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(!model.canTrash(node))
                }

                if !model.canTrash(node) && !node.isTrashed {
                    Label("这是受保护的系统位置，不能从这里删除，请在 Finder 中处理。", systemImage: "lock.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if node.isDirectory && !node.children.isEmpty {
                    Divider()
                    Text("最大的子项")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 2) {
                        ForEach(node.children.prefix(8)) { child in
                            Button {
                                model.select(child)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: child.isDirectory ? "folder.fill" : "doc.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.secondary)
                                    Text(child.name)
                                        .font(.system(size: 11))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 4)
                                    Text(formatBytes(child.size))
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 4)
                                .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.035)))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(12)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private var typeDescription: String {
        if node.isDirectory {
            if node.isPackage { return "应用程序包（\(node.ext)）" }
            return "文件夹"
        }
        if node.ext.isEmpty { return "文件" }
        return "\(node.ext.uppercased()) 文件 · \(node.category.rawValue)"
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 11.5, weight: .medium))
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}
