import Foundation

// MARK: - 数据模型(字段对齐 GA家园系统 Server/app/routers/moments.py 与 schema.sql)

struct MomentsActor: Decodable, Identifiable, Hashable {
    let id: Int
    let name: String
    let type: String
    let avatar: String?

    enum CodingKeys: String, CodingKey { case id, name, type, avatar }

    init(id: Int, name: String, type: String, avatar: String? = nil) {
        self.id = id
        self.name = name
        self.type = type
        self.avatar = avatar
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        name = try box.decodeIfPresent(String.self, forKey: .name) ?? ""
        type = try box.decodeIfPresent(String.self, forKey: .type) ?? ""
        avatar = try box.decodeIfPresent(String.self, forKey: .avatar)
    }
}

struct MomentsLike: Codable, Identifiable, Hashable {
    let actorId: Int
    let name: String
    let createdAt: String

    var id: Int { actorId }

    enum CodingKeys: String, CodingKey {
        case actorId = "actor_id"
        case name
        case createdAt = "created_at"
    }

    init(actorId: Int, name: String, createdAt: String) {
        self.actorId = actorId
        self.name = name
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        actorId = try box.decodeIfPresent(Int.self, forKey: .actorId) ?? 0
        name = try box.decodeIfPresent(String.self, forKey: .name) ?? ""
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }
}

struct MomentsComment: Codable, Identifiable, Hashable {
    let id: Int
    let postId: Int
    let actorId: Int
    let content: String
    let parentId: Int?
    let createdAt: String
    let authorName: String
    let authorType: String

    enum CodingKeys: String, CodingKey {
        case id, content
        case postId = "post_id"
        case actorId = "actor_id"
        case parentId = "parent_id"
        case createdAt = "created_at"
        case authorName = "author_name"
        case authorType = "author_type"
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        postId = try box.decodeIfPresent(Int.self, forKey: .postId) ?? 0
        actorId = try box.decodeIfPresent(Int.self, forKey: .actorId) ?? 0
        content = try box.decodeIfPresent(String.self, forKey: .content) ?? ""
        parentId = try box.decodeIfPresent(Int.self, forKey: .parentId)
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        authorName = try box.decodeIfPresent(String.self, forKey: .authorName) ?? ""
        authorType = try box.decodeIfPresent(String.self, forKey: .authorType) ?? ""
    }
}

struct MomentsPost: Codable, Identifiable, Hashable {
    let id: Int
    let actorId: Int
    let content: String
    let images: [String]
    let genTaskId: String?
    let createdAt: String
    let authorName: String
    let authorType: String
    var comments: [MomentsComment]
    var likes: [MomentsLike]

    enum CodingKeys: String, CodingKey {
        case id, content, comments, likes
        case actorId = "actor_id"
        case imagesJson = "images_json"
        case genTaskId = "gen_task_id"
        case createdAt = "created_at"
        case authorName = "author_name"
        case authorType = "author_type"
    }

    init(id: Int, actorId: Int, content: String, images: [String], genTaskId: String?,
         createdAt: String, authorName: String, authorType: String,
         comments: [MomentsComment], likes: [MomentsLike]) {
        self.id = id
        self.actorId = actorId
        self.content = content
        self.images = images
        self.genTaskId = genTaskId
        self.createdAt = createdAt
        self.authorName = authorName
        self.authorType = authorType
        self.comments = comments
        self.likes = likes
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        actorId = try box.decodeIfPresent(Int.self, forKey: .actorId) ?? 0
        content = try box.decodeIfPresent(String.self, forKey: .content) ?? ""
        genTaskId = try box.decodeIfPresent(String.self, forKey: .genTaskId)
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
        authorName = try box.decodeIfPresent(String.self, forKey: .authorName) ?? ""
        authorType = try box.decodeIfPresent(String.self, forKey: .authorType) ?? ""
        comments = try box.decodeIfPresent([MomentsComment].self, forKey: .comments) ?? []
        likes = try box.decodeIfPresent([MomentsLike].self, forKey: .likes) ?? []

        // images_json 在 SQLite 里是 TEXT(JSON 数组字符串)；同时兼容已解析的数组。
        var rawImages: [String] = []
        if let array = try? box.decode([String].self, forKey: .imagesJson) {
            rawImages = array
        } else if let raw = try? box.decode(String.self, forKey: .imagesJson),
                  let data = raw.data(using: .utf8),
                  let decoded = try? JSONDecoder().decode([String].self, from: data) {
            rawImages = decoded
        }
        images = rawImages
            .filter { path in
                !path.isEmpty &&
                !path.hasPrefix("/") &&
                !path.contains("..") &&
                path.hasPrefix("assets/moments/")
            }
            .prefix(9)
            .map { $0 }
    }

    /// 本地缓存回环:images 数组写回后端原始列为 images_json(解码端同时兼容数组/字符串)。
    func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        try box.encode(id, forKey: .id)
        try box.encode(actorId, forKey: .actorId)
        try box.encode(content, forKey: .content)
        try box.encode(images, forKey: .imagesJson)
        try box.encodeIfPresent(genTaskId, forKey: .genTaskId)
        try box.encode(createdAt, forKey: .createdAt)
        try box.encode(authorName, forKey: .authorName)
        try box.encode(authorType, forKey: .authorType)
        try box.encode(comments, forKey: .comments)
        try box.encode(likes, forKey: .likes)
    }

    func replacing(likes: [MomentsLike]? = nil, comments: [MomentsComment]? = nil) -> MomentsPost {
        MomentsPost(
            id: id,
            actorId: actorId,
            content: content,
            images: images,
            genTaskId: genTaskId,
            createdAt: createdAt,
            authorName: authorName,
            authorType: authorType,
            comments: comments ?? self.comments,
            likes: likes ?? self.likes
        )
    }
}

struct MomentsPostsResponse: Decodable {
    let count: Int
    let hasMore: Bool
    let posts: [MomentsPost]

    enum CodingKeys: String, CodingKey {
        case count, posts
        case hasMore = "has_more"
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        count = try box.decodeIfPresent(Int.self, forKey: .count) ?? 0
        hasMore = try box.decodeIfPresent(Bool.self, forKey: .hasMore) ?? false
        posts = try box.decodeIfPresent([MomentsPost].self, forKey: .posts) ?? []
    }
}

struct MomentsLikeResponse: Decodable {
    let postId: Int
    let actorId: Int
    let liked: Bool
    let likeCount: Int

    enum CodingKeys: String, CodingKey {
        case liked
        case postId = "post_id"
        case actorId = "actor_id"
        case likeCount = "like_count"
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        postId = try box.decodeIfPresent(Int.self, forKey: .postId) ?? 0
        actorId = try box.decodeIfPresent(Int.self, forKey: .actorId) ?? 0
        liked = try box.decodeIfPresent(Bool.self, forKey: .liked) ?? false
        likeCount = try box.decodeIfPresent(Int.self, forKey: .likeCount) ?? 0
    }
}

// MARK: - 请求体(Pydantic 模型对齐: PostIn / CommentIn / LikeIn)

private struct MomentsCreatePostBody: Encodable {
    let actorId: Int
    let content: String
    let images: [String]

    enum CodingKeys: String, CodingKey {
        case actorId = "actor_id"
        case content
        case images
    }
}

private struct MomentsCreateCommentBody: Encodable {
    let actorId: Int
    let content: String
    let parentId: Int?

    enum CodingKeys: String, CodingKey {
        case actorId = "actor_id"
        case content
        case parentId = "parent_id"
    }

    func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: CodingKeys.self)
        try box.encode(actorId, forKey: .actorId)
        try box.encode(content, forKey: .content)
        try box.encodeIfPresent(parentId, forKey: .parentId)
    }
}

private struct MomentsLikeBody: Encodable {
    let actorId: Int

    enum CodingKeys: String, CodingKey {
        case actorId = "actor_id"
    }
}

// MARK: - 错误

enum MomentsServiceError: LocalizedError {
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

// MARK: - 朋友圈 API(后端零改动,基址 = AppBranding.homeFeedBaseURL)

enum MomentsService {
    static let baseURLString: String = AppBranding.homeFeedBaseURL
    private static let apiPrefix: String = AppBranding.homeFeedAPIPrefix
    private static let defaultTimeout: TimeInterval = 12

    /// 与 web/moments.js 一致的固定头像映射(actors.avatar 为空时按 id 兜底)。
    private static let avatarPathByActorID: [Int: String] = [
        1: "avatars/xiazhou.jpg",
        2: "avatars/shenxinghui.jpg",
        3: "avatars/qinche.jpg",
        4: "avatars/lishen.jpg",
        5: "avatars/qiyu.jpg",
        6: "avatars/user.jpg",
        7: "avatars/mephisto.jpg",
    ]

    // MARK: URL 拼接

    /// 把后端返回的相对路径(如 assets/moments/xxx.png、avatars/user.jpg)拼上基址。
    static func assetURL(for relativePath: String) -> URL? {
        let path = relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("..") else { return nil }
        let base = baseURLString.hasSuffix("/")
            ? String(baseURLString.dropLast())
            : baseURLString
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return URL(string: base + "/" + encoded)
    }

    static let coverURL: URL? = assetURL(for: "assets/moments_cover.jpg")

    static func avatarURL(actorId: Int, authorType: String, actorAvatar: String? = nil) -> URL? {
        if authorType == "master" {
            return assetURL(for: "avatars/user.jpg")
        }
        if let avatar = actorAvatar?.trimmingCharacters(in: .whitespacesAndNewlines),
           !avatar.isEmpty,
           let url = assetURL(for: avatar) {
            return url
        }
        if let mapped = avatarPathByActorID[actorId] {
            return assetURL(for: mapped)
        }
        return nil
    }

    // MARK: 端点

    static func fetchActors() async throws -> [MomentsActor] {
        let data = try await perform(path: "/actors")
        return try decode([MomentsActor].self, from: data)
    }

    static func fetchPosts(limit: Int = 15, beforeId: Int? = nil, afterId: Int? = nil) async throws -> MomentsPostsResponse {
        var query = [URLQueryItem(name: "limit", value: String(limit))]
        if let beforeId {
            query.append(URLQueryItem(name: "before_id", value: String(beforeId)))
        }
        if let afterId {
            query.append(URLQueryItem(name: "after_id", value: String(afterId)))
        }
        let data = try await perform(path: "/posts", query: query)
        return try decode(MomentsPostsResponse.self, from: data)
    }

    static func fetchPost(id: Int) async throws -> MomentsPost {
        let data = try await perform(path: "/posts/\(id)")
        return try decode(MomentsPost.self, from: data)
    }

    static func createPost(actorId: Int, content: String) async throws -> MomentsPost {
        let body = MomentsCreatePostBody(actorId: actorId, content: content, images: [])
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/posts", method: "POST", body: payload)
        return try decode(MomentsPost.self, from: data)
    }

    static func createComment(postId: Int, actorId: Int, content: String, parentId: Int? = nil) async throws -> MomentsComment {
        let body = MomentsCreateCommentBody(actorId: actorId, content: content, parentId: parentId)
        let payload = try JSONEncoder().encode(body)
        let data = try await perform(path: "/posts/\(postId)/comments", method: "POST", body: payload)
        return try decode(MomentsComment.self, from: data)
    }

    @discardableResult
    static func like(postId: Int, actorId: Int) async throws -> MomentsLikeResponse {
        let payload = try JSONEncoder().encode(MomentsLikeBody(actorId: actorId))
        let data = try await perform(path: "/posts/\(postId)/likes", method: "POST", body: payload)
        return try decode(MomentsLikeResponse.self, from: data)
    }

    @discardableResult
    static func unlike(postId: Int, actorId: Int) async throws -> MomentsLikeResponse {
        let query = [URLQueryItem(name: "actor_id", value: String(actorId))]
        let data = try await perform(path: "/posts/\(postId)/likes", method: "DELETE", query: query)
        return try decode(MomentsLikeResponse.self, from: data)
    }

    // MARK: 网络底层

    private static func perform(
        path: String,
        method: String = "GET",
        query: [URLQueryItem] = [],
        body: Data? = nil
    ) async throws -> Data {
        guard var components = URLComponents(string: apiPrefix + path) else {
            throw MomentsServiceError.badURL
        }
        if !query.isEmpty {
            components.queryItems = query
        }
        guard let url = components.url else {
            throw MomentsServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = defaultTimeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let raw = String(data: data.prefix(300), encoding: .utf8) ?? ""
            throw MomentsServiceError.httpStatus(http.statusCode, raw)
        }
        return data
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw MomentsServiceError.decoding
        }
    }
}

// MARK: - 相对时间(对齐 web/moments.js fmtTime)

enum MomentsTime {
    private static let serverFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = .current
        return formatter
    }()

    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static func string(from date: Date = Date()) -> String {
        serverFormatter.string(from: date)
    }

    static func relativeTime(from raw: String, now: Date = Date()) -> String {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "" }
        guard let date = serverFormatter.date(from: value)
            ?? isoFormatter.date(from: value)
            ?? ISO8601DateFormatter().date(from: value) else {
            return ""
        }

        let diff = now.timeIntervalSince(date)
        if diff < 60 { return "刚刚" }
        if diff < 3600 { return "\(Int(diff / 60))分钟前" }

        let calendar = Calendar.current
        let startNow = calendar.startOfDay(for: now)
        let startDate = calendar.startOfDay(for: date)
        let dayDiff = calendar.dateComponents([.day], from: startDate, to: startNow).day ?? 0
        let comps = calendar.dateComponents([.hour, .minute, .month, .day], from: date)

        if dayDiff <= 0 {
            return "\(max(1, Int(diff / 3600)))小时前"
        }
        if dayDiff == 1 {
            return String(format: "昨天 %02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
        }
        if dayDiff > 1 && dayDiff <= 7 {
            return "\(dayDiff)天前"
        }
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日"
    }
}
