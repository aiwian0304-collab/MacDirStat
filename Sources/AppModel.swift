import Foundation
import AppKit
import SwiftUI
import CryptoKit

enum ViewMode: String, CaseIterable, Identifiable {
    case treemap = "矩形树图"
    case largest = "最大文件"
    case types = "文件类型"
    case duplicates = "重复文件"
    case cleanup = "清理建议"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .treemap: return "square.grid.3x3.fill"
        case .largest: return "list.number"
        case .types: return "chart.pie.fill"
        case .duplicates: return "doc.on.doc.fill"
        case .cleanup: return "sparkles"
        }
    }
}

enum TreeSortKey: String, CaseIterable {
    case size = "大小"
    case name = "名称"
    case files = "文件数"
}

struct QuickLocation: Identifiable, Hashable {
    let id: String
    let name: String
    let icon: String
    let path: String
}

final class AppModel: ObservableObject {

    // MARK: 扫描状态
    @Published var root: FileNode?
    @Published var zoomNode: FileNode?
    @Published var selection: FileNode?
    @Published var hovered: FileNode?
    @Published var isScanning = false
    @Published var progress = ScanProgress()
    @Published var scanDuration: TimeInterval = 0
    @Published var unreadableDirs = 0
    @Published var dataVersion = 0

    // MARK: 视图状态
    @Published var viewMode: ViewMode = .treemap
    @Published var searchText: String = "" {
        didSet {
            if oldValue != searchText { performSearch() }
        }
    }
    @Published var searchResults: [FileNode] = []
    @Published var categoryFilter: FileCategory? = nil
    @Published var extensionFilter: String? = nil
    @Published var extColors: [String: NSColor] = [:]
    @Published var expandedIDs: Set<UUID> = []
    @Published var treeSort: TreeSortKey = .size

    // MARK: 统计结果
    @Published var topFiles: [FileNode] = []
    @Published var typeStats: [TypeStat] = []
    @Published var extStats: [ExtensionStat] = []

    // MARK: 重复文件
    @Published var duplicates: [DuplicateGroup] = []
    @Published var isFindingDuplicates = false
    @Published var duplicateProgress: Double = 0
    @Published var duplicateCandidates = 0
    @Published var duplicateScanned = 0

    // MARK: 清理建议
    @Published var cleanupItems: [CleanupItem] = []
    @Published var isScanningCleanup = false

    // MARK: 磁盘卷
    @Published var volumes: [VolumeInfo] = []
    let quickLocations: [QuickLocation]

    // MARK: 弹窗 / 提示
    @Published var trashRequest: TrashRequest?
    @Published var toast: ToastMessage?
    @Published var language: AppLanguage = L.lang
    @Published var showPermissionPrompt = false
    @Published var unreadableBannerDismissed = false
    @Published var promptPermissionBeforeScan: Bool = UserDefaults.standard.object(forKey: "MDSPromptPermission") as? Bool ?? true
    private var pendingScanURL: URL?
    private var didPromptPermissionThisSession = false

    func setPromptPermission(_ on: Bool) {
        promptPermissionBeforeScan = on
        UserDefaults.standard.set(on, forKey: "MDSPromptPermission")
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func continuePendingScan() {
        showPermissionPrompt = false
        if let u = pendingScanURL {
            pendingScanURL = nil
            beginScan(url: u)
        }
    }

    func openSettings() {
        SettingsWindowManager.shared.show(model: self)
    }

    func setLanguage(_ lang: AppLanguage) {
        L.lang = lang
        language = lang
        UserDefaults.standard.set(lang.rawValue, forKey: "MDSLanguage")
        SettingsWindowManager.shared.updateTitle()
    }

    private var scanner: Scanner?
    private var scanToken = 0
    private var didHandleLaunchArguments = false
    private var duplicateToken = 0
    private var lastScanURL: URL?

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        quickLocations = [
            QuickLocation(id: "home", name: "个人目录", icon: "house.fill", path: home),
            QuickLocation(id: "downloads", name: "下载", icon: "arrow.down.circle.fill", path: home + "/Downloads"),
            QuickLocation(id: "desktop", name: "桌面", icon: "menubar.dock.rectangle", path: home + "/Desktop"),
            QuickLocation(id: "documents", name: "文稿", icon: "doc.fill", path: home + "/Documents"),
            QuickLocation(id: "movies", name: "影片", icon: "film.fill", path: home + "/Movies"),
            QuickLocation(id: "pictures", name: "图片", icon: "photo.fill", path: home + "/Pictures"),
            QuickLocation(id: "music", name: "音乐", icon: "music.note", path: home + "/Music"),
            QuickLocation(id: "applications", name: "应用程序", icon: "square.grid.2x2.fill", path: "/Applications"),
            QuickLocation(id: "library", name: "资源库 (~/Library)", icon: "books.vertical.fill", path: home + "/Library")
        ]
        cleanupItems = [
            CleanupItem(title: "用户缓存", path: home + "/Library/Caches", detail: "App 产生的缓存文件，删除后会自动重建", canTrash: true),
            CleanupItem(title: "日志文件", path: home + "/Library/Logs", detail: "诊断与崩溃日志，可安全删除", canTrash: true),
            CleanupItem(title: "Xcode 派生数据", path: home + "/Library/Developer/Xcode/DerivedData", detail: "Xcode 编译中间产物，可安全删除", canTrash: true),
            CleanupItem(title: "Xcode 模拟器缓存", path: home + "/Library/Developer/CoreSimulator/Caches", detail: "模拟器运行时缓存", canTrash: true),
            CleanupItem(title: "废纸篓", path: home + "/.Trash", detail: "清空后不可恢复，请打开废纸篓手动确认", canTrash: false),
            CleanupItem(title: "iOS 设备备份", path: home + "/Library/Application Support/MobileSync/Backup", detail: "旧手机备份往往很大，确认无用后可手动删除", canTrash: false)
        ]
        refreshVolumes()
    }

    /// 支持命令行：MacDirStat --scan <路径> [--view 最大文件|文件类型|重复文件|清理建议|矩形树图]
    func handleLaunchArguments() {
        guard !didHandleLaunchArguments else { return }
        didHandleLaunchArguments = true
        let args = CommandLine.arguments
        let env = ProcessInfo.processInfo.environment
        var scanPath: String?
        if let i = args.firstIndex(of: "--scan"), i + 1 < args.count {
            scanPath = (args[i + 1] as NSString).expandingTildeInPath
        } else if let p = env["MDS_SCAN"], !p.isEmpty {
            scanPath = (p as NSString).expandingTildeInPath
        }
        if let path = scanPath {
            startScan(url: URL(fileURLWithPath: path))
        }
        var modeRaw: String?
        if let i = args.firstIndex(of: "--view"), i + 1 < args.count { modeRaw = args[i + 1] }
        else if let v = env["MDS_VIEW"], !v.isEmpty { modeRaw = v }
        if let raw = modeRaw, let m = ViewMode(rawValue: raw) { viewMode = m }
        let langArg = args.firstIndex(of: "--lang").flatMap { $0 + 1 < args.count ? args[$0 + 1] : nil } ?? env["MDS_LANG"]
        if let ls = langArg, let l = AppLanguage(rawValue: ls) { setLanguage(l) }
    }


    // MARK: - 磁盘卷

    func refreshVolumes() {
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeIsInternalKey, .volumeIsLocalKey, .volumeIsBrowsableKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        var list: [VolumeInfo] = []
        for url in urls {
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            let name = vals.volumeName ?? url.lastPathComponent
            let total = Int64(vals.volumeTotalCapacity ?? 0)
            let free = Int64(vals.volumeAvailableCapacityForImportantUsage ?? 0)
            let internalVol = vals.volumeIsInternal ?? false
            if total <= 0 { continue }
            list.append(VolumeInfo(id: url.path, name: name, path: url.path, total: total, free: free, isInternal: internalVol))
        }
        list.sort { a, b in
            if a.isInternal != b.isInternal { return a.isInternal }
            if a.path == "/" { return true }
            if b.path == "/" { return false }
            return a.name < b.name
        }
        volumes = list
    }

    // MARK: - 扫描

    func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.prompt = L.t("开始分析", "Analyze")
        panel.message = L.t("选择要分析磁盘空间的文件夹或磁盘（只读分析，不会修改任何文件）", "Choose a folder or disk to analyze (read-only; nothing is modified)")
        panel.directoryURL = FileManager.default.homeDirectoryForCurrentUser
        if panel.runModal() == .OK, let url = panel.url {
            startScan(url: url)
        }
    }

    func rescan() {
        if let url = lastScanURL { startScan(url: url) }
    }

    func startScan(url: URL) {
        let std = url.standardizedFileURL
        if promptPermissionBeforeScan && !didPromptPermissionThisSession {
            didPromptPermissionThisSession = true
            pendingScanURL = std
            showPermissionPrompt = true
            return
        }
        beginScan(url: std)
    }

    private func beginScan(url: URL) {
        unreadableBannerDismissed = false
        let std = url.standardizedFileURL
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: std.path, isDirectory: &isDir) else {
            showToast(L.t("路径不存在：", "Path not found: ") + std.path, isError: true)
            return
        }

        scanToken += 1
        let token = scanToken
        duplicateToken += 1
        scanner?.cancel()

        let s = Scanner()
        scanner = s
        lastScanURL = std
        isScanning = true
        progress = ScanProgress(currentPath: std.path)
        scanDuration = 0
        unreadableDirs = 0
        root = nil
        zoomNode = nil
        selection = nil
        hovered = nil
        categoryFilter = nil
        extensionFilter = nil
        extColors = [:]
        expandedIDs = []
        searchText = ""
        searchResults = []
        topFiles = []
        typeStats = []
        extStats = []
        duplicates = []
        isFindingDuplicates = false
        duplicateProgress = 0
        viewMode = .treemap

        let t0 = Date()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let node = s.scan(root: std) { p in
                DispatchQueue.main.async {
                    guard let self, self.scanToken == token else { return }
                    self.progress = p
                }
            }
            DispatchQueue.main.async {
                guard let self, self.scanToken == token else { return }
                self.isScanning = false
                self.scanner = nil
                if s.isCancelled || node == nil { return }
                guard let node else { return }
                self.root = node
                self.zoomNode = node
                self.unreadableDirs = s.errors
                self.scanDuration = Date().timeIntervalSince(t0)
                self.dataVersion += 1
                self.rebuildStats()
                self.expandToDepth(1)
            }
        }
    }

    func cancelScan() {
        guard isScanning else { return }
        scanner?.cancel()
        scanner = nil
        scanToken += 1
        isScanning = false
        showToast(L.t("已取消扫描", "Scan cancelled"))
    }

    // MARK: - 选择 / 缩放 / 导航

    func select(_ node: FileNode?) {
        selection = node
        if let node {
            var cur = node.parent
            while let c = cur {
                if expandedIDs.contains(c.id) { break }  // 祖先已展开则子层链路必可见（除新分支外仍保险）
                expandedIDs.insert(c.id)
                cur = c.parent
            }
        }
    }

    func zoomInto(_ node: FileNode) {
        guard node.isDirectory, let root else { return }
        // 只能放大到当前扫描树内的节点
        var cur: FileNode? = node
        var inside = false
        while let c = cur {
            if c.id == root.id { inside = true; break }
            cur = c.parent
        }
        guard inside else { return }
        zoomNode = node
        // 展开祖先节点，让目录树同步定位到当前放大位置
        cur = node
        while let n = cur {
            expandedIDs.insert(n.id)
            cur = n.parent
        }
        viewMode = .treemap
    }

    func setZoom(_ node: FileNode) {
        zoomNode = node
    }

    func zoomOut() {
        guard let z = zoomNode, let p = z.parent else { return }
        zoomNode = p
    }

    func hover(_ node: FileNode?) {
        if hovered?.id != node?.id { hovered = node }
    }

    func applyFilter(_ cat: FileCategory?) {
        categoryFilter = cat
        if cat != nil { extensionFilter = nil; viewMode = .treemap }
    }

    func applyExtensionFilter(_ ext: String?) {
        if extensionFilter == ext {
            extensionFilter = nil
        } else {
            extensionFilter = ext
            categoryFilter = nil
        }
    }

    func colorFor(ext: String, fallback: FileCategory) -> NSColor {
        return extColors[ext] ?? fallback.color
    }

    func toggleExpanded(_ node: FileNode) {
        if expandedIDs.contains(node.id) {
            expandedIDs.remove(node.id)
        } else {
            expandedIDs.insert(node.id)
        }
    }

    func expandToDepth(_ maxDepth: Int) {
        guard let root else { return }
        var out = Set<UUID>()
        func walk(_ n: FileNode, _ d: Int) {
            guard d <= maxDepth else { return }
            if n.isDirectory { out.insert(n.id) }
            for c in n.children { walk(c, d + 1) }
        }
        walk(root, 0)
        expandedIDs = out
    }

    func reveal(_ node: FileNode) {
        let url = node.url
        if FileManager.default.fileExists(atPath: url.path) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            let parent = url.deletingLastPathComponent()
            if FileManager.default.fileExists(atPath: parent.path) {
                NSWorkspace.shared.open(parent)
            } else {
                showToast(L.t("文件已不存在", "The file no longer exists"), isError: true)
            }
        }
    }

    func openInFinder(_ path: String) {
        let url = URL(fileURLWithPath: path)
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open(url)
        } else {
            showToast(L.t("目录不存在：", "Folder not found: ") + abbreviatePath(path), isError: true)
        }
    }

    func copyPath(_ node: FileNode) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(node.path, forType: .string)
        showToast(L.t("已复制路径", "Path copied"))
    }

    // MARK: - 统计

    func rebuildStats() {
        guard let root else { return }
        var files: [FileNode] = []
        var stack: [FileNode] = [root]
        var extMap: [String: (size: Int64, count: Int, cat: FileCategory)] = [:]
        var catMap: [FileCategory: (size: Int64, count: Int)] = [:]

        while let n = stack.popLast() {
            if n.isDirectory {
                for c in n.children { stack.append(c) }
            } else {
                files.append(n)
                let key = n.ext.isEmpty ? "无扩展名" : n.ext
                var e = extMap[key] ?? (0, 0, n.category)
                e.size += n.size
                e.count += 1
                extMap[key] = e
                var c = catMap[n.category] ?? (0, 0)
                c.size += n.size
                c.count += 1
                catMap[n.category] = c
            }
        }

        topFiles = Array(files.sorted { $0.size > $1.size }.prefix(300))
        let sortedExts = extMap.map { (key: $0.key, cat: $0.value.cat, size: $0.value.size, count: $0.value.count) }
            .sorted { $0.size > $1.size }
        var map: [String: NSColor] = [:]
        var stats: [ExtensionStat] = []
        for (i, item) in sortedExts.enumerated() {
            // 前 40 种扩展名使用独立色板颜色；更靠后的扩展名复用色板但色块较小，图例色块始终与树图一致
            let c = ExtensionPalette.colors[i % ExtensionPalette.colors.count]
            map[item.key] = c
            stats.append(ExtensionStat(ext: item.key, category: item.cat, size: item.size, count: item.count, color: c))
        }
        extColors = map
        extStats = stats
        typeStats = catMap.map { TypeStat(category: $0.key, size: $0.value.size, count: $0.value.count) }
            .sorted { $0.size > $1.size }
    }

    // MARK: - 搜索

    private func performSearch() {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty, let root else {
            searchResults = []
            return
        }
        var res: [FileNode] = []
        var stack: [FileNode] = [root]
        while let n = stack.popLast() {
            if n.isTrashed { continue }
            if n.name.localizedCaseInsensitiveContains(q) { res.append(n) }
            if n.isDirectory {
                for c in n.children { stack.append(c) }
            }
        }
        searchResults = Array(res.sorted { $0.size > $1.size }.prefix(500))
    }

    // MARK: - 废纸篓（安全删除）

    /// 只允许把用户自己的文件/文件夹移到废纸篓；系统位置、主目录本身、~/Library 等一律拒绝。
    func canTrash(_ node: FileNode) -> Bool {
        if node.isTrashed { return false }
        let path = node.path
        let comps = node.url.pathComponents
        // 清理建议里临时构造的子项（parent 为 nil）：要求路径足够深，例如 ~/Library/Caches/xxx
        if node.parent == nil && !node.isRoot { return comps.count >= 5 }
        if comps.count < 3 { return false }

        let protectedPrefixes = ["/System", "/usr", "/bin", "/sbin", "/private", "/Library", "/cores", "/dev", "/Network", "/opt"]
        for p in protectedPrefixes where path == p || path.hasPrefix(p + "/") { return false }
        if path == "/Applications" || path.hasPrefix("/Applications/Utilities") { return false }

        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let protectedExact: Set<String> = [
            "/", home, "/Users", "/Users/Shared", "/Applications",
            home + "/Library", home + "/Applications",
            home + "/Library/Application Support", home + "/Library/Containers",
            home + "/Library/Group Containers", home + "/Library/Keychains",
            home + "/Library/Preferences", home + "/Library/Developer"
        ]
        if protectedExact.contains(path) { return false }
        return true
    }

    func requestTrash(_ nodes: [FileNode], title: String? = nil, customMessage: String? = nil) {
        let valid = nodes.filter { canTrash($0) && FileManager.default.fileExists(atPath: $0.path) }
        guard !valid.isEmpty else {
            showToast(L.t("所选项目受系统保护或已不存在，无法移到废纸篓", "The selected items are protected by the system or no longer exist"), isError: true)
            return
        }
        let total = valid.reduce(0) { $0 + $1.size }
        var msg = customMessage ?? ""
        if msg.isEmpty {
            msg = L.t("将把以下 \(valid.count) 项（共 \(formatBytes(total))）移到废纸篓：\n\n",
                      "The following \(valid.count) item(s) (\(formatBytes(total)) total) will be moved to the Trash:\n\n")
            for n in valid.prefix(6) {
                msg += "• \(n.name.isEmpty ? n.path : n.name) (\(formatBytes(n.size)))\n"
            }
            if valid.count > 6 { msg += L.t("… 以及另外 \(valid.count - 6) 项\n", "… and \(valid.count - 6) more\n") }
            msg += L.t("\n移到废纸篓后仍可从废纸篓恢复，不会立即永久删除。",
                       "\nItems can be restored from the Trash. They will not be permanently deleted now.")
        }
        trashRequest = TrashRequest(nodes: valid, title: title ?? L.t("移到废纸篓？", "Move to Trash?"), message: msg)
    }

    func confirmTrash(_ req: TrashRequest) {
        var trashed: [FileNode] = []
        var failed = 0
        var freed: Int64 = 0

        for node in req.nodes {
            guard canTrash(node) else { failed += 1; continue }
            guard FileManager.default.fileExists(atPath: node.path) else { failed += 1; continue }
            do {
                try FileManager.default.trashItem(at: node.url, resultingItemURL: nil)
                node.isTrashed = true
                if node.parent != nil { removeFromTree(node) }
                trashed.append(node)
                freed += node.size
            } catch {
                failed += 1
            }
        }

        guard !trashed.isEmpty else {
            showToast(L.t("无法移到废纸篓（可能没有权限）", "Could not move to Trash (permission may be required)"), isError: true)
            return
        }

        let ids = Set(trashed.map { $0.id })
        // 同步更新重复文件列表
        duplicates = duplicates.compactMap { g in
            let left = g.files.filter { !ids.contains($0.id) && !$0.isTrashed }
            guard left.count >= 2 else { return nil }
            return DuplicateGroup(size: left[0].size, files: left)
        }
        if selection?.isTrashed == true { selection = nil }

        // 刷新受影响的清理建议体积
        var affected: [UUID] = []
        for item in cleanupItems {
            if let _ = item.size {
                let prefix = item.path.hasSuffix("/") ? item.path : item.path + "/"
                if trashed.contains(where: { $0.path.hasPrefix(prefix) }) {
                    affected.append(item.id)
                }
            }
        }

        dataVersion += 1
        rebuildStats()

        var text = L.t("已移到废纸篓：\(trashed.count) 项，释放 \(formatBytes(freed))（可在废纸篓中恢复）",
                       "Moved \(trashed.count) item(s) to Trash, freeing \(formatBytes(freed)) (recoverable from Trash)")
        if failed > 0 { text += L.t("；\(failed) 项失败", "; \(failed) failed") }
        showToast(text, isError: failed > 0)

        if !affected.isEmpty { rescanCleanup(ids: affected) }
    }

    private func removeFromTree(_ node: FileNode) {
        guard let parent = node.parent else { return }
        if let idx = parent.children.firstIndex(where: { $0.id == node.id }) {
            parent.children.remove(at: idx)
        }
        let removedFiles = node.fileCount
        let removedDirs = node.isDirectory ? node.dirCount + 1 : 0
        let removedSize = node.size
        let removedAlloc = node.allocated

        var cur: FileNode? = parent
        while let c = cur {
            c.size = max(c.size - removedSize, 0)
            c.allocated = max(c.allocated - removedAlloc, 0)
            c.fileCount = max(c.fileCount - removedFiles, 0)
            c.dirCount = max(c.dirCount - removedDirs, 0)
            cur = c.parent
        }

        if let sel = selection {
            var c: FileNode? = sel
            while let n = c {
                if n.id == node.id { selection = nil; break }
                c = n.parent
            }
        }
        if let z = zoomNode {
            var c: FileNode? = z
            while let n = c {
                if n.id == node.id { zoomNode = root; break }
                c = n.parent
            }
        }
        // 被删节点可能仍被搜索/重复列表引用
        searchResults.removeAll { $0.id == node.id }
    }

    // MARK: - 重复文件

    static func directorySize(_ url: URL) -> Int64? {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { return nil }
        guard isDir.boolValue else {
            let v = try? url.resourceValues(forKeys: [.fileSizeKey])
            return Int64(v?.fileSize ?? 0)
        }
        // 目录不可读（如受 TCC 保护）时返回 nil，避免误报为 0
        guard (try? FileManager.default.contentsOfDirectory(atPath: url.path)) != nil else { return nil }
        var total: Int64 = 0
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey]
        guard let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys), options: [], errorHandler: { _, _ in true }) else { return nil }
        for case let u as URL in en {
            if let v = try? u.resourceValues(forKeys: keys), v.isRegularFile == true, v.isSymbolicLink != true {
                total += Int64(v.fileSize ?? 0)
            }
        }
        return total
    }

    private static func hashFile(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        do {
            while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
                hasher.update(data: chunk)
            }
        } catch {
            return nil
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    func findDuplicates() {
        guard let root, !isFindingDuplicates else { return }
        duplicateToken += 1
        let token = duplicateToken
        isFindingDuplicates = true
        duplicateProgress = 0
        duplicateCandidates = 0
        duplicateScanned = 0
        duplicates = []

        let rootNode = root
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            // 1. 收集 >= 64KB 的文件并按大小分组
            var bySize: [Int64: [FileNode]] = [:]
            var stack: [FileNode] = [rootNode]
            while let n = stack.popLast() {
                if n.isTrashed { continue }
                if n.isDirectory {
                    for c in n.children { stack.append(c) }
                } else if n.size >= 65536 {
                    bySize[n.size, default: []].append(n)
                }
            }
            let candidates: [FileNode] = bySize.values.filter { $0.count > 1 }.flatMap { $0 }
            let total = max(candidates.count, 1)

            DispatchQueue.main.async {
                guard let self, self.duplicateToken == token else { return }
                self.duplicateCandidates = candidates.count
            }

            // 2. 对候选文件计算 SHA-256
            var byHash: [String: [FileNode]] = [:]
            for (i, f) in candidates.enumerated() {
                if Task.isCancelled { break }
                if let h = AppModel.hashFile(f.url) {
                    byHash[h, default: []].append(f)
                }
                if i % 8 == 0 {
                    let prog = Double(i + 1) / Double(total)
                    DispatchQueue.main.async {
                        guard let self, self.duplicateToken == token else { return }
                        self.duplicateProgress = prog
                        self.duplicateScanned = i + 1
                    }
                }
            }

            var groups: [DuplicateGroup] = []
            for (_, files) in byHash where files.count > 1 {
                let sorted = files.sorted { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
                guard let first = sorted.first, first.size > 0 else { continue }
                groups.append(DuplicateGroup(size: first.size, files: sorted))
            }
            groups.sort { $0.wasted > $1.wasted }

            DispatchQueue.main.async {
                guard let self, self.duplicateToken == token else { return }
                self.duplicates = groups
                self.isFindingDuplicates = false
                self.duplicateProgress = 1
            }
        }
    }

    func cancelDuplicateSearch() {
        guard isFindingDuplicates else { return }
        duplicateToken += 1
        isFindingDuplicates = false
        showToast(L.t("已取消查找重复文件", "Duplicate search cancelled"))
    }

    // MARK: - 清理建议

    func scanCleanup() {
        guard !isScanningCleanup else { return }
        isScanningCleanup = true
        for i in cleanupItems.indices {
            cleanupItems[i].scanning = true
            cleanupItems[i].size = nil
        }
        let items = cleanupItems
        DispatchQueue.global(qos: .utility).async { [weak self] in
            for item in items {
                let size = AppModel.directorySize(URL(fileURLWithPath: item.path))
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let idx = self.cleanupItems.firstIndex(where: { $0.id == item.id }) {
                        self.cleanupItems[idx].size = size
                        self.cleanupItems[idx].scanning = false
                        self.cleanupItems[idx].exists = size != nil
                    }
                }
            }
            DispatchQueue.main.async { self?.isScanningCleanup = false }
        }
    }

    private func rescanCleanup(ids: [UUID]) {
        let items = cleanupItems.filter { ids.contains($0.id) }
        for item in items {
            if let idx = cleanupItems.firstIndex(where: { $0.id == item.id }) {
                cleanupItems[idx].scanning = true
                cleanupItems[idx].size = nil
            }
        }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            for item in items {
                let size = AppModel.directorySize(URL(fileURLWithPath: item.path))
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let idx = self.cleanupItems.firstIndex(where: { $0.id == item.id }) {
                        self.cleanupItems[idx].size = size
                        self.cleanupItems[idx].scanning = false
                        self.cleanupItems[idx].exists = size != nil
                    }
                }
            }
        }
    }

    /// 把某个缓存目录里的所有子项移到废纸篓（目录本身保留，系统会自动重建内容）
    func requestCleanupTrash(_ item: CleanupItem) {
        guard item.canTrash else { return }
        let url = URL(fileURLWithPath: item.path)
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey, .totalFileAllocatedSizeKey, .contentModificationDateKey, .isPackageKey]
        let kids = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: Array(keys), options: [])) ?? []
        guard !kids.isEmpty else {
            showToast(L.t("「\(item.displayTitle)」里没有可清理的内容", "There is nothing to clean in \"\(item.displayTitle)\""))
            return
        }
        var nodes: [FileNode] = []
        for k in kids {
            let vals = try? k.resourceValues(forKeys: keys)
            let isDir = vals?.isDirectory ?? false
            let n = FileNode(name: k.lastPathComponent, path: k.path, url: k, isDirectory: isDir, isPackage: vals?.isPackage ?? false, modified: vals?.contentModificationDate, parent: nil)
            if isDir {
                let s = AppModel.directorySize(k) ?? 0
                n.size = s
                n.allocated = s
            } else {
                n.size = Int64(vals?.fileSize ?? 0)
                n.allocated = Int64(vals?.totalFileAllocatedSize ?? 0)
            }
            n.fileCount = 1
            nodes.append(n)
        }
        let total = nodes.reduce(0) { $0 + $1.size }
        let msg = L.t("将把「\(item.displayTitle)」中的 \(nodes.count) 项内容（约 \(formatBytes(total))）移到废纸篓。\n\n缓存/日志删除后系统或 App 会自动重建，不影响你的个人文件；如有正在运行的 App 占用文件，个别项可能失败，可稍后重试。\n\n所有内容都会先进入废纸篓，可随时恢复。",
                      "This will move \(nodes.count) item(s) (about \(formatBytes(total))) inside \"\(item.displayTitle)\" to the Trash.\n\nCaches and logs are recreated automatically and your personal files are not affected. Files in use by running apps may be skipped.\n\nEverything goes to the Trash first and can be restored.")
        requestTrash(nodes, title: L.t("清空「\(item.displayTitle)」？", "Empty \"\(item.displayTitle)\"?"), customMessage: msg)
    }

    // MARK: - 提示

    func showToast(_ text: String, isError: Bool = false) {
        let t = ToastMessage(text: text, isError: isError)
        toast = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) { [weak self] in
            if self?.toast?.id == t.id { self?.toast = nil }
        }
    }
}
