import Foundation

/// Centralized branding & personalization config.
/// Edit these values to customize the app for your own AI companion.
enum AppBranding {
    // MARK: - App Identity
    static let appName = "DreamLanding"
    static let bundleIdentifier = "com.example.dreamlanding"
    static let appGroupID = "group.com.example.dreamlanding"
    static let refreshTaskIdentifier = "com.example.dreamlanding.refresh"

    // MARK: - Home Feed (家园动态横幅通知)
    /// 家园 PWA 入口（点击通知跳转），同时作为 API 基址来源。
    static let homeFeedBaseURL = "http://macbook-pro.tailbcb960.ts.net:7842"
    /// App 内拉取动态走同一域名（手机侧 127.0.0.1 不可达），由 baseURL 派生。
    static let homeFeedAPIPrefix = "\(homeFeedBaseURL)/api"

    // MARK: - Companion & User Names
    static let companionName = "伴侣"
    /// 今日值班角色显示名缓存：首屏占位 "TA"，拿到 summary.duty_name 后回写
    static var companionShortName = "TA"
    static let userName = "小墨"

    // MARK: - Home Tab & Section Labels
    static let homeTabName = "今日"
    static let homeTabSubtitle = "今日状态与留言纸条"
    static var greetingLine: String { "Hi \(userName) · \(companionShortName) 在线" }
    static let heroStatusLabel = "\(companionName) · 今日状态"
    static var noteCardTitle: String { "来自\(companionShortName)的纸条" }
    static let defaultNote = "今天也要照顾好自己，有空就回来登陆一下。"
    static let widgetDisplayName = "\(appName) · \(companionName)"
    static var widgetDescription: String { "在桌面看到\(companionShortName)的状态、实时天气与待取快递提醒。" }
    static let smartHomeTitle = "智能家居"

    // MARK: - Companion Copy
    static let busyStatusText = "正在忙，一会儿来找你"
    static var idleParcelText: String { "\(companionShortName)在等你" }
    static let fallbackWidgetNote = "在暖毯里等你回来登陆。"
    static let fallbackDetailNote = "今天也在书桌旁陪着你。"
    static var fallbackLiveActivityNote: String { "\(companionShortName)在等你回家。" }
    static let emptyParcelsText = "没有待取快递啦，箱子都替你收好了"
    static let emptyTodosText = "想到什么事就写一句在上面，帮你记着"
    static let pokeMessages: [String] = [
        "戳太快啦，轻一点～",
        "在的在的，一直都在。",
        "别光戳我，记得喝口水。",
        "电量满格，随时待命。",
    ]

    // MARK: - Optional OCR Defaults
    /// Leave empty to parse all rows, or set your own name to filter shift schedules.
    static let defaultShiftTargetName = ""
}
