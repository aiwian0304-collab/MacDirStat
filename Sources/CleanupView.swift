import SwiftUI
import AppKit

struct CleanupView: View {
    @ObservedObject var model: AppModel

    private var totalCache: Int64 {
        model.cleanupItems.filter { $0.canTrash }.reduce(0) { $0 + ($1.size ?? 0) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L.t("快速清理建议", "Quick Cleanup Suggestions"))
                            .font(.system(size: 15, weight: .bold))
                        Text(L.t("这些是 macOS 上最常见的“空间大户”。先计算大小，再决定是否清理——所有删除都只移到废纸篓，可随时恢复。", "These are the most common space hogs on macOS. Check their size first, then decide what to clean — everything goes to the Trash and can be restored."))
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 6) {
                        if model.isScanningCleanup {
                            HStack(spacing: 6) {
                                ProgressView().controlSize(.small)
                                Text(L.t("正在计算大小…", "Calculating sizes…")).font(.system(size: 11)).foregroundStyle(.secondary)
                            }
                        } else {
                            Text(L.t("可清理缓存合计", "Total Cleanable Cache"))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                            Text(formatBytes(totalCache))
                                .font(.system(size: 20, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        Button {
                            model.scanCleanup()
                        } label: {
                            Label(L.t("重新计算大小", "Recalculate"), systemImage: "arrow.clockwise")
                        }
                        .controlSize(.small)
                        .disabled(model.isScanningCleanup)
                    }
                }

                LazyVStack(spacing: 10) {
                    ForEach(model.cleanupItems) { item in
                        CleanupRow(model: model, item: item, compact: false)
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Label(L.t("安全说明", "Safety Notes"), systemImage: "lock.shield.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.green)
                    Text(L.t("• 「清空到废纸篓」只会清理缓存/日志/派生数据目录中的内容，不会碰你的文档、照片等个人文件。\n• 所有被清理的项目都会进入废纸篓，确认无误后再由你手动清空废纸篓。\n• 正在运行的 App 占用的文件可能无法移动，跳过即可，稍后重试。\n• 清理完成后可点击「重新计算大小」查看释放效果。", "• Clean only empties cache/log/build folders; your documents and photos are never touched.\n• Everything goes to the Trash first — empty it manually once you are happy.\n• Files in use by running apps may be skipped; retry later.\n• Click \"Recalculate\" afterwards to see how much space you freed."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.green.opacity(0.07)))

                VStack(alignment: .leading, spacing: 6) {
                    Label(L.t("想看得更全面？", "Want Complete Results?"), systemImage: "eye.fill")
                        .font(.system(size: 12, weight: .semibold))
                    Text(L.t("如果扫描时提示「目录无法访问」，请打开 系统设置 → 隐私与安全性 → 完全磁盘访问权限，打开 MacDirStat 的开关，然后重新扫描即可看到完整的磁盘占用。", "If folders are reported inaccessible, enable Full Disk Access for MacDirStat in System Settings → Privacy & Security, then rescan."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button(L.t("打开完全磁盘访问权限设置", "Open Full Disk Access Settings")) {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .controlSize(.small)
                        Button(L.t("打开废纸篓", "Open Trash")) {
                            model.openInFinder(FileManager.default.homeDirectoryForCurrentUser.path + "/.Trash")
                        }
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.035)))
            }
            .padding(16)
        }
        .background(Color(nsColor: .textBackgroundColor))
    }
}
