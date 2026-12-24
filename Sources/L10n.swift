import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case zh = "zh"
    case en = "en"

    var id: String { rawValue }
    var nativeName: String { self == .zh ? "简体中文" : "English" }
}

/// 轻量运行时语言工具：L.lang 与 AppModel.language 保持同步，切换后所有视图立即重绘。
enum L {
    static var lang: AppLanguage = {
        if let s = UserDefaults.standard.string(forKey: "MDSLanguage"), let v = AppLanguage(rawValue: s) {
            return v
        }
        return .en  // 默认英文，用户可在设置中手动切换中文（手动选择会持久化）
    }()

    @inline(__always)
    static func t(_ zh: String, _ en: String) -> String {
        lang == .zh ? zh : en
    }

    static func fmt(_ zh: String, _ en: String, _ args: CVarArg...) -> String {
        let format = lang == .zh ? zh : en
        return String(format: format, arguments: args)
    }
}

extension FileCategory {
    var displayName: String {
        switch self {
        case .video: return L.t("视频", "Video")
        case .audio: return L.t("音频", "Audio")
        case .image: return L.t("图片", "Images")
        case .document: return L.t("文档", "Documents")
        case .archive: return L.t("压缩包", "Archives")
        case .code: return L.t("代码", "Code")
        case .app: return L.t("应用程序", "Apps")
        case .diskImage: return L.t("磁盘镜像", "Disk Images")
        case .font: return L.t("字体", "Fonts")
        case .database: return L.t("数据库", "Databases")
        case .system: return L.t("缓存/日志", "Cache/Logs")
        case .other: return L.t("其他", "Other")
        }
    }
}

extension ViewMode {
    var displayName: String {
        switch self {
        case .treemap: return L.t("矩形树图", "Treemap")
        case .largest: return L.t("最大文件", "Largest Files")
        case .types: return L.t("文件类型", "File Types")
        case .duplicates: return L.t("重复文件", "Duplicates")
        case .cleanup: return L.t("清理建议", "Cleanup")
        }
    }
}

extension QuickLocation {
    var displayName: String {
        switch id {
        case "home": return L.t("个人目录", "Home")
        case "downloads": return L.t("下载", "Downloads")
        case "desktop": return L.t("桌面", "Desktop")
        case "documents": return L.t("文稿", "Documents")
        case "movies": return L.t("影片", "Movies")
        case "pictures": return L.t("图片", "Pictures")
        case "music": return L.t("音乐", "Music")
        case "applications": return L.t("应用程序", "Applications")
        case "library": return L.t("资源库 (~/Library)", "Library (~/Library)")
        default: return name
        }
    }
}

extension CleanupItem {
    var displayTitle: String {
        switch title {
        case "用户缓存": return L.t("用户缓存", "User Caches")
        case "日志文件": return L.t("日志文件", "Log Files")
        case "Xcode 派生数据": return L.t("Xcode 派生数据", "Xcode DerivedData")
        case "Xcode 模拟器缓存": return L.t("Xcode 模拟器缓存", "Simulator Caches")
        case "废纸篓": return L.t("废纸篓", "Trash")
        case "iOS 设备备份": return L.t("iOS 设备备份", "iOS Backups")
        default: return title
        }
    }

    var displayDetail: String {
        switch title {
        case "用户缓存": return L.t("App 产生的缓存文件，删除后会自动重建", "App cache files; recreated automatically when needed")
        case "日志文件": return L.t("诊断与崩溃日志，可安全删除", "Diagnostic and crash logs; safe to remove")
        case "Xcode 派生数据": return L.t("Xcode 编译中间产物，可安全删除", "Xcode build intermediates; safe to remove")
        case "Xcode 模拟器缓存": return L.t("模拟器运行时缓存", "Simulator runtime caches")
        case "废纸篓": return L.t("清空后不可恢复，请打开废纸篓手动确认", "Not recoverable once emptied; open Trash to review manually")
        case "iOS 设备备份": return L.t("旧手机备份往往很大，确认无用后可手动删除", "Old device backups are often large; delete manually after checking")
        default: return detail
        }
    }
}
