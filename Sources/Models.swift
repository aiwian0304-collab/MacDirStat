import Foundation
import AppKit

// MARK: - 文件类型分类

enum FileCategory: String, CaseIterable, Identifiable {
    case video = "视频"
    case audio = "音频"
    case image = "图片"
    case document = "文档"
    case archive = "压缩包"
    case code = "代码"
    case app = "应用程序"
    case diskImage = "磁盘镜像"
    case font = "字体"
    case database = "数据库"
    case system = "缓存/日志"
    case other = "其他"

    var id: String { rawValue }

    var colorHex: UInt32 {
        switch self {
        case .video: return 0xE05A47
        case .audio: return 0xF2994A
        case .image: return 0x4CAF7A
        case .document: return 0x4A90D9
        case .archive: return 0x9B6BD6
        case .code: return 0x2FB8B0
        case .app: return 0xE8C547
        case .diskImage: return 0x7F8CFF
        case .font: return 0xD98CB3
        case .database: return 0xA3B18A
        case .system: return 0x7D8590
        case .other: return 0x5C6B7A
        }
    }

    var color: NSColor {
        let r = CGFloat((colorHex >> 16) & 0xFF) / 255.0
        let g = CGFloat((colorHex >> 8) & 0xFF) / 255.0
        let b = CGFloat(colorHex & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    /// 单元格上文字的颜色（按背景亮度自动选黑/白）
    var labelColor: NSColor {
        let r = CGFloat((colorHex >> 16) & 0xFF) / 255.0
        let g = CGFloat((colorHex >> 8) & 0xFF) / 255.0
        let b = CGFloat(colorHex & 0xFF) / 255.0
        let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return lum > 0.52
            ? NSColor(srgbRed: 0.07, green: 0.07, blue: 0.09, alpha: 0.88)
            : NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.93)
    }

    var iconName: String {
        switch self {
        case .video: return "film"
        case .audio: return "music.note"
        case .image: return "photo"
        case .document: return "doc.text"
        case .archive: return "archivebox"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .app: return "app.badge"
        case .diskImage: return "opticaldisc"
        case .font: return "textformat"
        case .database: return "cylinder"
        case .system: return "gearshape"
        case .other: return "doc"
        }
    }

    private static let videoExts: Set<String> = ["mp4", "mov", "m4v", "avi", "mkv", "wmv", "flv", "webm", "mpg", "mpeg", "3gp", "ts", "m2ts", "rmvb", "vob", "asf", "f4v"]
    private static let audioExts: Set<String> = ["mp3", "wav", "aac", "flac", "m4a", "ogg", "wma", "aiff", "aif", "alac", "mid", "midi", "opus", "caf", "amr"]
    private static let imageExts: Set<String> = ["jpg", "jpeg", "png", "gif", "bmp", "tiff", "tif", "heic", "heif", "webp", "raw", "cr2", "cr3", "nef", "arw", "dng", "psd", "ai", "svg", "ico", "icns", "tga", "exr"]
    private static let documentExts: Set<String> = ["pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "txt", "rtf", "rtfd", "pages", "numbers", "keynote", "md", "markdown", "csv", "epub", "mobi", "odt", "ods", "odp", "log", "tex"]
    private static let archiveExts: Set<String> = ["zip", "rar", "7z", "tar", "gz", "bz2", "xz", "tgz", "cab", "lz4", "zst", "jar", "war", "pkg", "xip", "sit", "sitx", "cpio", "deb", "rpm"]
    private static let codeExts: Set<String> = ["swift", "m", "mm", "h", "hh", "hpp", "c", "cc", "cpp", "cs", "java", "kt", "kts", "py", "rb", "js", "mjs", "cjs", "ts", "tsx", "jsx", "json", "xml", "html", "htm", "css", "scss", "sass", "less", "sh", "bash", "zsh", "go", "rs", "php", "sql", "yaml", "yml", "toml", "lock", "plist", "xib", "storyboard", "gradle", "properties", "vue", "svelte", "dart", "lua", "r", "scala", "asm", "s", "def", "modulemap", "pbxproj", "xcworkspacedata", "xcscheme", "entitlements", "strings", "xcconfig", "xctestplan", "gitignore", "editorconfig"]
    private static let appExts: Set<String> = ["app", "appex", "framework", "bundle", "kext", "xpc", "plugin", "prefpane", "qlgenerator", "mdimporter", "saver", "appclip"]
    private static let diskImageExts: Set<String> = ["dmg", "iso", "img", "vmdk", "vdi", "sparseimage", "sparsebundle", "toast", "bin", "cue", "vhd", "vhdx", "qcow2"]
    private static let fontExts: Set<String> = ["ttf", "otf", "ttc", "woff", "woff2", "dfont", "pfb", "pfa"]
    private static let databaseExts: Set<String> = ["db", "sqlite", "sqlite3", "sqlite-wal", "sqlite-shm", "realm", "mdb", "accdb", "ldb", "leveldb", "coredata", "db-wal", "db-shm", "ndf", "mdf"]
    private static let systemExts: Set<String> = ["log", "cache", "tmp", "temp", "dylib", "so", "a", "o", "pid", "sock", "ds_store", "plist", "pch", "gch", "bc", "swp", "bak", "old", "crash", "ips", "diag", "spin", "tracev3", "dSYM"]

    static func classify(ext: String, isDirectory: Bool, isPackage: Bool) -> FileCategory {
        if isDirectory {
            if isPackage {
                if appExts.contains(ext) { return .app }
                if ext == "photoslibrary" || ext == "photolibrary" { return .image }
                if ext == "logicx" || ext == "band" || ext == "garageband" { return .audio }
                if ext == "fcpbundle" || ext == "imovielibrary" || ext == "theater" { return .video }
                return .other
            }
            return .other
        }
        if ext.isEmpty { return .other }
        if videoExts.contains(ext) { return .video }
        if audioExts.contains(ext) { return .audio }
        if imageExts.contains(ext) { return .image }
        if archiveExts.contains(ext) { return .archive }
        if diskImageExts.contains(ext) { return .diskImage }
        if fontExts.contains(ext) { return .font }
        if databaseExts.contains(ext) { return .database }
        if appExts.contains(ext) { return .app }
        if codeExts.contains(ext) { return .code }
        if documentExts.contains(ext) { return .document }
        if systemExts.contains(ext) { return .system }
        return .other
    }
}

// MARK: - 文件树节点

final class FileNode: Identifiable, @unchecked Sendable {
    let id = UUID()
    let name: String
    let path: String
    let url: URL
    let isDirectory: Bool
    let isPackage: Bool
    let ext: String
    let category: FileCategory
    let modified: Date?
    weak var parent: FileNode?
    var children: [FileNode] = []
    var size: Int64 = 0
    var allocated: Int64 = 0
    var fileCount: Int = 0
    var dirCount: Int = 0
    var isRoot: Bool = false
    var isTrashed: Bool = false

    init(name: String, path: String, url: URL, isDirectory: Bool, isPackage: Bool, modified: Date?, parent: FileNode?) {
        self.name = name
        self.path = path
        self.url = url
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.modified = modified
        self.parent = parent
        let e = url.pathExtension.lowercased()
        self.ext = e
        self.category = FileCategory.classify(ext: e, isDirectory: isDirectory, isPackage: isPackage)
        if !isDirectory { self.fileCount = 1 }
    }
}

// MARK: - 统计 / 列表模型

struct ScanProgress: Sendable {
    var currentPath: String = ""
    var files: Int = 0
    var dirs: Int = 0
    var bytes: Int64 = 0
    var errors: Int = 0
}

struct ExtensionStat: Identifiable {
    let ext: String
    let category: FileCategory
    let size: Int64
    let count: Int
    let color: NSColor
    var id: String { ext }
    var displayExt: String { ext == "无扩展名" ? L.t("无扩展名", "No extension") : "." + ext }
}

/// 经典 WinDirStat 风格的高辨识度色板：每种主要扩展名分配一种独立、鲜明的颜色
enum ExtensionPalette {
    static let hexColors: [UInt32] = [
        0x3B82F6, // 蓝
        0xEF4444, // 红
        0x22C55E, // 绿
        0xF59E0B, // 琥珀
        0xA855F7, // 紫
        0x06B6D4, // 青
        0xEC4899, // 品红
        0x84CC16, // 黄绿
        0x6366F1, // 靛蓝
        0xF97316, // 橙
        0x14B8A6, // 松石绿
        0xEAB308, // 金黄
        0x8B5CF6, // 紫罗兰
        0x10B981, // 翠绿
        0xF43F5E, // 玫红
        0x0EA5E9, // 天蓝
        0xD946EF, // 洋紫
        0x65A30D, // 橄榄绿
        0xFB923C, // 浅橙
        0x4F46E5, // 深靛
        0xDC2626, // 深红
        0x059669, // 深翡翠
        0x0284C7, // 深海蓝
        0xCA8A04, // 芥末黄
        0x9333EA, // 深紫
        0xDB2777, // 深粉
        0x7C3AED, // 紫
        0x16A34A, // 草绿
        0x2563EB, // 宝蓝
        0xEA580C, // 焦橙
        0x0891B2, // 青蓝
        0xC026D3, // 紫红
        0x4ADE80, // 嫩绿
        0x60A5FA, // 浅蓝
        0xFACC15, // 明黄
        0xFB7185, // 珊瑚粉
        0xA3E635, // 青柠
        0x2DD4BF, // 薄荷青
        0x94A3B8, // 灰蓝
        0x64748B  // 石板灰
    ]

    static let colors: [NSColor] = hexColors.map { hex in
        let r = CGFloat((hex >> 16) & 0xFF) / 255.0
        let g = CGFloat((hex >> 8) & 0xFF) / 255.0
        let b = CGFloat(hex & 0xFF) / 255.0
        return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
    }

    static func labelColor(on color: NSColor) -> NSColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.usingColorSpace(.sRGB)?.getRed(&r, green: &g, blue: &b, alpha: &a)
        let lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
        return lum > 0.56 ? NSColor(white: 0.08, alpha: 1) : NSColor(white: 1, alpha: 1)
    }
}

struct TypeStat: Identifiable {
    let category: FileCategory
    let size: Int64
    let count: Int
    var id: String { category.rawValue }
}

struct DuplicateGroup: Identifiable {
    let id = UUID()
    let size: Int64
    var files: [FileNode]
    var wasted: Int64 { size * Int64(max(files.count - 1, 0)) }
}

struct CleanupItem: Identifiable {
    let id = UUID()
    let title: String
    let path: String
    let detail: String
    let canTrash: Bool
    var size: Int64? = nil
    var scanning: Bool = false
    var exists: Bool = true
    var icon: String {
        switch title {
        case "用户缓存": return "shippingbox"
        case "日志文件": return "doc.text.magnifyingglass"
        case "Xcode 派生数据": return "hammer"
        case "Xcode 模拟器缓存": return "iphone"
        case "废纸篓": return "trash"
        case "iOS 设备备份": return "externaldrive.badge.icloud"
        default: return "folder"
        }
    }
}

struct VolumeInfo: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let total: Int64
    let free: Int64
    let isInternal: Bool
    var used: Int64 { max(total - free, 0) }
}

struct TrashRequest: Identifiable {
    let id = UUID()
    let nodes: [FileNode]
    let title: String
    let message: String
    var totalSize: Int64 { nodes.reduce(0) { $0 + $1.size } }
}

struct ToastMessage: Identifiable {
    let id = UUID()
    let text: String
    let isError: Bool
}

// MARK: - 格式化工具

func formatBytes(_ bytes: Int64) -> String {
    let neg = bytes < 0
    let v = Double(abs(bytes))
    if v < 1024 { return (neg ? "-" : "") + "\(Int(v)) B" }
    let units = ["KB", "MB", "GB", "TB", "PB"]
    var value = v / 1024
    var idx = 0
    while value >= 1024 && idx < units.count - 1 {
        value /= 1024
        idx += 1
    }
    let s: String
    if value >= 100 { s = String(format: "%.0f %@", value, units[idx]) }
    else if value >= 10 { s = String(format: "%.1f %@", value, units[idx]) }
    else { s = String(format: "%.2f %@", value, units[idx]) }
    return (neg ? "-" : "") + s
}

private let countFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.usesGroupingSeparator = true
    return f
}()

func formatCount(_ n: Int) -> String {
    countFormatter.string(from: NSNumber(value: n)) ?? "\(n)"
}

private let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f
}()

func formatDate(_ d: Date) -> String {
    dateFormatter.string(from: d)
}

func abbreviatePath(_ path: String) -> String {
    let home = FileManager.default.homeDirectoryForCurrentUser.path
    if path == home { return "~" }
    if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
    return path
}

func parentPath(of node: FileNode) -> String {
    let p = (node.path as NSString).deletingLastPathComponent
    return abbreviatePath(p.isEmpty ? "/" : p)
}
