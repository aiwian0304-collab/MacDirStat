import Foundation

/// 只读的磁盘扫描器：不跟随符号链接、不修改任何文件、可随时取消。
final class Scanner: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    /// 扫描过程中累计的错误/无权限目录数
    private(set) var errors = 0
    /// 因别名/重复挂载（如 APFS firmlink、.nofollow）而跳过的重复目录数
    private(set) var skippedAliases = 0

    /// 已访问目录的 (设备号, inode) 集合：保证同一目录无论通过多少条路径到达都只统计一次
    private struct DirIdentity: Hashable {
        let dev: UInt64
        let ino: UInt64
    }
    private var visitedDirs = Set<DirIdentity>()
    private var scanRootPath = "/"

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

    /// 系统挂载容器：当扫描目标不是它们本身时跳过，避免把数据卷 / 其他挂载卷重复统计
    private static let systemMountSkip: Set<String> = [
        "/System/Volumes", "/Volumes", "/dev", "/net", "/cores", "/home"
    ]

    /// APFS / firmlink 合成的隐藏锚点目录（如 /.nofollow 会镜像整个根命名空间）
    private static let syntheticAnchorNames: Set<String> = [
        ".nofollow", ".resolve", ".vol", ".file"
    ]

    /// 去掉目录 URL 常见的尾部斜杠（根目录 "/" 保留）
    private func cleanPath(_ p: String) -> String {
        var s = p
        while s.count > 1 && s.hasSuffix("/") { s.removeLast() }
        return s
    }

    private func dirIdentity(of path: String) -> DirIdentity? {
        var st = stat()
        guard stat(path, &st) == 0 else { return nil }
        return DirIdentity(dev: UInt64(st.st_dev), ino: UInt64(st.st_ino))
    }

    /// 扫描一个文件或文件夹，返回构建好的树；被取消时返回 nil。
    func scan(root: URL, onProgress: @escaping (ScanProgress) -> Void) -> FileNode? {
        progressHandler = onProgress
        progress = ScanProgress(currentPath: root.path)
        errors = 0
        skippedAliases = 0
        visitedDirs = []
        scanRootPath = cleanPath(root.standardizedFileURL.path)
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

        let path = cleanPath(url.path)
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

        // 目录身份去重：同一个目录通过 firmlink / 挂载别名 / 隐藏锚点被多次到达时只统计第一次
        if let id = dirIdentity(of: path) {
            if visitedDirs.contains(id) {
                skippedAliases += 1
                return nil
            }
            visitedDirs.insert(id)
        }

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

        var kids: [FileNode] = []
        kids.reserveCapacity(entries.count)

        for entry in entries {
            if isCancelled { break }
            let childPath = cleanPath(entry.path)
            let childName = entry.lastPathComponent
            // 跳过 APFS 合成锚点（/.nofollow 等会镜像整个根目录导致重复计数）
            if Self.syntheticAnchorNames.contains(childName) { continue }
            // 跳过系统挂载容器（扫描目标本身除外），避免数据卷 / DMG / 快照重复统计
            if Self.systemMountSkip.contains(childPath) && childPath != scanRootPath { continue }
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
