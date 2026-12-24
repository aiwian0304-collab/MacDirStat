import Foundation

/// 只读的磁盘扫描器：不跟随符号链接、不修改任何文件、可随时取消。
final class Scanner: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    /// 扫描过程中累计的错误/无权限目录数
    private(set) var errors = 0

    private var progress = ScanProgress()
    private var lastReport: CFAbsoluteTime = 0
    private var progressHandler: ((ScanProgress) -> Void)?

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    private static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isSymbolicLinkKey, .fileSizeKey,
        .totalFileAllocatedSizeKey, .contentModificationDateKey, .isPackageKey
    ]

    /// 扫描根目录为 "/" 时跳过这些位置（避免重复统计数据卷 / 其它已挂载卷）
    private static let rootSkipPaths: Set<String> = [
        "/System/Volumes", "/Volumes", "/dev", "/net", "/cores", "/home"
    ]

    /// 扫描一个文件或文件夹，返回构建好的树；被取消时返回 nil。
    func scan(root: URL, onProgress: @escaping (ScanProgress) -> Void) -> FileNode? {
        progressHandler = onProgress
        progress = ScanProgress(currentPath: root.path)
        errors = 0
        lastReport = 0
        let node = build(url: root, parent: nil, isRoot: true)
        if isCancelled { return nil }
        progress.currentPath = root.path
        progress.errors = errors
        onProgress(progress)
        return node
    }

    private func report(path: String) {
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastReport >= 0.08 {
            lastReport = now
            progress.currentPath = path
            progress.errors = errors
            progressHandler?(progress)
        }
    }

    private func build(url: URL, parent: FileNode?, isRoot: Bool) -> FileNode? {
        if isCancelled { return nil }

        let path = url.path
        let rawName = url.lastPathComponent
        let name = rawName.isEmpty ? path : rawName

        guard let vals = try? url.resourceValues(forKeys: Self.keys) else {
            errors += 1
            progress.errors = errors
            return nil
        }

        // 符号链接：只统计链接本身以外的内容，绝不跟随，避免循环和重复计数
        if vals.isSymbolicLink == true { return nil }

        let isDir = vals.isDirectory ?? false
        let modified = vals.contentModificationDate

        if !isDir {
            let size = Int64(vals.fileSize ?? 0)
            let alloc = Int64(vals.totalFileAllocatedSize ?? vals.fileSize ?? 0)
            let node = FileNode(name: name, path: path, url: url, isDirectory: false, isPackage: false, modified: modified, parent: parent)
            node.size = size
            node.allocated = alloc
            progress.files += 1
            progress.bytes += size
            report(path: path)
            return node
        }

        let isPackage = vals.isPackage ?? false
        let node = FileNode(name: name, path: path, url: url, isDirectory: true, isPackage: isPackage, modified: modified, parent: parent)
        node.isRoot = isRoot
        progress.dirs += 1
        report(path: path)

        if isCancelled { return nil }

        let entries: [URL]
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: url,
                includingPropertiesForKeys: Array(Self.keys),
                options: []
            )
        } catch {
            // 无权限 / 已被移除：记录并当作空目录继续
            errors += 1
            progress.errors = errors
            return node
        }

        let skipSet = (isRoot && path == "/") ? Self.rootSkipPaths : []
        var kids: [FileNode] = []
        kids.reserveCapacity(entries.count)

        for entry in entries {
            if isCancelled { break }
            if !skipSet.isEmpty && skipSet.contains(entry.path) { continue }
            if let child = build(url: entry, parent: node, isRoot: false) {
                kids.append(child)
            }
        }

        kids.sort { $0.size > $1.size }
        node.children = kids
        var total: Int64 = 0
        var alloc: Int64 = 0
        var files = 0
        var dirs = 0
        for k in kids {
            total += k.size
            alloc += k.allocated
            files += k.fileCount
            if k.isDirectory {
                dirs += k.dirCount + 1
            }
        }
        node.size = total
        node.allocated = alloc
        node.fileCount = files
        node.dirCount = dirs
        return node
    }
}
