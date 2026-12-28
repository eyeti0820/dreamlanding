import Foundation
import SwiftUI

// MARK: - App 内路由目标(S5 deep_link 点击不再打开 Safari，统一落到 SwiftUI 内部路由)

/// 一条待消费的路由请求。`id` 保证同一路由连续触发也能被 SwiftUI `onChange` 观察到。
struct AppRouteRequest: Equatable, Identifiable {
    let id: UUID
    let route: AppRoute
}

/// `dreamlanding://chat?char_id=<id>` 的直达请求：由 ContentView 切到聊天 tab，
/// 再由 ChatListView 在 digest 列表就绪后推入对应聊天室(冷启/热启同一路径)。
struct ChatOpenRequest: Equatable, Identifiable {
    let id: UUID
    let charId: String
}

enum AppRoute: Equatable {
    case tab(DreamTab)
    case chat(charId: String?)
}

/// 全局路由总线。单例保留 pending 请求，解决冷启动时通知回调早于 ContentView 挂载的竞态：
/// 页面出现时通过 `onChange(initial: true)` 读取当前 pending 请求，不会丢失也不会重复消费。
@MainActor
final class AppRouter: ObservableObject {
    static let shared = AppRouter()

    /// 最近一次尚未被 ContentView 消费的路由请求。
    @Published private(set) var routeRequest: AppRouteRequest?
    /// 最近一次尚未被 ChatListView 消费的聊天室直达请求。
    @Published private(set) var chatOpenRequest: ChatOpenRequest?

    private init() {}

    // MARK: 入口

    /// 处理外部 URL(冷启/热启 `.onOpenURL` 与通知 deep_link 共用)。返回是否识别为 App 内路由。
    func handle(url: URL) -> Bool {
        guard let route = Self.parse(url: url) else { return false }
        open(route)
        return true
    }

    /// 处理通知 userInfo["deep_link"] 或旧版裸字符串深链。
    @discardableResult
    func handle(deepLink raw: String) -> Bool {
        let link = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !link.isEmpty else { return false }
        if let url = URL(string: link), url.scheme?.lowercased() == "dreamlanding" {
            return handle(url: url)
        }
        // 旧版 HomeFeedMonitor 通知 deep_link="home" 以前会打开 Safari PWA 首页；
        // 现在兼容映射到 App 内朋友圈页。
        switch link.lowercased() {
        case "home", "moments":
            open(.tab(.moments))
            return true
        case "stories":
            open(.tab(.stories))
            return true
        case "chat":
            open(.chat(charId: nil))
            return true
        case "meet":
            open(.tab(.meet))
            return true
        case "parcels":
            open(.tab(.parcels))
            return true
        case "settings":
            open(.tab(.settings))
            return true
        default:
            return false
        }
    }

    func open(_ route: AppRoute) {
        if case .chat(let charId?) = route, !charId.isEmpty {
            chatOpenRequest = ChatOpenRequest(id: UUID(), charId: charId)
        } else {
            // 新意图不是“直达某聊天室”时清掉尚未消费的旧聊天室请求，避免之后手动切到聊天 tab 时误跳转
            chatOpenRequest = nil
        }
        routeRequest = AppRouteRequest(id: UUID(), route: route)
    }

    func consumeRouteRequest(_ id: UUID) {
        if routeRequest?.id == id { routeRequest = nil }
    }

    func consumeChatOpenRequest(_ id: UUID) {
        if chatOpenRequest?.id == id { chatOpenRequest = nil }
    }

    // MARK: URL 解析

    /// 支持：
    /// - `dreamlanding://moments` / `stories` / `chat` / `meet` / `parcels` / `settings` / `home`
    /// - `dreamlanding:///chat?char_id=xxx`(host 为空、path 形式)
    /// - `dreamlanding://chat?char_id=xxx&...` 或 `dreamlanding://chat/xxx`
    static func parse(url: URL) -> AppRoute? {
        guard url.scheme?.lowercased() == "dreamlanding" else { return nil }
        let host = (url.host ?? "").lowercased()
        let pathComponents = url.pathComponents.filter { $0 != "/" }
        let target = host.isEmpty ? (pathComponents.first?.lowercased() ?? "") : host

        switch target {
        case "parcels":
            return .tab(.parcels)
        case "settings":
            return .tab(.settings)
        case "home":
            return .tab(.home)
        case "moments":
            return .tab(.moments)
        case "stories":
            return .tab(.stories)
        case "meet":
            return .tab(.meet)
        case "chat":
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            var charId = queryItems.first(where: { $0.name == "char_id" || $0.name == "char" || $0.name == "cid" })?.value?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if charId == nil || charId?.isEmpty == true {
                let tail: [String]
                if host.lowercased() == "chat" {
                    tail = pathComponents
                } else {
                    tail = Array(pathComponents.dropFirst())
                }
                if let first = tail.first {
                    charId = first.trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            if let charId, !charId.isEmpty {
                return .chat(charId: charId)
            }
            return .chat(charId: nil)
        default:
            return nil
        }
    }
}
