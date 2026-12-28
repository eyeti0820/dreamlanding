import Foundation
import Combine

// MARK: - 数据模型(字段对齐 GA家园系统 server/app/routers/stories.py)

/// 故事书(列表项 / 详情共用)。列表接口返回 `{count, stories}` 对象，也兼容纯数组。
struct StoryBook: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let cast: [String]
    let enabled: Bool
    let chapterCount: Int
    /// 仅统计 kind=='chapter' 的正文章节数(master_note 纸条不占章)。
    let chapterByChars: Int?
    let lastChapterAt: String?
    let createdAt: String?
    /// 故事背景前缀(仅 HomeFeedMonitor 故事签名用于判新；不展示、不参与阅读器排版)。
    let background: String?
    /// 故事圣经更新时间(同上，仅参与故事签名)。
    let bibleUpdatedAt: String?
    /// 接口是否显式携带 chapter_count(旧版 HomeFeedMonitor 故事签名按“三字段是否 nil”判空，需保留字段存在性)。
    let hasChapterCountField: Bool
    /// 仅详情接口 `GET /api/stories/{sid}` 携带目录；列表项为 nil。
    let chapters: [StoryChapterSummary]?

    enum CodingKeys: String, CodingKey {
        case id, title, cast, enabled, chapters, background
        case chapterCount = "chapter_count"
        case chapterByChars = "chapter_by_chars"
        case lastChapterAt = "last_chapter_at"
        case createdAt = "created_at"
        case bibleUpdatedAt = "bible_updated_at"
        case hasChapterCountField = "has_chapter_count"
    }

    init(id: Int, title: String, cast: [String] = [], enabled: Bool = true,
         chapterCount: Int = 0, chapterByChars: Int? = nil,
         lastChapterAt: String? = nil, createdAt: String? = nil,
         background: String? = nil, bibleUpdatedAt: String? = nil,
         hasChapterCountField: Bool = true,
         chapters: [StoryChapterSummary]? = nil) {
        self.id = id
        self.title = title
        self.cast = cast
        self.enabled = enabled
        self.chapterCount = chapterCount
        self.chapterByChars = chapterByChars
        self.lastChapterAt = lastChapterAt
        self.createdAt = createdAt
        self.background = background
        self.bibleUpdatedAt = bibleUpdatedAt
        self.hasChapterCountField = hasChapterCountField
        self.chapters = chapters
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        let rawTitle = try box.decodeIfPresent(String.self, forKey: .title) ?? ""
        title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        cast = try box.decodeIfPresent([String].self, forKey: .cast) ?? []
        if let flag = try? box.decodeIfPresent(Bool.self, forKey: .enabled) {
            enabled = flag
        } else if let intFlag = try? box.decodeIfPresent(Int.self, forKey: .enabled) {
            enabled = intFlag != 0
        } else {
            enabled = false
        }
        chapterCount = try box.decodeIfPresent(Int.self, forKey: .chapterCount) ?? 0
        chapterByChars = try box.decodeIfPresent(Int.self, forKey: .chapterByChars)
        lastChapterAt = try box.decodeIfPresent(String.self, forKey: .lastChapterAt)
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt)
        background = try? box.decodeIfPresent(String.self, forKey: .background)
        bibleUpdatedAt = try? box.decodeIfPresent(String.self, forKey: .bibleUpdatedAt)
        hasChapterCountField = box.contains(.chapterCount)
            || ((try? box.decodeIfPresent(Bool.self, forKey: .hasChapterCountField)) ?? false)
        chapters = try box.decodeIfPresent([StoryChapterSummary].self, forKey: .chapters)
    }

    /// 书架展示用章节数：优先后端按 kind='chapter' 统计的 chapter_by_chars。
    var displayChapterCount: Int {
        chapterByChars ?? chapterCount
    }

    /// 目录：只保留 kind=='chapter' 的正文章节(master_note 主人纸条 / master_seg 一律过滤)，按 idx 升序。
    var chapterList: [StoryChapterSummary] {
        (chapters ?? [])
            .filter { $0.kind == "chapter" }
            .sorted { lhs, rhs in
                if lhs.idx != rhs.idx { return lhs.idx < rhs.idx }
                return lhs.id < rhs.id
            }
    }
}

/// 目录章节(不含正文，只有字数 chars)。
struct StoryChapterSummary: Codable, Identifiable, Hashable {
    let id: Int
    let idx: Int
    let kind: String
    let authorSlug: String?
    let title: String?
    let summary: String?
    let createdAt: String?
    let chars: Int

    enum CodingKeys: String, CodingKey {
        case id, idx, kind, title, summary, chars
        case authorSlug = "author_slug"
        case createdAt = "created_at"
    }

    init(id: Int, idx: Int, kind: String = "chapter", authorSlug: String? = nil,
         title: String? = nil, summary: String? = nil, createdAt: String? = nil, chars: Int = 0) {
        self.id = id
        self.idx = idx
        self.kind = kind
        self.authorSlug = authorSlug
        self.title = title
        self.summary = summary
        self.createdAt = createdAt
        self.chars = chars
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        idx = try box.decodeIfPresent(Int.self, forKey: .idx) ?? 0
        kind = try box.decodeIfPresent(String.self, forKey: .kind) ?? ""
        authorSlug = try box.decodeIfPresent(String.self, forKey: .authorSlug)
        title = try box.decodeIfPresent(String.self, forKey: .title)
        summary = try box.decodeIfPresent(String.self, forKey: .summary)
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt)
        chars = try box.decodeIfPresent(Int.self, forKey: .chars) ?? 0
    }

    var displayTitle: String {
        let trimmed = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名章节" : trimmed
    }
}

/// 单章全文(`GET /api/stories/{sid}/chapters/{cid}` 才带 content)。
struct StoryChapterFull: Codable, Identifiable, Hashable {
    let id: Int
    let storyId: Int?
    let idx: Int
    let kind: String
    let authorSlug: String?
    let title: String?
    let content: String
    let summary: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, idx, kind, title, content, summary
        case storyId = "story_id"
        case authorSlug = "author_slug"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: CodingKeys.self)
        id = try box.decode(Int.self, forKey: .id)
        storyId = try box.decodeIfPresent(Int.self, forKey: .storyId)
        idx = try box.decodeIfPresent(Int.self, forKey: .idx) ?? 0
        kind = try box.decodeIfPresent(String.self, forKey: .kind) ?? ""
        authorSlug = try box.decodeIfPresent(String.self, forKey: .authorSlug)
        title = try box.decodeIfPresent(String.self, forKey: .title)
        content = try box.decodeIfPresent(String.self, forKey: .content) ?? ""
        summary = try box.decodeIfPresent(String.self, forKey: .summary)
        createdAt = try box.decodeIfPresent(String.self, forKey: .createdAt)
    }

    var displayTitle: String {
        let trimmed = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名章节" : trimmed
    }
}

private struct StoryListEnvelope: Decodable {
    let stories: [StoryBook]?
}

// MARK: - 错误

enum StoryServiceError: LocalizedError {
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

// MARK: - 故事 API(只读 GET；后端零改动，基址 = AppBranding.homeFeedBaseURL，照抄 MomentsService 模式)

enum StoryService {
    static let baseURLString: String = AppBranding.homeFeedBaseURL
    private static let apiPrefix: String = AppBranding.homeFeedAPIPrefix
    private static let defaultTimeout: TimeInterval = 12

    // MARK: 端点(仅 GET，不碰任何写端点)

    /// GET /api/stories → 全部故事(书架)。线上返回 `{count, stories}`，同时兼容数组。
    static func fetchStories() async throws -> [StoryBook] {
        let data = try await perform(path: "/stories")
        if let array = try? JSONDecoder().decode([StoryBook].self, from: data) {
            return array
        }
        if let envelope = try? JSONDecoder().decode(StoryListEnvelope.self, from: data) {
            return envelope.stories ?? []
        }
        throw StoryServiceError.decoding
    }

    /// GET /api/stories/{sid} → 书详情(含 chapters 目录，不含正文字段)。
    static func fetchStory(id: Int) async throws -> StoryBook {
        let data = try await perform(path: "/stories/\(id)")
        return try decode(StoryBook.self, from: data)
    }

    /// GET /api/stories/{sid}/chapters/{cid} → 单章全文(含 content)。
    static func fetchChapter(storyId: Int, chapterId: Int) async throws -> StoryChapterFull {
        let data = try await perform(path: "/stories/\(storyId)/chapters/\(chapterId)")
        return try decode(StoryChapterFull.self, from: data)
    }

    // MARK: 网络底层(与 MomentsService 同构)

    private static func perform(path: String) async throws -> Data {
        guard var components = URLComponents(string: apiPrefix + path) else {
            throw StoryServiceError.badURL
        }
        components.queryItems = nil
        guard let url = components.url else {
            throw StoryServiceError.badURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = defaultTimeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let raw = String(data: data.prefix(300), encoding: .utf8) ?? ""
            throw StoryServiceError.httpStatus(http.statusCode, raw)
        }
        return data
    }

    private static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            throw StoryServiceError.decoding
        }
    }
}

// MARK: - 阅读进度本地存储(后端无进度 API；存 UserDefaults，键 dl_story_progress)

/// 每本书最后读到的一章 + 恢复位置。JSON 形态:{ "20": { "cid": 252, "idx": 1, "title": "...", "updated_at": ... } }
struct StoryProgress: Codable, Equatable {
    var chapterId: Int
    var chapterIdx: Int
    var chapterTitle: String
    var updatedAt: TimeInterval

    enum CodingKeys: String, CodingKey {
        case chapterId = "cid"
        case chapterIdx = "idx"
        case chapterTitle = "title"
        case updatedAt = "updated_at"
    }

    init(chapterId: Int, chapterIdx: Int, chapterTitle: String,
         updatedAt: TimeInterval = Date().timeIntervalSince1970) {
        self.chapterId = chapterId
        self.chapterIdx = chapterIdx
        self.chapterTitle = chapterTitle
        self.updatedAt = updatedAt
    }
}

final class StoryProgressStore: ObservableObject {
    static let storageKey = "dl_story_progress"

    @Published private(set) var entries: [Int: StoryProgress] = [:]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.entries = Self.load(from: defaults)
    }

    func entry(for storyId: Int) -> StoryProgress? {
        entries[storyId]
    }

    func record(storyId: Int, chapter: StoryChapterSummary) {
        record(
            storyId: storyId,
            chapterId: chapter.id,
            chapterIdx: chapter.idx,
            chapterTitle: chapter.title ?? ""
        )
    }

    func record(storyId: Int, chapterId: Int, chapterIdx: Int, chapterTitle: String) {
        let clean = chapterTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = clean.isEmpty ? "未命名章节" : clean
        if let existing = entries[storyId],
           existing.chapterId == chapterId,
           existing.chapterIdx == chapterIdx,
           existing.chapterTitle == title {
            return
        }
        entries[storyId] = StoryProgress(
            chapterId: chapterId,
            chapterIdx: chapterIdx,
            chapterTitle: title
        )
        persist()
    }

    private static func load(from defaults: UserDefaults) -> [Int: StoryProgress] {
        guard let data = defaults.data(forKey: storageKey),
              let raw = try? JSONDecoder().decode([String: StoryProgress].self, from: data) else {
            return [:]
        }
        var result: [Int: StoryProgress] = [:]
        for (key, value) in raw {
            if let sid = Int(key) {
                result[sid] = value
            }
        }
        return result
    }

    private func persist() {
        var raw: [String: StoryProgress] = [:]
        for (sid, value) in entries {
            raw[String(sid)] = value
        }
        guard let data = try? JSONEncoder().encode(raw) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }
}

// MARK: - 角色与文本工具(对齐 web/stories.js 的 CAST 映射)

enum StoryCast {
    static let names: [String: String] = [
        "xiazhou": "夏以昼",
        "shenxinghui": "沈星回",
        "qinche": "秦彻",
        "lishen": "黎深",
        "qiyu": "祁煜",
    ]

    static func name(for slug: String?) -> String {
        guard let slug, !slug.isEmpty, let mapped = names[slug.lowercased()] else {
            return "佚名"
        }
        return mapped
    }
}

enum StoryFormat {
    private static let countFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    static func wordCount(_ count: Int) -> String {
        let value = max(0, count)
        let text = countFormatter.string(from: NSNumber(value: value)) ?? "\(value)"
        return "\(text) 字"
    }

    static func chapterNumber(_ idx: Int) -> String {
        String(format: "%02d", max(0, idx))
    }

    /// 正文分词：兼容字面量 "\n"、规范化换行、去空行，逐段返回(不含缩进，渲染时再加)。
    static func paragraphs(from raw: String) -> [String] {
        let normalized = raw
            .replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        return normalized
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
}

enum StoryTime {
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

    static func date(from raw: String?) -> Date? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        return serverFormatter.date(from: value)
            ?? isoFormatter.date(from: value)
            ?? ISO8601DateFormatter().date(from: value)
    }

    /// 相对更新时间："刚刚" / "3分钟前" / "3小时前" / "昨天" / "5天前" / "11月16日"。
    static func relativeUpdate(from raw: String?, now: Date = Date()) -> String {
        guard let date = date(from: raw) else { return "未开笔" }
        let diff = max(0, now.timeIntervalSince(date))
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
        let comps = calendar.dateComponents([.month, .day], from: date)
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日"
    }

    static func shortDate(from raw: String?) -> String {
        guard let date = date(from: raw) else { return "" }
        let comps = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日"
    }
}
