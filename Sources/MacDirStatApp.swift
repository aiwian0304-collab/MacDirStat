import SwiftUI
import AppKit

@main
struct MacDirStatApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .frame(minWidth: 1180, minHeight: 760)
        }
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button(L.t("设置…", "Settings…")) {
                    model.openSettings()
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
            CommandGroup(replacing: .newItem) {
                Button(L.t("选择文件夹…", "Choose Folder…")) { model.pickFolder() }
                    .keyboardShortcut("o", modifiers: [.command])
                Button(L.t("重新扫描", "Rescan")) { model.rescan() }
                    .keyboardShortcut("r", modifiers: [.command])
                    .disabled(model.root == nil || model.isScanning)
                Divider()
                Button(L.t("在 Finder 中显示", "Reveal in Finder")) {
                    if let s = model.selection { model.reveal(s) }
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .disabled(model.selection == nil)
                Button(L.t("移到废纸篓…", "Move to Trash…")) {
                    if let s = model.selection { model.requestTrash([s]) }
                }
                .keyboardShortcut(.delete, modifiers: [.command])
                .disabled(model.selection == nil || !(model.selection.map { model.canTrash($0) } ?? false))
                Divider()
                Button(L.t("查找重复文件", "Find Duplicates")) {
                    model.viewMode = .duplicates
                    model.findDuplicates()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
                .disabled(model.root == nil || model.isFindingDuplicates)
            }
            CommandGroup(after: .toolbar) {
                Button(ViewMode.treemap.displayName) { model.viewMode = .treemap }
                    .keyboardShortcut("1", modifiers: [.command])
                Button(ViewMode.largest.displayName) { model.viewMode = .largest }
                    .keyboardShortcut("2", modifiers: [.command])
                Button(ViewMode.types.displayName) { model.viewMode = .types }
                    .keyboardShortcut("3", modifiers: [.command])
                Button(ViewMode.duplicates.displayName) { model.viewMode = .duplicates }
                    .keyboardShortcut("4", modifiers: [.command])
                Button(ViewMode.cleanup.displayName) { model.viewMode = .cleanup }
                    .keyboardShortcut("5", modifiers: [.command])
            }
        }
    }
}
