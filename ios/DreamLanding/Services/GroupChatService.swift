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
