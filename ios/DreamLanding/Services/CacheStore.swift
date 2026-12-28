import Foundation

// MARK: - 四模块轻量本地 JSON 窗口缓存(chat / meet / 朋友圈 / 小说)
/// 统一落盘工具:Caches/dl_cache/ 下按模块分文件存 JSON 文本，不缓存任何媒体文件。
/// - 写时修剪:chat/meet 每角色每流最多 30 条，朋友圈最多 30 帖，每本书正文最多最近 3 章
/// - 真相源始终是云端:缓存仅用于进页秒显与断网回看，不做离线编辑
/// - 损坏/解码失败:静默删除文件并返回空，由调用方按无缓存路径重建(不崩不弹窗)
enum CacheStore {
    static let chatWindowLimit = 30
    static let meetWindowLimit = 30
    static let momentsWindowLimit = 30
    static let recentChapterLimit = 3

    private static let directoryName = "dl_cache"
    private static let lock = NSRecursiveLock()

    private struct CachedMessagesPayload: Codable {
        var messages: [ChatMessage]
    }

    private struct CachedMomentsPayload: Codable {
        var posts: [MomentsPost]
    }

    private struct CachedStoriesPayload: Codable {
        var stories: [StoryBook]
    }

    private struct CachedStoryDetailPayload: Codable {
        var story: StoryBook
    }

    private struct CachedChaptersPayload: Codable {
        var chapters: [StoryChapterFull]
    }

    // MARK: 文件位置(Caches/dl_cache，系统磁盘紧张时可自动回收)

    private static func directoryURLUnlocked() -> URL? {
        let fileManager = FileManager.default
        guard let caches = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let directory = caches.appendingPathComponent(directoryName, isDirectory: true)
        var isDirectory: ObjCBool = false
        if fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue {
            return directory
        }
        do {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        } catch {
            return nil
        }
    }

    private static func fileURLUnlocked(_ fileName: String, in directory: URL) -> URL? {
        guard !fileName.isEmpty,
              fileName == (fileName as NSString).lastPathComponent,
              !fileName.contains("..") else { return nil }
        return directory.appendingPathComponent(fileName)
    }

    /// 角色 id 作为文件名片段:只允许 ASCII 字母数字 / _ / -，其余 percent 编码；非法输入直接跳过缓存。
    static func safeFileComponent(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.count <= 80, !trimmed.contains("..") else { return nil }
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-")
        guard let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: allowed),
              !encoded.isEmpty, encoded.count <= 200 else { return nil }
        return encoded
    }

    // MARK: 底层 JSON 读写(损坏静默丢弃)

    private static func decodeUnlocked<T: Decodable>(_ type: T.Type, fileName: String) -> T? {
        guard let directory = directoryURLUnlocked(),
              let url = fileURLUnlocked(fileName, in: directory) else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            try? FileManager.default.removeItem(at: url)
            return nil
        }
    }

    @discardableResult
    private static func encodeUnlocked<T: Encodable>(_ value: T, fileName: String) -> Bool {
        guard let directory = directoryURLUnlocked(),
              let url = fileURLUnlocked(fileName, in: directory) else { return false }
        guard let data = try? JSONEncoder().encode(value) else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    private static func removeUnlocked(fileName: String) {
        guard let directory = directoryURLUnlocked(),
              let url = fileURLUnlocked(fileName, in: directory) else { return }
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: chat / meet(每角色每流 30 条)

    private static func isValidCachedMessage(_ message: ChatMessage) -> Bool {
        guard message.seq > 0, !message.role.isEmpty, !message.kind.isEmpty else { return false }
        let content = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
        let media = (message.mediaPath ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return !content.isEmpty || !media.isEmpty || message.meta != nil
    }

    private static func normalizeMessages(_ messages: [ChatMessage], limit: Int) -> [ChatMessage] {
        var bySeq: [Int: ChatMessage] = [:]
        for message in messages.sorted(by: { $0.seq < $1.seq }) where message.seq > 0 {
            bySeq[message.seq] = message
        }
        return Array(bySeq.values.sorted { $0.seq < $1.seq }.suffix(max(0, limit)))
    }

    static func loadChatMessages(charId: String) -> [ChatMessage] {
        lock.lock()
        defer { lock.unlock() }
        let id = charId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let component = safeFileComponent(id) else { return [] }
        let fileName = "chat_\(component).json"
        guard let payload = decodeUnlocked(CachedMessagesPayload.self, fileName: fileName) else {
            return []
        }
        // 语法合法但缺关键字段的旧/坏结构一律按损坏丢弃重建
        guard payload.messages.allSatisfy({ isValidCachedMessage($0) }) else {
            removeUnlocked(fileName: fileName)
            return []
        }
        let messages = payload.messages.filter {
            $0.seq > 0 && $0.isVisibleInChat && ($0.charId.isEmpty || $0.charId == id)
        }
        return normalizeMessages(messages, limit: chatWindowLimit)
    }

    @discardableResult
    static func saveChatMessages(_ messages: [ChatMessage], charId: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let id = charId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let component = safeFileComponent(id) else { return false }
        let fileName = "chat_\(component).json"
        let normalized = normalizeMessages(
            messages.filter {
                isValidCachedMessage($0) && $0.isVisibleInChat && ($0.charId.isEmpty || $0.charId == id)
            },
            limit: chatWindowLimit
        )
        if normalized.isEmpty {
            removeUnlocked(fileName: fileName)
            return true
        }
        return encodeUnlocked(CachedMessagesPayload(messages: normalized), fileName: fileName)
    }

    static func loadMeetMessages(charId: String) -> [ChatMessage] {
        lock.lock()
        defer { lock.unlock() }
        let id = charId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let component = safeFileComponent(id) else { return [] }
        let fileName = "meet_\(component).json"
        guard let payload = decodeUnlocked(CachedMessagesPayload.self, fileName: fileName) else {
            return []
        }
        guard payload.messages.allSatisfy({ isValidCachedMessage($0) }) else {
            removeUnlocked(fileName: fileName)
            return []
        }
        let messages = payload.messages.filter {
            $0.seq > 0 && $0.isVisibleInMeet && ($0.charId.isEmpty || $0.charId == id)
        }
        return normalizeMessages(messages, limit: meetWindowLimit)
    }

    @discardableResult
    static func saveMeetMessages(_ messages: [ChatMessage], charId: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let id = charId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let component = safeFileComponent(id) else { return false }
        let fileName = "meet_\(component).json"
        let normalized = normalizeMessages(
            messages.filter {
                isValidCachedMessage($0) && $0.isVisibleInMeet && ($0.charId.isEmpty || $0.charId == id)
            },
            limit: meetWindowLimit
        )
        if normalized.isEmpty {
            removeUnlocked(fileName: fileName)
            return true
        }
        return encodeUnlocked(CachedMessagesPayload(messages: normalized), fileName: fileName)
    }

    // MARK: 朋友圈(最新 30 帖，图片不落盘)

    private static func normalizePosts(_ posts: [MomentsPost]) -> [MomentsPost] {
        var byId: [Int: MomentsPost] = [:]
        for post in posts where post.id > 0 {
            byId[post.id] = post
        }
        return Array(byId.values.sorted { $0.id > $1.id }.prefix(momentsWindowLimit))
    }

    private static func isValidCachedPost(_ post: MomentsPost) -> Bool {
        guard post.id > 0 else { return false }
        if !post.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        if !post.images.isEmpty { return true }
        if !post.authorName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        if !post.authorType.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        return !post.createdAt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func loadMomentsPosts() -> [MomentsPost] {
        lock.lock()
        defer { lock.unlock() }
        let fileName = "moments.json"
        guard let payload = decodeUnlocked(CachedMomentsPayload.self, fileName: fileName) else {
            return []
        }
        guard payload.posts.allSatisfy({ isValidCachedPost($0) }) else {
            removeUnlocked(fileName: fileName)
            return []
        }
        return normalizePosts(payload.posts)
    }

    @discardableResult
    static func saveMomentsPosts(_ posts: [MomentsPost]) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let normalized = normalizePosts(posts.filter { isValidCachedPost($0) })
        if normalized.isEmpty {
            removeUnlocked(fileName: "moments.json")
            return true
        }
        return encodeUnlocked(CachedMomentsPayload(posts: normalized), fileName: "moments.json")
    }

    // MARK: 小说书架 + 详情(目录)

    private static func normalizeStories(_ stories: [StoryBook]) -> [StoryBook] {
        var seen = Set<Int>()
        var out: [StoryBook] = []
        for book in stories where isValidCachedStory(book) {
            if seen.insert(book.id).inserted {
                out.append(book)
            }
        }
        return out
    }

    private static func isValidCachedStory(_ story: StoryBook) -> Bool {
        story.id > 0 && !story.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private static func isValidCachedChapterSummaries(_ chapters: [StoryChapterSummary]?) -> Bool {
        guard let chapters else { return true }
        return chapters.allSatisfy { $0.id > 0 && !$0.kind.isEmpty }
    }

    static func loadStories() -> [StoryBook] {
        lock.lock()
        defer { lock.unlock() }
        let fileName = "stories.json"
        guard let payload = decodeUnlocked(CachedStoriesPayload.self, fileName: fileName) else {
            return []
        }
        guard payload.stories.allSatisfy({ isValidCachedStory($0) }) else {
            removeUnlocked(fileName: fileName)
            return []
        }
        return normalizeStories(payload.stories)
    }

    @discardableResult
    static func saveStories(_ stories: [StoryBook]) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        let normalized = normalizeStories(stories)
        if normalized.isEmpty {
            removeUnlocked(fileName: "stories.json")
            return true
        }
        return encodeUnlocked(CachedStoriesPayload(stories: normalized), fileName: "stories.json")
    }

    static func loadStoryDetail(id: Int) -> StoryBook? {
        lock.lock()
        defer { lock.unlock() }
        guard id > 0 else { return nil }
        let fileName = "story_\(id).json"
        guard let payload = decodeUnlocked(CachedStoryDetailPayload.self, fileName: fileName) else {
            return nil
        }
        guard payload.story.id == id,
              isValidCachedStory(payload.story),
              isValidCachedChapterSummaries(payload.story.chapters) else {
            removeUnlocked(fileName: fileName)
            return nil
        }
        return payload.story
    }

    @discardableResult
    static func saveStoryDetail(_ story: StoryBook) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard isValidCachedStory(story), isValidCachedChapterSummaries(story.chapters) else { return false }
        return encodeUnlocked(
            CachedStoryDetailPayload(story: story),
            fileName: "story_\(story.id).json"
        )
    }

    // MARK: 小说正文(每本书只保留最近读的 3 章，最新读取排最前，超 3 删最旧)

    private static func chapterFileName(_ storyId: Int) -> String {
        "story_\(storyId)_chapters.json"
    }

    private static func isValidCachedChapter(_ chapter: StoryChapterFull, storyId: Int) -> Bool {
        guard chapter.id > 0, !chapter.kind.isEmpty else { return false }
        if let chapterStoryId = chapter.storyId { return chapterStoryId == storyId }
        return true
    }

    private static func normalizeChapters(_ chapters: [StoryChapterFull]) -> [StoryChapterFull] {
        var seen = Set<Int>()
        var out: [StoryChapterFull] = []
        for chapter in chapters where chapter.id > 0 && !chapter.kind.isEmpty {
            if seen.insert(chapter.id).inserted {
                out.append(chapter)
                if out.count >= recentChapterLimit { break }
            }
        }
        return out
    }

    static func loadStoryChapters(storyId: Int) -> [StoryChapterFull] {
        lock.lock()
        defer { lock.unlock() }
        guard storyId > 0 else { return [] }
        let fileName = chapterFileName(storyId)
        guard let payload = decodeUnlocked(
            CachedChaptersPayload.self,
            fileName: fileName
        ) else { return [] }
        guard payload.chapters.allSatisfy({ isValidCachedChapter($0, storyId: storyId) }) else {
            removeUnlocked(fileName: fileName)
            return []
        }
        return normalizeChapters(payload.chapters)
    }

    @discardableResult
    static func saveStoryChapters(_ chapters: [StoryChapterFull], storyId: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard storyId > 0 else { return false }
        let fileName = chapterFileName(storyId)
        let normalized = normalizeChapters(
            chapters.filter { isValidCachedChapter($0, storyId: storyId) }
        )
        if normalized.isEmpty {
            removeUnlocked(fileName: fileName)
            return true
        }
        return encodeUnlocked(CachedChaptersPayload(chapters: normalized), fileName: fileName)
    }

    /// 读/拉到一章新版:覆盖同章节旧版并移到最前，只保留最近 3 章(最旧自动淘汰)。
    @discardableResult
    static func storeRecentChapter(_ chapter: StoryChapterFull, storyId: Int) -> [StoryChapterFull] {
        lock.lock()
        defer { lock.unlock() }
        guard storyId > 0, isValidCachedChapter(chapter, storyId: storyId) else { return [] }
        let fileName = chapterFileName(storyId)
        let payload = decodeUnlocked(CachedChaptersPayload.self, fileName: fileName)
        let existing = payload?.chapters.filter {
            isValidCachedChapter($0, storyId: storyId)
        } ?? []
        var list = existing.filter { $0.id != chapter.id }
        list.insert(chapter, at: 0)
        let normalized = normalizeChapters(list)
        encodeUnlocked(CachedChaptersPayload(chapters: normalized), fileName: fileName)
        return normalized
    }
}
