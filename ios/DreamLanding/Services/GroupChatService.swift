import Foundation

// MARK: - 群聊服务层(零 UI)
/// 相亲相爱一家人群聊(char_id="group")的数据/服务封装:
/// - 只读:poll 全量/增量、typing 专用端点;
/// - 只写薄封装:发消息/发图/重置(/new)——真正的写入只由 S16 用户操作触发(S3 纪律:写端点禁止实弹探测)。
/// 网络底座复用 ChatService(已有 charId 泛化 poll/send/upload,勿重写)。

enum GroupChatService {
    static let groupId = "group"

    /// 五人组 id→显示名(与 web 群 CMAP 一致)。
    static let speakerNames: [String: String] = [
        "xiazhou": "夏以昼",
        "shenxinghui": "沈星回",
        "lishen": "黎深",
        "qiyu": "祁煜",
        "qinche": "秦彻",
    ]

    static func speakerName(for id: String?) -> String? {
        guard let id, !id.isEmpty else { return nil }
        return speakerNames[id] ?? id
    }

    /// GET /chat/api/group/typing → `{typing:[char_id...]}`(五角色 id 数组,空=无人在打字)。
    /// 解码失败按空数组 + 日志返回,不向上抛解码错误。
    static func fetchTyping() async throws -> [String] {
        let data = try await ChatService.perform(path: "/group/typing")
        do {
            return try JSONDecoder().decode(GroupChatTypingResponse.self, from: data).typing
        } catch {
            print("[GroupChatService] typing decode failed: \(error)")
            return []
        }
    }

    /// 初始全量:poll(charId:"group", since:0, full:1) → 最近 200 条。
    /// ⚠ /api/history 拒绝 group,初始拉取一律走 poll full=1。
    static func pollInitial() async throws -> ChatPollResponse {
        try await ChatService.poll(charId: groupId, since: 0, full: true)
    }

    /// 增量:poll(charId:"group", since: lastSeq)。
    static func pollIncremental(since: Int) async throws -> ChatPollResponse {
        try await ChatService.poll(charId: groupId, since: since)
    }

    /// 发消息薄封装(⚠ 写端点:仅由 S16 用户点击发送触发,禁止实弹自测)。
    static func sendMessage(text: String, imageSeqs: [Int] = []) async throws -> ChatSendResponse {
        try await ChatService.sendMessage(charId: groupId, text: text, imageSeqs: imageSeqs)
    }

    /// 发图薄封装(⚠ 写端点:仅由 S16 用户选图触发,禁止实弹自测)。
    static func uploadImage(data: Data, fileExtension: String) async throws -> ChatUploadResponse {
        try await ChatService.uploadImage(charId: groupId, data: data, fileExtension: fileExtension)
    }

    /// 重置薄封装:用户侧发文本 "/new" → 后端写系统行并清空群记忆(⚠ 写端点,仅由 S16 确认弹窗触发)。
    static func reset() async throws -> ChatSendResponse {
        try await ChatService.sendMessage(charId: groupId, text: "/new")
    }

    // MARK: 群卡数据聚合(纯数据,零 UI)

    /// 按消息数组与 typing id 聚合群卡摘要;messages 为空时 preview=""、lastSeq=0。
    static func buildDigest(messages: [ChatMessage], typingIds: [String]) -> GroupChatDigest {
        guard let last = messages.max(by: { $0.seq < $1.seq }) else {
            return GroupChatDigest(lastSeq: 0, lastTs: nil, preview: "", typingIds: typingIds)
        }
        return GroupChatDigest(
            lastSeq: last.seq,
            lastTs: last.ts > 0 ? last.ts : nil,
            preview: previewText(for: last),
            typingIds: typingIds
        )
    }

    /// preview 口径(对齐 web groupPreviewFromMsg):
    /// 系统行=content 原文截 20 字;图片="[图片]";语音="[语音]";文本 content 压缩空白后截 20 字;
    /// user 前缀 "小墨:";assistant 前缀 "角色显示名:"(meta.speaker → 五人组映射)。
    private static func previewText(for message: ChatMessage) -> String {
        let content = collapsedWhitespace(message.content)
        if message.isSystem {
            return truncated(content, limit: 20)
        }

        let body: String
        if message.isImage {
            body = "[图片]"
        } else if message.isVoice {
            body = "[语音]"
        } else {
            body = truncated(content.isEmpty ? "……" : content, limit: 20)
        }

        if message.isUser {
            return "\(AppBranding.userName):\(body)"
        }
        let speaker = speakerName(for: message.meta?.speaker) ?? "群成员"
        return "\(speaker):\(body)"
    }

    private static func collapsedWhitespace(_ raw: String) -> String {
        raw.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func truncated(_ text: String, limit: Int) -> String {
        String(text.prefix(max(0, limit)))
    }
}

// MARK: - 群卡摘要数据(纯数据)

struct GroupChatDigest: Equatable {
    let lastSeq: Int
    let lastTs: Double?
    let preview: String
    let typingIds: [String]
}

// MARK: - 群未读/通知聚合口径(S17 纯逻辑，红点/通知/自测共用)

enum GroupUnreadDecision: Equatable {
    case skip
    case clear
    /// 正在群房间(suppressed)：不弹通知，但把 notified 基线推进到当前水位
    case updateBaseline(seq: Int, count: Int)
    case notify(count: Int)
}

enum GroupUnreadPolicy {
    /// 红点未读数 = max(0, lastSeq - readSeq)；无已读基线按 0 处理(首次不轰炸历史)。
    static func unreadCount(lastSeq: Int, readSeq: Int?) -> Int {
        guard let readSeq else { return 0 }
        return max(0, lastSeq - readSeq)
    }

    /// 群聚合通知决策：
    /// - 首次(无已读基线)由调用方先 seedIfNeeded(当前 lastSeq) → unread 0 → 不轰炸历史；
    /// - 已读追平(unread <= 0)：若存在 notified 键 → clear(撤销通知并清键)；
    /// - 正在群房间(suppressed)：跳过通知且把基线推进到当前 lastSeq，避免离开房间后补弹；
    /// - 正常：同一 lastSeq 不重复通知；N=自上次通知以来群新消息数(无上次通知基线时取当前未读数)。
    static func notificationDecision(
        lastSeq: Int,
        readSeq: Int?,
        notifiedCount: Int?,
        notifiedSeq: Int?,
        suppressed: Bool
    ) -> GroupUnreadDecision {
        guard lastSeq > 0 else { return .skip }
        let unread = unreadCount(lastSeq: lastSeq, readSeq: readSeq)
        let hasNotifiedState = notifiedCount != nil || notifiedSeq != nil
        if unread <= 0 {
            return hasNotifiedState ? .clear : .skip
        }
        if suppressed {
            return .updateBaseline(seq: lastSeq, count: unread)
        }
        if let notifiedSeq, lastSeq <= notifiedSeq {
            return .skip
        }
        let count: Int
        if let notifiedSeq {
            count = max(0, lastSeq - notifiedSeq)
        } else {
            count = unread
        }
        guard count > 0 else { return .skip }
        return .notify(count: count)
    }
}

extension GroupChatService {
    /// 群红点未读：首次见到该水位先播种基线=当前 lastSeq(防历史轰炸)，再按已读 seq 求差。
    static func unreadCount(lastSeq: Int, defaults: UserDefaults = .standard) -> Int {
        guard lastSeq > 0 else { return 0 }
        ChatReadStore.seedIfNeeded(charId: groupId, lastSeq: lastSeq, defaults: defaults)
        return ChatReadStore.unreadCount(charId: groupId, lastSeq: lastSeq, defaults: defaults)
    }

    /// 主页入口/群卡用：从本地群聊缓存聚合当前水位算未读；无缓存返回 0，不额外轮询。
    static func cachedUnreadCount(defaults: UserDefaults = .standard) -> Int {
        let messages = CacheStore.loadChatMessages(charId: groupId)
        let lastSeq = messages.map(\.seq).max() ?? 0
        return unreadCount(lastSeq: lastSeq, defaults: defaults)
    }
}

// MARK: - GET /chat/api/group/typing 响应

struct GroupChatTypingResponse: Codable {
    let typing: [String]

    enum CodingKeys: String, CodingKey { case typing }

    init(typing: [String]) {
        self.typing = typing
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        typing = try box.decode([String].self, forKey: .typing)
    }
}
