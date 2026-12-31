import Foundation

// MARK: - 数据模型(字段对齐 GA家园系统/Chat/chatapp.py 的 /chat/api/*)

struct ChatDigest: Decodable, Identifiable, Hashable {
    let charId: String
    let name: String
    let avatar: String
    let lastSeq: Int
    let lastKind: String?
    let preview: String
    let lastTs: Double?
    let typing: Bool
    let mode: String?
    let scene: String?

    var id: String { charId }

    var displayName: String {
        name.isEmpty ? ChatCast.name(for: charId) : name
    }

    enum CodingKeys: String, CodingKey {
        case name, avatar, preview, typing, mode, scene
        case charId = "char_id"
        case lastSeq = "last_seq"
        case lastKind = "last_kind"
        case lastTs = "last_ts"
    }

    init(charId: String, name: String, avatar: String = "", lastSeq: Int = 0,
         lastKind: String? = nil, preview: String = "", lastTs: Double? = nil,
         typing: Bool = false, mode: String? = nil, scene: String? = nil) {
        self.charId = charId
        self.name = name
        self.avatar = avatar
        self.lastSeq = lastSeq
        self.lastKind = lastKind
        self.preview = preview
        self.lastTs = lastTs
        self.typing = typing
        self.mode = mode
        self.scene = scene
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        charId = (try? box.decode(String.self, forKey: .charId)) ?? ""
        name = (try? box.decode(String.self, forKey: .name)) ?? ""
        avatar = (try? box.decode(String.self, forKey: .avatar)) ?? ""
        lastSeq = (try? box.decode(Int.self, forKey: .lastSeq)) ?? 0
        lastKind = try? box.decode(String.self, forKey: .lastKind)
        preview = (try? box.decode(String.self, forKey: .preview)) ?? ""
        lastTs = ChatDecode.double(box, .lastTs)
        typing = ChatDecode.bool(box, .typing) ?? false
        mode = try? box.decode(String.self, forKey: .mode)
        scene = try? box.decode(String.self, forKey: .scene)
    }
}

/// 消息 meta：后端以 JSON 对象落库(可空)。未知字段忽略；error 字段非字符串时按失败处理。
struct ChatMessageMeta: Codable, Hashable {
    let error: String?
    let vision: String?
    let dur: Double?
    let mode: String?
    let hasModeEvt: Bool
    let src: String?
    /// 群聊 assistant 行的发言角色 id(私聊无此字段 → nil；旧缓存 JSON 无 speaker 也解码为 nil)。
    let speaker: String?
    /// 群聊 /new 重置行标记:后端写 role=assistant + meta.system=true(私聊无此字段 → nil)。
    let system: Bool?

    enum CodingKeys: String, CodingKey {
        case error, vision, dur, mode, speaker, src, system
        case modeEvt = "mode_evt"
    }

    init(error: String? = nil, vision: String? = nil, dur: Double? = nil,
         mode: String? = nil, hasModeEvt: Bool = false, src: String? = nil,
         speaker: String? = nil, system: Bool? = nil) {
        self.error = error
        self.vision = vision
        self.dur = dur
        self.mode = mode
        self.hasModeEvt = hasModeEvt
        self.src = src
        self.speaker = speaker
        self.system = system
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)

        if box.contains(.error) {
            if (try? box.decodeNil(forKey: .error)) == true {
                error = nil
            } else if let raw = try? box.decode(String.self, forKey: .error) {
                error = raw
            } else {
                // 非字符串/非 null 的 error 值仍代表失败
                error = "回复失败"
            }
        } else {
            error = nil
        }

        vision = try? box.decode(String.self, forKey: .vision)
        dur = ChatDecode.double(box, .dur)
        mode = try? box.decode(String.self, forKey: .mode)
        src = try? box.decode(String.self, forKey: .src)
        speaker = try? box.decode(String.self, forKey: .speaker)
        system = ChatDecode.bool(box, .system)
        if box.contains(.modeEvt) {
            hasModeEvt = (try? box.decodeNil(forKey: .modeEvt)) != true
        } else {
            hasModeEvt = false
        }
    }

    /// 本地缓存回环:仅 hasModeEvt 为真时写 mode_evt(解码端以“键存在且非 null”判定)。
    func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        try box.encodeIfPresent(error, forKey: .error)
        try box.encodeIfPresent(vision, forKey: .vision)
        try box.encodeIfPresent(dur, forKey: .dur)
        try box.encodeIfPresent(mode, forKey: .mode)
        if hasModeEvt { try box.encode(true, forKey: .modeEvt) }
        try box.encodeIfPresent(src, forKey: .src)
        try box.encodeIfPresent(speaker, forKey: .speaker)
        try box.encodeIfPresent(system, forKey: .system)
    }
}

struct ChatMessage: Codable, Identifiable, Hashable {
    let seq: Int
    let charId: String
    let role: String
    let kind: String
    let content: String
    let mediaPath: String?
    let meta: ChatMessageMeta?
    let ts: Double

    enum CodingKeys: String, CodingKey {
        case seq, role, kind, content, meta, ts
        case charId = "char_id"
        case mediaPath = "media_path"
    }

    init(seq: Int, charId: String, role: String, kind: String, content: String,
         mediaPath: String? = nil, meta: ChatMessageMeta? = nil, ts: Double = Date().timeIntervalSince1970) {
        self.seq = seq
        self.charId = charId
        self.role = role
        self.kind = kind
        self.content = content
        self.mediaPath = mediaPath
        self.meta = meta
        self.ts = ts
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        seq = (try? box.decode(Int.self, forKey: .seq)) ?? 0
        charId = (try? box.decode(String.self, forKey: .charId)) ?? ""
        role = (try? box.decode(String.self, forKey: .role)) ?? ""
        kind = (try? box.decode(String.self, forKey: .kind)) ?? "text"
        content = (try? box.decode(String.self, forKey: .content)) ?? ""
        mediaPath = try? box.decode(String.self, forKey: .mediaPath)
        ts = ChatDecode.double(box, .ts) ?? 0

        // meta 线上是 JSON 对象或 null；同时兼容 JSON 字符串。
        if let decoded = try? box.decode(ChatMessageMeta.self, forKey: .meta) {
            meta = decoded
        } else if let raw = try? box.decode(String.self, forKey: .meta),
                  let data = raw.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode(ChatMessageMeta.self, from: data) {
            meta = decoded
        } else {
            meta = nil
        }
    }

    var id: Int { seq }
    var isUser: Bool { role == "user" }
    var isAssistant: Bool { role == "assistant" }
    /// 系统行:role/kind=system 或群聊 /new 重置行的 meta.system=true(对齐 web groupIsSystem)。
    var isSystem: Bool { role == "system" || kind == "system" || meta?.system == true }
    var isImage: Bool { kind == "image_in" || kind == "image_out" }
    var isVoice: Bool { kind == "voice" }
    /// 群聊行发言角色 id 透传(私聊 nil)。
    var speakerId: String? { meta?.speaker }

    /// 对齐后端 _CHAT_WHERE：聊天屏不显示 meet 行 / mode_evt 横幅 / “—— 意识同步…” 行；
    /// 同时剔除长按本地删除的 seq(仅本地隐藏：缓存读写、轮询合并、重启后均不复活)。
    var isVisibleInChat: Bool {
        if let meta {
            if meta.mode == "meet" { return false }
            if meta.hasModeEvt { return false }
        }
        if content.hasPrefix("—— 意识同步") { return false }
        if seq > 0, ChatDeleteStore.deletedSeqs(for: charId).contains(seq) { return false }
        return true
    }

    func rebinding(seq: Int, ts: Double) -> ChatMessage {
        ChatMessage(seq: seq, charId: charId, role: role, kind: kind, content: content,
                    mediaPath: mediaPath, meta: meta, ts: ts)
    }

    /// 乐观行落地后按指定 meta 重建(meet 流本地乐观用户行补 meta.mode=meet，与云端 meetFilter 口径一致)。
    func rebinding(seq: Int, ts: Double, meta: ChatMessageMeta) -> ChatMessage {
        ChatMessage(seq: seq, charId: charId, role: role, kind: kind, content: content,
                    mediaPath: mediaPath, meta: meta, ts: ts)
    }
}

struct ChatErrSeq: Decodable, Hashable {
    let seq: Int
    let error: String

    enum CodingKeys: String, CodingKey { case seq, error }

    init(seq: Int, error: String) {
        self.seq = seq
        self.error = error
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        seq = (try? box.decode(Int.self, forKey: .seq)) ?? 0
        error = (try? box.decode(String.self, forKey: .error)) ?? ""
    }
}

struct ChatCharsResponse: Decodable {
    let chars: [ChatDigest]

    enum CodingKeys: String, CodingKey { case chars }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        chars = (try? box.decode([ChatDigest].self, forKey: .chars)) ?? []
    }
}

struct ChatHistoryResponse: Decodable {
    let msgs: [ChatMessage]

    enum CodingKeys: String, CodingKey { case msgs }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        msgs = (try? box.decode([ChatMessage].self, forKey: .msgs)) ?? []
    }
}

struct ChatPollResponse: Decodable {
    let msgs: [ChatMessage]
    let typing: Bool
    let errSeqs: [ChatErrSeq]

    enum CodingKeys: String, CodingKey {
        case msgs, typing
        case errSeqs = "err_seqs"
    }

    init(msgs: [ChatMessage], typing: Bool, errSeqs: [ChatErrSeq]) {
        self.msgs = msgs
        self.typing = typing
        self.errSeqs = errSeqs
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        msgs = (try? box.decode([ChatMessage].self, forKey: .msgs)) ?? []
        typing = ChatDecode.bool(box, .typing) ?? false
        errSeqs = (try? box.decode([ChatErrSeq].self, forKey: .errSeqs)) ?? []
    }
}

/// POST /api/msg 响应：普通消息 `{seq, job_id, ts}`；`/new` 指令 `{ok, is_new, seq, ts}`。
struct ChatSendResponse: Decodable {
    let seq: Int
    let jobId: Int?
    let ts: Double?
    let isNew: Bool?

    enum CodingKeys: String, CodingKey {
        case seq, ts
        case jobId = "job_id"
        case isNew = "is_new"
    }

    init(seq: Int, jobId: Int? = nil, ts: Double? = nil, isNew: Bool? = nil) {
        self.seq = seq
        self.jobId = jobId
        self.ts = ts
        self.isNew = isNew
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        seq = (try? box.decode(Int.self, forKey: .seq)) ?? 0
        jobId = try? box.decode(Int.self, forKey: .jobId)
        ts = ChatDecode.double(box, .ts)
        isNew = ChatDecode.bool(box, .isNew)
    }
}

struct ChatRetryResponse: Decodable {
    let ok: Bool?
    let jobId: Int?

    enum CodingKeys: String, CodingKey {
        case ok
        case jobId = "job_id"
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        ok = ChatDecode.bool(box, .ok)
        jobId = try? box.decode(Int.self, forKey: .jobId)
    }
}

/// POST /api/upload 响应：`{seq, media_path}`（已落一条 image_in 行）。
struct ChatUploadResponse: Decodable {
    let seq: Int
    let mediaPath: String

    enum CodingKeys: String, CodingKey {
        case seq
        case mediaPath = "media_path"
    }
}

private struct ChatErrorBody: Decodable {
    let error: String?
    let detail: String?
}

private struct ChatAttDelBody: Encodable {
    let charId: String
    let seq: Int

    enum CodingKeys: String, CodingKey {
        case charId = "char_id"
        case seq
    }
}

private struct ChatAttDelResponse: Decodable {
    let deleted: Bool
}

private struct ChatSendBody: Encodable {
    let charId: String
    let text: String
    let imageSeqs: [Int]

    enum CodingKeys: String, CodingKey {
        case charId = "char_id"
        case text
        case imageSeqs = "image_seqs"
    }
}

private struct ChatRetryBody: Encodable {
    let charId: String
    let seq: Int

    enum CodingKeys: String, CodingKey {
        case charId = "char_id"
        case seq
    }
}

private struct ChatModeBody: Encodable {
    let charId: String
    let mode: String
    let scene: String
    let note: String
    let quiet: Bool

    enum CodingKeys: String, CodingKey {
        case charId = "char_id"
        case mode, scene, note, quiet
    }
}

private enum ChatDecode {
    static func double<K: CodingKey>(_ box: KeyedDecodingContainer<K>, _ key: K) -> Double? {
        if let value = try? box.decode(Double.self, forKey: key) { return value }
        if let value = try? box.decode(Int.self, forKey: key) { return Double(value) }
        if let raw = try? box.decode(String.self, forKey: key), let value = Double(raw) { return value }
        return nil
    }

    static func bool<K: CodingKey>(_ box: KeyedDecodingContainer<K>, _ key: K) -> Bool? {
        if let value = try? box.decode(Bool.self, forKey: key) { return value }
        if let value = try? box.decode(Int.self, forKey: key) { return value != 0 }
        return nil
    }
}

// MARK: - 错误

enum ChatServiceError: LocalizedError {
    case badURL
    case httpStatus(Int, String)
    case decoding

    var errorDescription: String? {
        switch self {
        case .badURL:
            return "服务地址无效"
        case .httpStatus(let code, let message):
            return message.isEmpty ? "服务返回 \(code)" : "服务返回 \(code)：\(message)"
        case .decoding:
            return "数据解析失败"
        }
    }
}

enum ChatDisplayError {
    /// err_seqs / meta.error 统一兜底文案(空串 → 回复失败)。
    static func message(from raw: String?) -> String {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "回复失败" : trimmed
    }
}

// MARK: - Chat API(基址 = AppBranding.homeFeedBaseURL + /chat，无鉴权头；错误处理对齐 MomentsService)

enum ChatService {
    /// 线上 chat 挂在 `/chat/` 反代前缀下(chatapp 自剥 /chat)：API = /chat/api/*，媒体 = /chat/media/*。
    static let baseURLString: String = {
        var base = AppBranding.homeFeedBaseURL
        while base.hasSuffix("/") { base.removeLast() }
        return base + "/chat"
    }()
    private static let apiPrefix: String = baseURLString + "/api"
    private static let defaultTimeout: TimeInterval = 12

    /// 用户头像(探针实测 GET /chat/media/avatars/user.jpg = 200；/api/config.avatar_user 同值)。
    static let userAvatarPath = "/media/avatars/user.jpg"

    // MARK: URL 拼接
    // 探针实测：digest.avatar = `/media/avatars/<char>.jpg`；
    // 消息 media_path = `/media/in/...`、`/media/out/...`、`/media/voice/...m4a`；
    // 统一拼在 `/chat` 下的媒体基址上 → `https://host/chat/media/...` = 200。

    static func assetURL(for path: String?) -> URL? {
        guard let raw = path?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        guard !raw.contains("..") else { return nil }
        let suffix = raw.hasPrefix("/") ? raw : "/" + raw
        let encoded = suffix.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? suffix
        return URL(string: baseURLString + encoded)
    }

    static func avatarURL(for digest: ChatDigest) -> URL? {
        assetURL(for: digest.avatar)
    }

    // MARK: 端点(仅 GET 用于轮询/历史；POST 仅在用户发消息/点重试时触发，编译与静态审计覆盖)

    /// GET /chat/api/chars → 五角色会话摘要(last_seq/preview/last_ts/typing/avatar)。
    static func fetchChars() async throws -> [ChatDigest] {
        let data = try await perform(path: "/chars")
        return try decode(ChatCharsResponse.self, from: data).chars
    }

    /// GET /chat/api/config → 各角色背景配置 + 用户头像(只读；Chat/Meet 共享)。
    static func fetchConfig() async throws -> ChatConfigResponse {
        let data = try await perform(path: "/config")
        return try decode(ChatConfigResponse.self, from: data)
    }

    /// GET /chat/api/mode?char_id= → 单角色 mode/scene/since(只读对账；不影响状态)。
    static func fetchMode(charId: String) async throws -> ChatModeResponse {
        let query = [URLQueryItem(name: "char_id", value: charId)]
        let data = try await perform(path: "/mode", query: query)
        return try decode(ChatModeResponse.self, from: data)
    }

    /// GET /chat/api/history?char_id=&before_seq=&limit=&mode=
    /// - mode=chat(默认)：后端只回隔屏可见行(滤 meet/mode_evt/意识同步横幅)；
    /// - mode=meet：后端按原始行返回，客户端用 isVisibleInMeet 过滤(对齐 web meetFilter)。
    static func fetchHistory(charId: String, beforeSeq: Int? = nil, limit: Int = 50, mode: String = "chat") async throws -> [ChatMessage] {
        var query = [
            URLQueryItem(name: "char_id", value: charId),
            URLQueryItem(name: "limit", value: String(max(1, min(limit, 100)))),
            URLQueryItem(name: "mode", value: mode),
        ]
        if let beforeSeq, beforeSeq > 0 {
            query.append(URLQueryItem(name: "before_seq", value: String(beforeSeq)))
        }
        let data = try await perform(path: "/history", query: query)
        return try decode(ChatHistoryResponse.self, from: data).msgs
    }

    /// GET /chat/api/poll?char_id=&since=&full=0 → 增量消息 + typing + err_seqs。
    static func poll(charId: String, since: Int, full: Bool = false) async throws -> ChatPollResponse {
        let query = [
            URLQueryItem(name: "char_id", value: charId),
            URLQueryItem(name: "since", value: String(max(0, since))),
            URLQueryItem(name: "full", value: full ? "1" : "0"),
        ]
        let data = try await perform(path: "/poll", query: query)
        return try decode(ChatPollResponse.self, from: data)
    }

    /// POST /chat/api/msg body `{char_id, text, image_seqs[]}` → 202 `{seq, job_id, ts}`；`/new` → `{is_new, seq, ts}`。
    /// ⚠ 写端点：S3 纪律禁止实弹探测，仅由用户在真机触发送出。
    static func sendMessage(charId: String, text: String, imageSeqs: [Int] = []) async throws -> ChatSendResponse {
        let body = ChatSendBody(charId: charId, text: text, imageSeqs: imageSeqs)
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/msg", method: "POST", body: payload)
        return try decode(ChatSendResponse.self, from: data)
    }

    /// POST /chat/api/upload multipart(file+char_id) → `{seq, media_path}`。
    /// 上传即落一条 user/image_in 行，随后 poll 可取回渲染；失败由上层 toast 并保留待发状态。
    static func uploadImage(charId: String, data: Data, fileExtension: String) async throws -> ChatUploadResponse {
        let ext = fileExtension.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let safeExt = ext.isEmpty ? "jpg" : ext
        let mime: String
        switch safeExt {
        case "jpg", "jpeg": mime = "image/jpeg"
        case "png": mime = "image/png"
        case "gif": mime = "image/gif"
        case "webp": mime = "image/webp"
        case "heic": mime = "image/heic"
        default: mime = "application/octet-stream"
        }
        let boundary = "----DLBoundary\(UUID().uuidString.replacingOccurrences(of: "-", with: ""))"
        let uuid8 = String(UUID().uuidString.prefix(8)).lowercased()
        let filename = "img_\(uuid8).\(safeExt)"

        var body = Data()
        func append(_ text: String) {
            if let chunk = text.data(using: .utf8) { body.append(chunk) }
        }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"char_id\"\r\n\r\n")
        append("\(charId)\r\n")
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n")
        append("Content-Type: \(mime)\r\n\r\n")
        body.append(data)
        append("\r\n--\(boundary)--\r\n")

        let response = try await perform(
            path: "/upload",
            method: "POST",
            body: body,
            contentType: "multipart/form-data; boundary=\(boundary)"
        )
        return try decode(ChatUploadResponse.self, from: response)
    }

    /// POST /chat/api/att_del body `{char_id, seq}` → `{deleted}`：撤回未发送的已上传图。
    static func deleteAttachment(charId: String, seq: Int) async throws -> Bool {
        let body = ChatAttDelBody(charId: charId, seq: seq)
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/att_del", method: "POST", body: payload)
        return try decode(ChatAttDelResponse.self, from: data).deleted
    }

    /// POST /chat/api/retry body `{char_id, seq}` → 202 `{ok, job_id}`；失败消息红 ⚠️ 点击后调用。
    /// ⚠ 写端点：S3 纪律禁止实弹探测，仅由用户在真机触发送出。
    static func retry(charId: String, seq: Int) async throws -> ChatRetryResponse {
        let body = ChatRetryBody(charId: charId, seq: seq)
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/retry", method: "POST", body: payload)
        return try decode(ChatRetryResponse.self, from: data)
    }

    /// POST /chat/api/mode body `{char_id, mode, scene, note, quiet}` → `{ok, char_id, seq, mode, scene}`。
    /// - mode=meet 进入/切场景(quiet=true 只切态不落横幅，首条消息由后端惰性补横幅，对齐 web openMeet/pickScene)；
    /// - mode=chat 回隔屏(quiet=true 纯切屏不结束段落，对齐 web closeMeet)。
    /// ⚠ 写端点：S4 纪律禁止实弹探测，仅由用户在真机触发送出。
    static func setMode(charId: String, mode: String, scene: String = "", note: String = "",
                        quiet: Bool = true) async throws -> ChatModeResponse {
        let body = ChatModeBody(charId: charId, mode: mode, scene: scene, note: note, quiet: quiet)
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/mode", method: "POST", body: payload)
        return try decode(ChatModeResponse.self, from: data)
    }

    // MARK: 网络底层(与 MomentsService 同构)

    static func perform(
        path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil,
        contentType: String? = nil
    ) async throws -> Data {
        guard var components = URLComponents(string: apiPrefix + path) else {
            throw ChatServiceError.badURL
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw ChatServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = defaultTimeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        // 探针确认 chat 无鉴权：不附加 Authorization / Bearer(与家园 7842 不同)。
        if let body {
            request.httpBody = body
            request.setValue(contentType ?? "application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw ChatServiceError.httpStatus(http.statusCode, errorMessage(from: data))
        }
        return data
    }

    private static func errorMessage(from data: Data) -> String {
        if let body = try? JSONDecoder().decode(ChatErrorBody.self, from: data) {
            if let error = body.error, !error.isEmpty { return error }
            if let detail = body.detail, !detail.isEmpty { return detail }
        }
        return String(data: data.prefix(300), encoding: .utf8) ?? ""
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw ChatServiceError.decoding
        }
    }
}

// MARK: - 已读进度本地存储(UserDefaults 键 dl_chat_read_seq_<char_id>)

enum ChatReadStore {
    static let keyPrefix = "dl_chat_read_seq_"

    static func storageKey(for charId: String) -> String {
        keyPrefix + charId
    }

    /// 未写过返回 nil(用于首次播种基线，对齐网页 localStorage 首次写入 last_seq 防全局 seq 变海量未读)。
    static func readSeq(for charId: String, defaults: UserDefaults = .standard) -> Int? {
        let key = storageKey(for: charId)
        guard defaults.object(forKey: key) != nil else { return nil }
        return max(0, defaults.integer(forKey: key))
    }

    /// 首次见到该角色且本地无已读记录时，以当前 last_seq 作为已读基线(红角标从 0 起算)。
    static func seedIfNeeded(charId: String, lastSeq: Int, defaults: UserDefaults = .standard) {
        let key = storageKey(for: charId)
        guard defaults.object(forKey: key) == nil else { return }
        defaults.set(max(0, lastSeq), forKey: key)
    }

    /// 进入聊天室 / 渲染新消息时推进已读 seq(只增不减)。
    static func markRead(charId: String, seq: Int, defaults: UserDefaults = .standard) {
        let target = max(0, seq)
        if let existing = readSeq(for: charId, defaults: defaults), existing >= target {
            return
        }
        defaults.set(target, forKey: storageKey(for: charId))
    }

    /// 红角标 = max(0, digest.last_seq - 本地已读 seq)。
    static func unreadCount(charId: String, lastSeq: Int, defaults: UserDefaults = .standard) -> Int {
        guard let read = readSeq(for: charId, defaults: defaults) else { return 0 }
        return max(0, lastSeq - read)
    }
}

// MARK: - 本地删除隐藏表(UserDefaults 键 dl_chat_deleted_seqs_<char_id>)

/// 纯本地隐藏:长按删除仅记录被隐藏的消息 seq，不触碰服务器附件/消息；
/// 所有 ingestion(初始/增量/缓存/群卡)按该表过滤，重新拉取或重启后不会复活。
enum ChatDeleteStore {
    static let keyPrefix = "dl_chat_deleted_seqs_"

    static func storageKey(for charId: String) -> String {
        keyPrefix + charId
    }

    /// 纯函数：JSON 串 → 隐藏 seq 集合。空/损坏/非整型容错为空；仅保留 seq > 0(乐观 pending 行不入表)。
    static func decodeSeqs(_ raw: String?) -> Set<Int> {
        guard let raw, let data = raw.data(using: .utf8),
              let list = try? JSONDecoder().decode([Int].self, from: data) else {
            return []
        }
        return Set(list.filter { $0 > 0 })
    }

    /// 纯函数：隐藏 seq 集合 → JSON 升序数组字符串(去重、过滤非正值)。
    static func encodeSeqs(_ seqs: Set<Int>) -> String {
        let sorted = seqs.filter { $0 > 0 }.sorted()
        guard let data = try? JSONEncoder().encode(sorted),
              let raw = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return raw
    }

    /// 纯函数：向集合追加一个 seq(幂等；seq <= 0 表示未落库的乐观 pending 行，不持久)。
    static func inserting(seq: Int, into seqs: Set<Int>) -> Set<Int> {
        guard seq > 0 else { return seqs }
        var next = seqs
        next.insert(seq)
        return next
    }

    /// 纯函数：按隐藏集合过滤消息(保留 seq <= 0 的本地乐观 pending 行)。
    static func filtering(_ messages: [ChatMessage], deletedSeqs: Set<Int>) -> [ChatMessage] {
        guard !deletedSeqs.isEmpty else { return messages }
        return messages.filter { $0.seq <= 0 || !deletedSeqs.contains($0.seq) }
    }

    static func deletedSeqs(for charId: String, defaults: UserDefaults = .standard) -> Set<Int> {
        decodeSeqs(defaults.string(forKey: storageKey(for: charId)))
    }

    /// 幂等写入隐藏表(已存在则不重复落盘)。
    static func add(charId: String, seq: Int, defaults: UserDefaults = .standard) {
        guard seq > 0 else { return }
        let current = deletedSeqs(for: charId, defaults: defaults)
        guard !current.contains(seq) else { return }
        let next = inserting(seq: seq, into: current)
        defaults.set(encodeSeqs(next), forKey: storageKey(for: charId))
    }

    /// 清空隐藏表(群重置 /new 成功后联动调用，历史从新开始)。
    static func removeAll(charId: String, defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey(for: charId))
    }
}

// MARK: - 角色映射与时间格式

enum ChatCast {
    static let names: [String: String] = [
        "xiazhou": "夏以昼",
        "shenxinghui": "沈星回",
        "lishen": "黎深",
        "qiyu": "祁煜",
        "qinche": "秦彻",
    ]

    static func name(for charId: String) -> String {
        names[charId] ?? charId
    }
}

enum ChatTime {
    private static let hmFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = .current
        return formatter
    }()

    private static let monthDayTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "M-d HH:mm"
        formatter.timeZone = .current
        return formatter
    }()

    private static let monthDayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "M月d日"
        formatter.timeZone = .current
        return formatter
    }()

    /// 会话列表相对时间：刚刚 / N分钟前 / N小时前 / 昨天 / N天前 / M月d日。
    static func relativeListTime(from ts: Double?, now: Date = Date()) -> String {
        guard let ts, ts > 0 else { return "" }
        let date = Date(timeIntervalSince1970: ts)
        let diff = now.timeIntervalSince(date)
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(max(1, Int(diff / 60)))分钟前" }

        let calendar = Calendar.current
        let startNow = calendar.startOfDay(for: now)
        let startDate = calendar.startOfDay(for: date)
        let dayDiff = calendar.dateComponents([.day], from: startDate, to: startNow).day ?? 0
        if dayDiff <= 0 {
            return "\(max(1, Int(diff / 3600)))小时前"
        }
        if dayDiff == 1 {
            return "昨天"
        }
        if dayDiff <= 7 {
            return "\(dayDiff)天前"
        }
        return monthDayFormatter.string(from: date)
    }

    /// 聊天室内时间眉条(对齐 web fmtTime：今天 HH:mm，否则 M-d HH:mm)。
    static func messageTime(from ts: Double, now: Date = Date()) -> String {
        let date = Date(timeIntervalSince1970: ts)
        if Calendar.current.isDate(date, inSameDayAs: now) {
            return hmFormatter.string(from: date)
        }
        return monthDayTimeFormatter.string(from: date)
    }
}

// MARK: - 角色消息切泡(逐行移植 Chat/web/index.html 的 tokenize / splitNormal / splitBubbles)

enum ChatBubbleSplitter {
    struct Segment: Equatable {
        let text: String
        let paren: Bool
    }

    private static let openClose: [Character: Character] = [
        "(": ")", "（": "）", "【": "】", "[": "]",
    ]
    private static let endPunct: Set<Character> = [
        "。", "！", "？", "…", "~", "!", "?", "．", "〜", "\n",
    ]
    private static let tailGlue: Set<Character> = [
        "」", "』", "\"", "'", "）", ")", "】", "]",
    ]

    /// 归一化换行(2+ 连续 \n → 1 个)并去首尾空白(对齐 JS `replace(/\n{2,}/g,'\n').trim()`)。
    static func normalize(_ raw: String) -> String {
        var collapsed = ""
        collapsed.reserveCapacity(raw.count)
        var newlineRun = 0
        for character in raw {
            if character == "\n" {
                newlineRun += 1
                if newlineRun <= 1 { collapsed.append(character) }
            } else {
                newlineRun = 0
                collapsed.append(character)
            }
        }
        return trimEdge(collapsed)
    }

    /// 切泡主入口：括号段原子化单泡；普通段按句末标点切；<8字并入下段(括号不参与)；上限 6 泡。
    static func split(_ raw: String) -> [Segment] {
        let text = normalize(raw)
        guard !text.isEmpty else {
            return [Segment(text: "……", paren: false)]
        }

        var segs: [Segment] = []
        for token in tokenize(text) {
            if token.paren {
                segs.append(token)
            } else {
                for piece in splitNormal(token.text) {
                    let trimmed = trimEdge(piece)
                    if !trimmed.isEmpty {
                        segs.append(Segment(text: trimmed, paren: false))
                    }
                }
            }
        }

        // <8字与下一段合并(括号泡不参与合并, 保持独立)
        var changed = true
        while changed {
            changed = false
            var index = 0
            while index < segs.count - 1 {
                if !segs[index].paren && !segs[index + 1].paren &&
                    segs[index].text.replacingOccurrences(of: "\n", with: "").utf16.count < 8 {
                    segs[index] = Segment(
                        text: segs[index].text + "\n" + segs[index + 1].text,
                        paren: false
                    )
                    segs.remove(at: index + 1)
                    changed = true
                    break
                }
                index += 1
            }
        }

        // 上限 6 泡：反复合并“最短相邻”普通对(长度按 UTF-16 计数，与 web JS .length 对齐)
        while segs.count > 6 {
            var bestIndex = -1
            var bestLength = Int.max
            if segs.count >= 2 {
                for index in 0..<(segs.count - 1) {
                    if !segs[index].paren && !segs[index + 1].paren {
                        let length = segs[index].text.utf16.count + segs[index + 1].text.utf16.count
                        if length < bestLength {
                            bestLength = length
                            bestIndex = index
                        }
                    }
                }
            }
            if bestIndex < 0 { break }
            segs[bestIndex] = Segment(
                text: segs[bestIndex].text + "\n" + segs[bestIndex + 1].text,
                paren: false
            )
            segs.remove(at: bestIndex + 1)
        }

        return segs
    }

    /// 括号段原子化：按最外层配对，嵌套同型括号按深度匹配，未闭合从 "(" 到末尾整体一泡。
    private static func tokenize(_ text: String) -> [Segment] {
        let chars = Array(text)
        let count = chars.count
        var segments: [Segment] = []
        var buffer = ""

        func flush() {
            if !trimEdge(buffer).isEmpty {
                segments.append(Segment(text: buffer, paren: false))
            }
            buffer = ""
        }

        var index = 0
        while index < count {
            let character = chars[index]
            if let close = openClose[character] {
                flush()
                var depth = 0
                var probe = index
                var closed = false
                while probe < count {
                    let current = chars[probe]
                    if current == character {
                        depth += 1
                    } else if current == close {
                        depth -= 1
                        if depth == 0 {
                            closed = true
                            break
                        }
                    }
                    probe += 1
                }
                if closed {
                    segments.append(Segment(text: String(chars[index...probe]), paren: true))
                    index = probe + 1
                } else {
                    segments.append(Segment(text: String(chars[index..<count]), paren: true))
                    index = count
                }
            } else {
                buffer.append(character)
                index += 1
            }
        }
        flush()
        return segments
    }

    private static func splitNormal(_ text: String) -> [String] {
        let chars = Array(text)
        let count = chars.count
        var result: [String] = []
        var current = ""
        var index = 0
        while index < count {
            let character = chars[index]
            current.append(character)
            if endPunct.contains(character) {
                while index + 1 < count,
                      endPunct.contains(chars[index + 1]) || tailGlue.contains(chars[index + 1]) {
                    index += 1
                    current.append(chars[index])
                }
                result.append(current)
                current = ""
            }
            index += 1
        }
        if !trimEdge(current).isEmpty {
            result.append(current)
        }
        return result
    }

    private static func trimEdge(_ text: String) -> String {
        var set = CharacterSet.whitespacesAndNewlines
        set.insert(charactersIn: "　")
        return text.trimmingCharacters(in: set)
    }
}

// MARK: - 见面输出解析(逐行移植 web meetParse：括号段=旁白，其余=台词)

enum MeetBubbleParser {
    enum Kind: Equatable {
        case narration
        case say
    }

    struct Segment: Equatable {
        let kind: Kind
        let text: String
    }

    private static let trimSet: CharacterSet = {
        var set = CharacterSet.whitespacesAndNewlines
        set.insert(charactersIn: "　")
        return set
    }()

    /// 行级解析：括号 `(…)`/`（…）` 内为旁白，其余为台词；括号内再出现括号时从内层重新配对(对齐 JS 正则)。
    static func parse(_ raw: String) -> [Segment] {
        var segments: [Segment] = []

        for line in raw.components(separatedBy: "\n") {
            let text = line.trimmingCharacters(in: trimSet)
            if text.isEmpty { continue }

            var lineSegments: [Segment] = []
            var lastEnd = text.startIndex
            var foundAny = false
            var cursor = text.startIndex

            while cursor < text.endIndex {
                let character = text[cursor]
                if character == "(" || character == "（" {
                    var probe = text.index(after: cursor)
                    var closeIndex: String.Index?
                    while probe < text.endIndex {
                        let current = text[probe]
                        if current == ")" || current == "）" {
                            closeIndex = probe
                            break
                        }
                        if current == "(" || current == "（" {
                            break
                        }
                        probe = text.index(after: probe)
                    }
                    if let closeIndex {
                        let pre = String(text[lastEnd..<cursor]).trimmingCharacters(in: trimSet)
                        if !pre.isEmpty {
                            lineSegments.append(Segment(kind: .say, text: pre))
                        }
                        let end = text.index(after: closeIndex)
                        lineSegments.append(Segment(kind: .narration, text: String(text[cursor..<end])))
                        foundAny = true
                        lastEnd = end
                        cursor = end
                        continue
                    }
                }
                cursor = text.index(after: cursor)
            }

            let tail = String(text[lastEnd...]).trimmingCharacters(in: trimSet)
            if !tail.isEmpty {
                lineSegments.append(Segment(kind: .say, text: tail))
            } else if !foundAny && lineSegments.isEmpty {
                let fallback = text.trimmingCharacters(in: trimSet)
                if !fallback.isEmpty {
                    lineSegments.append(Segment(kind: .say, text: fallback))
                }
            }
            segments.append(contentsOf: lineSegments)
        }

        if segments.isEmpty {
            return [Segment(kind: .say, text: raw.isEmpty ? "……" : raw)]
        }
        return segments
    }
}

extension ChatMessage {
    /// 见面屏可见行口径(对齐 web meetFilter)：meet 行 / mode_evt 横幅 / “—— 意识同步”开头行。
    var isVisibleInMeet: Bool {
        if let meta {
            if meta.hasModeEvt { return true }
            if meta.mode == "meet" { return true }
        }
        return content.hasPrefix("—— 意识同步")
    }
}
