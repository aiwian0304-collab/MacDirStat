import SwiftUI
import AppKit

struct SettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // 语言选择
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.tint)
                    Text(L.t("界面语言", "Language"))
                        .font(.system(size: 14, weight: .bold))
                }

                Picker("", selection: Binding(
                    get: { model.language },
                    set: { model.setLanguage($0) }
                )) {
                    Text("English").tag(AppLanguage.en)
                    Text("简体中文").tag(AppLanguage.zh)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)

                Text(L.t("切换后立即生效，无需重启软件。所有界面、菜单和提示都会使用所选语言。",
                         "Changes apply immediately without restarting. All views, menus and alerts will use the selected language."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.04)))

            Toggle(L.t("每次运行首次扫描前，弹出完全磁盘访问权限提示", "Show Full Disk Access prompt before first scan each launch"),
                  isOn: Binding(
                    get: { model.promptPermissionBeforeScan },
                    set: { model.setPromptPermission($0) }
                  ))
                .font(.system(size: 12))
                .toggleStyle(.switch)

            // 权限设置
            VStack(alignment: .leading, spacing: 8) {
                Label(L.t("磁盘读取权限", "Disk Access Permission"),
                      systemImage: "lock.shield")
                    .font(.system(size: 13, weight: .semibold))
                Text(L.t("如果扫描后提示有目录无法访问，可在 macOS 系统设置中为本应用开启「完全磁盘访问权限」，然后重新扫描。",
                         "If some folders are reported inaccessible, enable Full Disk Access for MacDirStat in System Settings and scan again."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                        NSWorkspace.shared.open(url)
                    }
                } label: {
                    Label(L.t("打开完全磁盘访问权限设置…", "Open Full Disk Access Settings…"),
                          systemImage: "arrow.up.right.square")
                }
                .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                Label(L.t("安全承诺", "Safety Guarantee"), systemImage: "checkmark.shield.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.green)
                Text(L.t("• 扫描过程完全只读，不修改任何文件。\n• 删除操作只会移到废纸篓，且每次都需二次确认。\n• 系统关键目录受保护，禁止在此删除。\n• 所有分析均在本机完成，不上传任何数据。",
                         "• Scanning is strictly read-only and never modifies files.\n• Deletion only moves items to Trash, with confirmation every time.\n• Critical system locations are protected from deletion.\n• All analysis runs locally; nothing is uploaded."))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Spacer()
                Text("MacDirStat \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.0") · macOS")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(20)
        .frame(width: 460)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}


/// 独立 AppKit 设置窗口，保证无 Xcode 环境下菜单 / 工具栏 / 快捷键都能稳定打开
final class SettingsWindowManager {
    static let shared = SettingsWindowManager()
    private var window: NSWindow?

    func show(model: AppModel) {
        if window == nil {
            let w = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 440),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            w.isReleasedWhenClosed = false
            let controller = NSHostingController(rootView: SettingsView(model: model))
            w.contentViewController = controller
            let fit = controller.view.fittingSize
            if fit.width > 100 && fit.height > 100 {
                w.setContentSize(fit)
            }
            w.center()
            window = w
        }
        window?.title = L.t("设置", "Settings")
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func updateTitle() {
        window?.title = L.t("设置", "Settings")
    }
}
