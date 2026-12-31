import Foundation
import UIKit
import UserNotifications

// MARK: - 通知权限门卫(权限只在“首次即将发通知前”请求，不在冷启动弹)

/// 一次通知投递的权限/结果。
enum NotificationDeliveryOutcome {
    /// 已获授权且成功投递
    case delivered
    /// 用户已拒绝或本次明确拒绝授权(无需再重试同一条旧通知)
    case denied
    /// 暂不可用(后台/非 active/授权请求抛错/系统 add 失败)：调用方不应越过该事件，待下次重试
    case unavailable
}

/// 所有本地通知(聊天未读 / 家园动态 / 驿站到达)统一经此门卫：
/// - 已有权限：直接放行，不再请求；
/// - `.notDetermined`：仅当调用方确实要发一条通知时才请求一次(单飞，避免并发重复弹窗)；
/// - `.denied`：静默放弃，不再弹窗打扰；
/// - 后台唤醒时若仍未决定，不请求(系统不会展示弹窗)，返回 `.unavailable` 留到下次前台重试。
@MainActor
enum NotificationGate {
    private static var authorizationTask: Task<NotificationDeliveryOutcome, Never>?

    static func ensureAuthorizationOutcome() async -> NotificationDeliveryOutcome {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .delivered
        case .denied:
            return .denied
        case .notDetermined:
            guard UIApplication.shared.applicationState == .active else { return .unavailable }
            if let existing = authorizationTask {
                return await existing.value
            }
            let task = Task { () -> NotificationDeliveryOutcome in
                do {
                    let granted = try await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound, .badge])
                    return granted ? .delivered : .denied
                } catch {
                    return .unavailable
                }
            }
            authorizationTask = task
            let outcome = await task.value
            authorizationTask = nil
            return outcome
        @unknown default:
            return .unavailable
        }
    }

    static func ensureAuthorization() async -> Bool {
        await ensureAuthorizationOutcome() == .delivered
    }

    /// 尝试投递并返回明确结果；HomeFeedMonitor 用结果决定是否提交基线。
    static func deliverOutcome(_ request: UNNotificationRequest) async -> NotificationDeliveryOutcome {
        let outcome = await ensureAuthorizationOutcome()
        guard outcome == .delivered else { return outcome }
        do {
            try await UNUserNotificationCenter.current().add(request)
            return .delivered
        } catch {
            return .unavailable
        }
    }

    /// 先确保权限(必要时此刻才请求)，再投递通知。
    @discardableResult
    static func deliver(_ request: UNNotificationRequest) async -> Bool {
        await deliverOutcome(request) == .delivered
    }
}

// MARK: - 聊天未读本地通知(HomeFeedMonitor 扩展)

/// 只读 `/chat/api/chars` 摘要，对比本地已读(UserDefaults `dl_chat_read_seq_<charId>`)，
/// 有未读即发本地通知。文案严格只含角色名 + 未读条数，不含任何消息正文/preview。
/// 去重：
/// - 固定 identifier `chat-unread-<charId>`：同角色未读数变化时更新同一条(而非新发)；
/// - UserDefaults 记录上次已通知的未读数，未读数未变时不再重复投递/打扰；
/// - 未读归零时撤销该角色待发/已投递通知并清空记录。
@MainActor
enum ChatUnreadNotifier {
    static let identifierPrefix = "chat-unread-"
    static let notifiedCountKeyPrefix = "dl_chat_notified_unread_"
    static let notifiedSeqKeyPrefix = "dl_chat_notified_seq_"
    static let threadIdentifier = "chat-unread"

    static func identifier(for charId: String) -> String {
        identifierPrefix + charId
    }

    private static func notifiedCountKey(for charId: String) -> String {
        notifiedCountKeyPrefix + charId
    }

    private static func notifiedSeqKey(for charId: String) -> String {
        notifiedSeqKeyPrefix + charId
    }

    /// 进入聊天室时主动撤销该角色未读通知。
    /// 保留 `dl_chat_notified_unread_` 计数直到下次 digest 评估确认未读归零：
    /// 这样离线点通知进入聊天室(未成功推进已读)后恢复联网，不会把同一批未读再通知一次。
    static func clear(charId: String) {
        let id = identifier(for: charId)
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }

    /// 根据最新 digest 评估未读：
    /// - 首次见到角色且本地无已读记录：沿用 ChatReadStore.seedIfNeeded 播种基线(未读从 0 起算，不轰炸历史消息)；
    /// - 正在该角色聊天室/见面室中(`suppressedCharIds`)时不发该角色通知(避免正在看还被提醒)。
    static func evaluate(_ digests: [ChatDigest], suppressedCharIds: Set<String>) async {
        let defaults = UserDefaults.standard
        let center = UNUserNotificationCenter.current()
        var pendingNotifications: [(digest: ChatDigest, unread: Int, identifier: String, countKey: String, seqKey: String)] = []

        for digest in digests where !digest.charId.isEmpty {
            ChatReadStore.seedIfNeeded(charId: digest.charId, lastSeq: digest.lastSeq)
            let unread = ChatReadStore.unreadCount(charId: digest.charId, lastSeq: digest.lastSeq)
            let id = identifier(for: digest.charId)
            let countKey = notifiedCountKey(for: digest.charId)
            let seqKey = notifiedSeqKey(for: digest.charId)
            let lastNotified = defaults.object(forKey: countKey) != nil ? defaults.integer(forKey: countKey) : 0
            let lastNotifiedSeq = defaults.object(forKey: seqKey) != nil ? defaults.integer(forKey: seqKey) : -1

            if unread <= 0 {
                if lastNotified > 0 || lastNotifiedSeq >= 0 {
                    center.removePendingNotificationRequests(withIdentifiers: [id])
                    center.removeDeliveredNotifications(withIdentifiers: [id])
                    defaults.removeObject(forKey: countKey)
                    defaults.removeObject(forKey: seqKey)
                }
                continue
            }
            if suppressedCharIds.contains(digest.charId) {
                continue
            }
            if unread == lastNotified && digest.lastSeq == lastNotifiedSeq {
                // 同一未读(lastSeq 与未读数都未变)未被点掉：不重复投递，避免反复轰炸
                continue
            }
            pendingNotifications.append((digest, unread, id, countKey, seqKey))
        }

        guard !pendingNotifications.isEmpty else { return }
        guard await NotificationGate.ensureAuthorization() else { return }

        for item in pendingNotifications {
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            content.title = item.digest.displayName
            content.body = "有 \(item.unread) 条未读消息"
            content.sound = .default
            content.threadIdentifier = threadIdentifier
            let encodedCharId = item.digest.charId.addingPercentEncoding(
                withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
            ) ?? item.digest.charId
            content.userInfo = [
                "deep_link": "dreamlanding://chat?char_id=\(encodedCharId)",
                "char_id": item.digest.charId
            ]
            let request = UNNotificationRequest(identifier: item.identifier, content: content, trigger: nil)
            do {
                try await center.add(request)
                defaults.set(item.unread, forKey: item.countKey)
                defaults.set(item.digest.lastSeq, forKey: item.seqKey)
            } catch {
                // 投递失败不记录已通知数，下次评估再试
            }
        }
    }

    // MARK: 群聊聚合通知(S17 独立通道；不改动私聊 evaluate)

    static let groupTitle = "相亲相爱一家人"

    /// 群聊未读聚合评估：同一条固定 identifier 更新(identifier(for: "group"))，
    /// 文案固定「相亲相爱一家人 / 有 N 条新消息」，N=自上次通知以来群新消息数。
    /// - 首次见到群且无已读基线：按当前 lastSeq 播种，不轰炸历史；
    /// - 正在群房间(suppressed)：跳过投递但推进 notified 基线(并撤掉旧通知)；
    /// - 未读归零：撤销通知并清 notified 键。
    /// - deep_link 直指群房间(`dreamlanding://chat?char_id=group`)。
    static func evaluateGroup(_ digest: GroupChatDigest, suppressed: Bool) async {
        guard digest.lastSeq > 0 else { return }
        let charId = GroupChatService.groupId
        let defaults = UserDefaults.standard
        let center = UNUserNotificationCenter.current()

        ChatReadStore.seedIfNeeded(charId: charId, lastSeq: digest.lastSeq)
        let readSeq = ChatReadStore.readSeq(for: charId)
        let countKey = notifiedCountKey(for: charId)
        let seqKey = notifiedSeqKey(for: charId)
        let lastNotified = defaults.object(forKey: countKey) != nil ? defaults.integer(forKey: countKey) : nil
        let lastNotifiedSeq = defaults.object(forKey: seqKey) != nil ? defaults.integer(forKey: seqKey) : nil

        let decision = GroupUnreadPolicy.notificationDecision(
            lastSeq: digest.lastSeq,
            readSeq: readSeq,
            notifiedCount: lastNotified,
            notifiedSeq: lastNotifiedSeq,
            suppressed: suppressed
        )
        let id = identifier(for: charId)

        switch decision {
        case .skip:
            return
        case .clear:
            center.removePendingNotificationRequests(withIdentifiers: [id])
            center.removeDeliveredNotifications(withIdentifiers: [id])
            defaults.removeObject(forKey: countKey)
            defaults.removeObject(forKey: seqKey)
        case .updateBaseline(let seq, let count):
            // 群房间开着：不弹通知，撤掉可能残留的旧横幅，同时推进基线
            center.removePendingNotificationRequests(withIdentifiers: [id])
            center.removeDeliveredNotifications(withIdentifiers: [id])
            defaults.set(count, forKey: countKey)
            defaults.set(seq, forKey: seqKey)
        case .notify(let count):
            guard await NotificationGate.ensureAuthorization() else { return }
            guard !Task.isCancelled else { return }
            let content = UNMutableNotificationContent()
            content.title = groupTitle
            content.body = "有 \(count) 条新消息"
            content.sound = .default
            content.threadIdentifier = threadIdentifier
            let encodedCharId = charId.addingPercentEncoding(
                withAllowedCharacters: CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
            ) ?? charId
            content.userInfo = [
                "deep_link": "dreamlanding://chat?char_id=\(encodedCharId)",
                "char_id": charId
            ]
            let request = UNNotificationRequest(identifier: id, content: content, trigger: nil)
            do {
                try await center.add(request)
                defaults.set(count, forKey: countKey)
                defaults.set(digest.lastSeq, forKey: seqKey)
            } catch {
                // 投递失败不记录已通知数，下次评估再试
            }
        }
    }
}

// MARK: - HomeFeedMonitor(新朋友圈/新评论/新故事 → 本地横幅)

/// 纯 API 消费者：数据来自统一调度器共享的 `/api/posts?limit=30` 与 `/api/stories` 快照，
/// 用 UserDefaults 三基线做增量判定；一次评估最多发一条通知。
/// 点击通知改走 App 内路由(`dreamlanding://moments` / `dreamlanding://stories`)，不再打开 Safari。
@MainActor
enum HomeFeedMonitor {
    static let lastSeenPostIDKey = "last_seen_post_id"
    static let lastSeenCommentIDKey = "last_seen_comment_id"
    static let lastStorySignatureKey = "last_story_signature"
    static let momentsDeepLink = "dreamlanding://moments"
    static let storiesDeepLink = "dreamlanding://stories"

    // MARK: 主流程

    static func process(posts: [MomentsPost], stories: [StoryBook]) async {
        let defaults = UserDefaults.standard
        let hadPostBaseline = defaults.object(forKey: lastSeenPostIDKey) != nil
        let hadCommentBaseline = defaults.object(forKey: lastSeenCommentIDKey) != nil
        let hadStoryBaseline = defaults.object(forKey: lastStorySignatureKey) != nil
        let lastPostID = defaults.integer(forKey: lastSeenPostIDKey)
        let lastCommentID = defaults.integer(forKey: lastSeenCommentIDKey)
        let lastStorySignature = defaults.string(forKey: lastStorySignatureKey) ?? ""

        // 1) 新朋友圈：id > last_seen_post_id；取最新一条（id 最大）。
        let newestNewPost: MomentsPost? = hadPostBaseline
            ? posts.filter { $0.id > lastPostID }.max { $0.id < $1.id }
            : nil

        // 2) 新评论：任一 post.comments 里 id > last_seen_comment_id；取全局最新一条。
        var newestNewComment: (comment: MomentsComment, post: MomentsPost)?
        if hadCommentBaseline {
            for post in posts {
                for comment in post.comments where comment.id > lastCommentID {
                    if let current = newestNewComment {
                        if comment.id > current.comment.id {
                            newestNewComment = (comment, post)
                        }
                    } else {
                        newestNewComment = (comment, post)
                    }
                }
            }
        }

        // 3) 新故事：top1（id 最大，接口按 id DESC 返回）signature 与基线比较；首次只记基线。
        let topStory = stories.max { $0.id < $1.id }
        let topSignature = topStory.map { storySignature($0) }
        let hasNewStory: Bool
        if hadStoryBaseline, let signature = topSignature {
            hasNewStory = signature != lastStorySignature
        } else {
            hasNewStory = false
        }

        // 4) 计算三类新基线值；真正落盘要等通知投递结果(或无新通知时)。
        func commitBaselines() {
            if let maxPostID = posts.map({ $0.id }).max() {
                if !hadPostBaseline || maxPostID > lastPostID {
                    defaults.set(maxPostID, forKey: lastSeenPostIDKey)
                }
            } else if !hadPostBaseline {
                defaults.set(0, forKey: lastSeenPostIDKey)
            }

            if let maxCommentID = posts.flatMap({ $0.comments }).map({ $0.id }).max() {
                if !hadCommentBaseline || maxCommentID > lastCommentID {
                    defaults.set(maxCommentID, forKey: lastSeenCommentIDKey)
                }
            } else if !hadCommentBaseline {
                defaults.set(0, forKey: lastSeenCommentIDKey)
            }

            if let signature = topSignature {
                if !hadStoryBaseline || signature != lastStorySignature {
                    defaults.set(signature, forKey: lastStorySignatureKey)
                }
            } else if !hadStoryBaseline {
                defaults.set("", forKey: lastStorySignatureKey)
            }
        }

        // 5) 合并为一条：优先级 新朋友圈 > 仅新评论 > 仅新故事。
        var payload: (title: String, body: String, deepLink: String)?
        if let post = newestNewPost {
            let author = sanitizedText(post.authorName)
            let excerpt = String(sanitizedText(post.content).prefix(40))
            payload = ("家园·新朋友圈", "\(author)：\(excerpt)…", momentsDeepLink)
        } else if let newComment = newestNewComment {
            let commenter = sanitizedText(newComment.comment.authorName)
            let author = sanitizedText(newComment.post.authorName)
            payload = ("家园·新评论", "\(commenter)在\(author)的圈里评论了", momentsDeepLink)
        } else if hasNewStory, let story = topStory {
            let title = sanitizedText(story.title)
            payload = ("家园·故事更新", "《\(title)》有了新内容", storiesDeepLink)
        }

        guard let payload else {
            commitBaselines()
            return
        }
        let outcome = await postNotification(title: payload.title, body: payload.body, deepLink: payload.deepLink)
        switch outcome {
        case .delivered, .denied:
            // 已投递或用户明确拒绝授权：前推基线，避免同一事件反复评估
            commitBaselines()
        case .unavailable:
            // 暂不可用(后台/非 active/请求或投递失败)：不落盘基线，下次前台重试补发
            break
        }
    }

    // MARK: 通知

    private static func postNotification(title: String, body: String, deepLink: String) async -> NotificationDeliveryOutcome {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "homefeed"
        content.userInfo = ["deep_link": deepLink]
        let request = UNNotificationRequest(
            identifier: "homefeed-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        return await NotificationGate.deliverOutcome(request)
    }

    // MARK: 故事签名

    /// 基础签名 = "id:hash(background前500字)"。
    /// 有 last_chapter_at / bible_updated_at / chapter_count 时追加(新章节/圣经更新也能判新)；
    /// 后两字段缺失时退化为 id:hash。
    static func storySignature(_ story: StoryBook) -> String {
        let backgroundPrefix = String((story.background ?? "").prefix(500))
        let base = "\(story.id):\(stableHash(backgroundPrefix))"
        // 沿用旧版三字段判空口径：last_chapter_at / bible_updated_at / chapter_count 三字段皆缺时用基础签名；
        // 否则与旧实现一致追加 `:lastChapter:bible:chapterCount`，保证升级后旧基线不误判新故事。
        if story.lastChapterAt == nil && story.bibleUpdatedAt == nil && !story.hasChapterCountField {
            return base
        }
        let lastChapter = story.lastChapterAt ?? ""
        let bible = story.bibleUpdatedAt ?? ""
        return "\(base):\(lastChapter):\(bible):\(story.chapterCount)"
    }

    /// 稳定 FNV-1a 64 位哈希（不能用 Swift 随机化的 hashValue，否则每次启动都误判新故事）。
    static func stableHash(_ text: String) -> String {
        var hash: UInt64 = 14695981039346656037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return String(format: "%016llx", hash)
    }

    // MARK: 文案清洗

    /// 去换行/竖线（含全角）与 task3 纸条契约同款泄漏清洗：URL / 绝对路径 / 长 hex / 系统内部词。
    static func sanitizedText(_ raw: String) -> String {
        var text = raw
        text = text.replacingOccurrences(of: "|", with: " ")
        text = text.replacingOccurrences(of: "｜", with: " ")
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let leakPatterns = [
            "https?://\\S+",
            "(?:/(?:Users|home|tmp|var|private|etc|opt|usr|Library|Applications))[^\\s，。；！？、：:;!?]*",
            "(?<![0-9A-Fa-f])[0-9A-Fa-f]{24,}(?![0-9A-Fa-f])",
            "(?<![A-Za-z0-9_])(?:bearer|token|authorization|api[_-]?key|api|http|https|json|launchctl|launchd|launchagent|plist|sqlite3?|chat\\.db|dream_bridge|dreamlanding|localhost|127\\.0\\.0\\.1|_dsh_work|staging/|ops/|config\\.json|state|summary|endpoint|webhook)(?![A-Za-z0-9_])"
        ]
        for pattern in leakPatterns {
            text = text.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: "|", with: "")
        text = text.replacingOccurrences(of: "｜", with: "")
        return text
    }
}
