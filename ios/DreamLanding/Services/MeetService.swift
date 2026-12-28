import Foundation
import CryptoKit
import UIKit

// MARK: - 见面场景目录(照抄 Chat/web/index.html：BASE_ROOMS / MEET_COMMON / CHAR_SCENES)

struct MeetSceneGroup: Identifiable, Hashable {
    let name: String
    let rooms: [String]
    var id: String { name }
}

enum MeetSceneCatalog {
    static let baseRooms = ["卧室", "客厅", "书房", "厨房", "浴室", "阳台"]
    static let common = ["兔咪火锅", "甜品店", "Twinkle潮玩店", "奶茶店"]
    static let maxSceneLength = 30
    static let maxNoteLength = 40

    /// 顺序与 web 版 CHAR_SCENES 对象键顺序一致(一级场景 → 二级房间)。
    static let groupsByChar: [String: [MeetSceneGroup]] = [
        "xiazhou": [
            MeetSceneGroup(name: "远空舰队", rooms: []),
            MeetSceneGroup(name: "执舰官办公室", rooms: []),
            MeetSceneGroup(name: "天行浮岛的家", rooms: baseRooms),
            MeetSceneGroup(name: "小墨的家（临空）", rooms: baseRooms),
            MeetSceneGroup(name: "临空老宅", rooms: baseRooms),
            MeetSceneGroup(name: "DAA航天署", rooms: [])
        ],
        "shenxinghui": [
            MeetSceneGroup(name: "猎人协会", rooms: []),
            MeetSceneGroup(name: "训练场", rooms: []),
            MeetSceneGroup(name: "禁猎区", rooms: []),
            MeetSceneGroup(name: "沈星回的家（602）", rooms: baseRooms),
            MeetSceneGroup(name: "小墨的家（502）", rooms: baseRooms)
        ],
        "qinche": [
            MeetSceneGroup(name: "N109区·暗点总部", rooms: ["拳击室", "会客室", "落地窗", "卧室", "客厅", "书房", "厨房", "浴室", "武器库"]),
            MeetSceneGroup(name: "拍卖场", rooms: []),
            MeetSceneGroup(name: "小墨的家（临空）", rooms: baseRooms)
        ],
        "lishen": [
            MeetSceneGroup(name: "Asko医院", rooms: ["心外门诊诊室", "手术室"]),
            MeetSceneGroup(name: "黎深的家（别墅）", rooms: baseRooms + ["院子", "别墅一楼", "别墅二楼"]),
            MeetSceneGroup(name: "小墨的家（临空猎人公寓）", rooms: baseRooms)
        ],
        "qiyu": [
            MeetSceneGroup(name: "画室", rooms: []),
            MeetSceneGroup(name: "画展", rooms: []),
            MeetSceneGroup(name: "白沙湾别墅", rooms: baseRooms + ["画室", "私人沙滩"]),
            MeetSceneGroup(name: "小墨的家（临空）", rooms: baseRooms + ["画室", "浴缸"])
        ]
    ]

    static func groups(for charId: String) -> [MeetSceneGroup] {
        groupsByChar[charId] ?? []
    }

    private static let trimSet: CharacterSet = {
        var set = CharacterSet.whitespacesAndNewlines
        set.insert(charactersIn: "　")
        return set
    }()

    /// 单行、去首尾空白、剥控制符/换行，并截断到后端上限(30 字)。
    static func normalizedScene(_ raw: String) -> String {
        let singleLine = raw.components(separatedBy: .newlines).joined()
        let cleaned = String(String.UnicodeScalarView(singleLine.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
        }))
        let trimmed = cleaned.trimmingCharacters(in: trimSet)
        return String(trimmed.unicodeScalars.prefix(maxSceneLength))
    }

    /// 便签：单行、去首尾空白、剥控制符/换行，并截断到后端上限(40 字)。
    static func normalizedNote(_ raw: String) -> String {
        let singleLine = raw.components(separatedBy: .newlines).joined()
        let cleaned = String(String.UnicodeScalarView(singleLine.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
        }))
        let trimmed = cleaned.trimmingCharacters(in: trimSet)
        return String(trimmed.unicodeScalars.prefix(maxNoteLength))
    }

    /// 完整场景名 = 一级 · 房间；无房间时退化为一级名。
    static func sceneName(group: String, room: String?) -> String {
        guard let room, !room.isEmpty, room != group else { return group }
        return group + "·" + room
    }
}

// MARK: - 本地轻量存储(最近场景 3 条 / 每角色便签草稿)

enum MeetRecentScenesStore {
    static let key = "dl_meet_recent_scenes"
    static let maxCount = 3

    static func load(defaults: UserDefaults = .standard) -> [String] {
        guard let raw = defaults.stringArray(forKey: key) else { return [] }
        var seen = Set<String>()
        var out: [String] = []
        for item in raw {
            let scene = MeetSceneCatalog.normalizedScene(item)
            if !scene.isEmpty, seen.insert(scene).inserted {
                out.append(scene)
                if out.count >= maxCount { break }
            }
        }
        return out
    }

    static func push(_ raw: String, defaults: UserDefaults = .standard) {
        let scene = MeetSceneCatalog.normalizedScene(raw)
        guard !scene.isEmpty else { return }
        var list = load(defaults: defaults).filter { $0 != scene }
        list.insert(scene, at: 0)
        defaults.set(Array(list.prefix(maxCount)), forKey: key)
    }
}

enum MeetNoteStore {
    static let keyPrefix = "dl_meet_note_"

    static func key(for charId: String) -> String { keyPrefix + charId }

    static func load(for charId: String, defaults: UserDefaults = .standard) -> String {
        let raw = defaults.string(forKey: key(for: charId)) ?? ""
        return MeetSceneCatalog.normalizedNote(raw)
    }

    static func save(_ raw: String, for charId: String, defaults: UserDefaults = .standard) {
        let note = MeetSceneCatalog.normalizedNote(raw)
        let key = key(for: charId)
        if note.isEmpty {
            defaults.removeObject(forKey: key)
        } else {
            defaults.set(note, forKey: key)
        }
    }
}

/// 退出见面写请求失败/入口响应丢失时的待纠偏标记：下次进聊天室、发消息前补发 chat(quiet)。
enum MeetPendingExitStore {
    static let keyPrefix = "dl_meet_pending_exit_"

    static func key(for charId: String) -> String { keyPrefix + charId }

    static func isPending(charId: String, defaults: UserDefaults = .standard) -> Bool {
        guard !charId.isEmpty else { return false }
        return defaults.bool(forKey: key(for: charId))
    }

    static func markPending(charId: String, defaults: UserDefaults = .standard) {
        guard !charId.isEmpty else { return }
        defaults.set(true, forKey: key(for: charId))
    }

    static func clear(charId: String, defaults: UserDefaults = .standard) {
        guard !charId.isEmpty else { return }
        defaults.removeObject(forKey: key(for: charId))
    }
}

// MARK: - 纯色背景解析(#RGB/#RRGGBB/#RRGGBBAA/rgb()/rgba()/white/black)

enum ChatBackgroundColorParser {
    static func uiColor(from raw: String) -> UIColor? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let lower = text.lowercased()

        if lower.hasPrefix("#") {
            let hex = String(lower.dropFirst())
            guard let rgba = parseHex(hex) else { return nil }
            return UIColor(red: rgba.r, green: rgba.g, blue: rgba.b, alpha: rgba.a)
        }

        if lower.hasPrefix("rgb(") || lower.hasPrefix("rgba("), lower.hasSuffix(")") {
            guard let open = lower.firstIndex(of: "(") else { return nil }
            let inner = lower[lower.index(after: open)..<lower.index(before: lower.endIndex)]
            let parts = inner
                .split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" || $0 == "\t" })
                .map(String.init)
            guard parts.count == 3 || parts.count == 4 else { return nil }
            guard let r = channel(parts[0]), let g = channel(parts[1]), let b = channel(parts[2]) else {
                return nil
            }
            var a: CGFloat = 1
            if parts.count == 4 {
                guard let alpha = parseAlpha(parts[3]) else { return nil }
                a = alpha
            }
            return UIColor(red: r, green: g, blue: b, alpha: a)
        }

        switch lower {
        case "white": return UIColor(white: 1, alpha: 1)
        case "black": return UIColor(white: 0, alpha: 1)
        default: return nil
        }
    }

    private static func parseHex(_ hex: String) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat)? {
        let chars = Array(hex)
        guard chars.allSatisfy({ $0.isHexDigit }) else { return nil }
        func value(_ slice: ArraySlice<Character>) -> CGFloat? {
            var result: UInt64 = 0
            for ch in slice {
                guard let digit = ch.hexDigitValue else { return nil }
                result = result * 16 + UInt64(digit)
            }
            return CGFloat(result)
        }
        switch chars.count {
        case 3:
            guard let r = value(chars[0...0]), let g = value(chars[1...1]), let b = value(chars[2...2]) else {
                return nil
            }
            return (r / 15, g / 15, b / 15, 1)
        case 4:
            guard let r = value(chars[0...0]), let g = value(chars[1...1]), let b = value(chars[2...2]),
                  let a = value(chars[3...3]) else { return nil }
            return (r / 15, g / 15, b / 15, a / 15)
        case 6:
            guard let r = value(chars[0...1]), let g = value(chars[2...3]), let b = value(chars[4...5]) else {
                return nil
            }
            return (r / 255, g / 255, b / 255, 1)
        case 8:
            guard let r = value(chars[0...1]), let g = value(chars[2...3]), let b = value(chars[4...5]),
                  let a = value(chars[6...7]) else { return nil }
            return (r / 255, g / 255, b / 255, a / 255)
        default:
            return nil
        }
    }

    private static func channel(_ raw: String) -> CGFloat? {
        if raw.hasSuffix("%") {
            guard let value = Double(raw.dropLast()), value.isFinite else { return nil }
            return CGFloat(min(1, max(0, value / 100)))
        }
        guard let value = Double(raw), value.isFinite else { return nil }
        return CGFloat(min(1, max(0, value / 255)))
    }

    private static func parseAlpha(_ raw: String) -> CGFloat? {
        if raw.hasSuffix("%") {
            guard let value = Double(raw.dropLast()), value.isFinite else { return nil }
            return CGFloat(min(1, max(0, value / 100)))
        }
        guard let value = Double(raw), value.isFinite else { return nil }
        return CGFloat(min(1, max(0, value)))
    }
}

// MARK: - 聊天背景只读渲染 + 共享本地缓存(ChatView / MeetView 共用同一实例与同一份磁盘缓存)

@MainActor
final class ChatBackgroundStore: ObservableObject {
    static let shared = ChatBackgroundStore()

    enum Render {
        case plain
        case color(UIColor)
        case image(UIImage)
    }

    @Published private(set) var renders: [String: Render] = [:]
    @Published private(set) var avatarUserPath: String?

    private struct DiskIndex: Codable {
        var settings: [String: ChatBgSetting]
        var files: [String: FileRecord]

        init(settings: [String: ChatBgSetting] = [:], files: [String: FileRecord] = [:]) {
            self.settings = settings
            self.files = files
        }

        enum CodingKeys: String, CodingKey { case settings, files }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            let lossySettings = (try? box.decode([String: LossyBgSetting].self, forKey: .settings)) ?? [:]
            settings = lossySettings.compactMapValues { $0.item }
            let lossyFiles = (try? box.decode([String: LossyFileRecord].self, forKey: .files)) ?? [:]
            files = lossyFiles.compactMapValues { $0.item }
        }
    }

    private struct LossyBgSetting: Decodable {
        let item: ChatBgSetting?
        init(from decoder: Decoder) throws {
            item = try? ChatBgSetting(from: decoder)
        }
    }

    private struct FileRecord: Codable {
        var urlKey: String
        var fileName: String
        var sha256: String
        var etag: String?
        var lastModified: String?
        var byteCount: Int
        var updatedAt: TimeInterval

        init(urlKey: String, fileName: String, sha256: String, etag: String?,
             lastModified: String?, byteCount: Int, updatedAt: TimeInterval) {
            self.urlKey = urlKey
            self.fileName = fileName
            self.sha256 = sha256
            self.etag = etag
            self.lastModified = lastModified
            self.byteCount = byteCount
            self.updatedAt = updatedAt
        }

        enum CodingKeys: String, CodingKey {
            case urlKey, fileName, sha256, etag, lastModified, byteCount, updatedAt
        }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            urlKey = try box.decode(String.self, forKey: .urlKey)
            fileName = try box.decode(String.self, forKey: .fileName)
            sha256 = try box.decode(String.self, forKey: .sha256)
            etag = try? box.decode(String.self, forKey: .etag)
            lastModified = try? box.decode(String.self, forKey: .lastModified)
            byteCount = (try? box.decode(Int.self, forKey: .byteCount)) ?? 0
            updatedAt = (try? box.decode(Double.self, forKey: .updatedAt)) ?? 0
        }
    }

    private struct LossyFileRecord: Decodable {
        let item: FileRecord?
        init(from decoder: Decoder) throws {
            item = try? FileRecord(from: decoder)
        }
    }

    private struct HeaderProbe {
        let etag: String?
        let lastModified: String?
    }

    private enum ProbeOutcome {
        case reachable(HeaderProbe)
        case unsupported
        case unavailable
    }

    private enum FetchOutcome {
        case data(Data, HTTPURLResponse)
        case notModified(HTTPURLResponse)
    }

    private enum StoreError: Error {
        case httpStatus
        case tooLarge
        case invalidImage
        case unexpectedNotModified
    }

    private static let maxImageBytes = 12 * 1024 * 1024
    private static let maxMemoryImages = 8

    private let cacheDirectory: URL?
    private var index = DiskIndex()
    private var validatedURLsThisSession = Set<String>()
    private var validatingURLs = Set<String>()
    private var inflightImageTasks: [String: Task<UIImage?, Never>] = [:]
    private var generations: [String: Int] = [:]
    private var imageURLByChar: [String: String] = [:]
    private var memoryImages: [String: UIImage] = [:]

    private init() {
        cacheDirectory = Self.resolveCacheDirectory()
        loadIndex()
    }

    func render(for charId: String) -> Render {
        renders[charId] ?? .plain
    }

    /// 进入聊天/见面页时调用：先展示本地缓存，再静默拉 /api/config 并按 URL / 校验器 / 内容 hash 决定是否重拉。
    /// 全程只读 GET/HEAD，不写任何服务端配置；失败一律保留缓存或回落默认背景。
    func prepare(charId: String) async {
        let id = charId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty else { return }

        generations[id, default: 0] += 1
        let generation = generations[id] ?? 0

        // 1) 先用上次成功的配置 + 本地缓存图秒开(不触网)
        if renders[id] == nil, let cached = index.settings[id] {
            await apply(setting: cached, for: id, generation: generation, cacheOnly: true)
        }

        // 2) 静默拉取最新配置；网络失败保留缓存/上次画面
        let config: ChatConfigResponse
        do {
            config = try await ChatService.fetchConfig()
        } catch {
            return
        }

        guard !config.bgAll.isEmpty else {
            // 配置为空/残缺：不覆盖已有缓存，保留上次画面
            return
        }
        guard generation == generations[id] else { return }
        // 合并配置而非整体覆盖：即使 /api/config 临时只回部分角色，也不丢其余角色缓存
        var mergedSettings = index.settings
        for (key, value) in config.bgAll {
            mergedSettings[key] = value
        }
        index.settings = mergedSettings
        pruneUnreferencedFiles()
        persistIndex()
        if let avatar = config.avatarUser { avatarUserPath = avatar }

        guard let setting = index.settings[id] else {
            clearImageBinding(for: id)
            renders[id] = .plain
            return
        }
        await apply(setting: setting, for: id, generation: generation, cacheOnly: false)
    }

    // MARK: 应用单条配置

    private func apply(setting: ChatBgSetting, for charId: String, generation: Int, cacheOnly: Bool) async {
        switch setting.mode {
        case .none:
            guard generation == generations[charId] else { return }
            clearImageBinding(for: charId)
            renders[charId] = .plain

        case .color:
            guard generation == generations[charId] else { return }
            clearImageBinding(for: charId)
            if let color = ChatBackgroundColorParser.uiColor(from: setting.value) {
                renders[charId] = .color(color)
            } else {
                renders[charId] = .plain
            }

        case .image:
            guard let url = ChatService.assetURL(for: setting.value) else {
                if generation == generations[charId] {
                    clearImageBinding(for: charId)
                    renders[charId] = .plain
                }
                return
            }
            let urlKey = url.absoluteString
            if let record = index.files[urlKey], fileExists(record: record) {
                // 本地有缓存：先展示(若尚未绑定同一 URL)
                if imageURLByChar[charId] != urlKey || renders[charId] == nil {
                    if let image = await loadLocalImage(record: record) {
                        if generation == generations[charId] {
                            imageURLByChar[charId] = urlKey
                            renders[charId] = .image(image)
                        }
                    } else {
                        // 本地文件损坏/解码失败：移除坏记录，非缓存模式立即重下
                        removeRecord(urlKey: urlKey)
                        if cacheOnly {
                            if generation == generations[charId] {
                                clearImageBinding(for: charId)
                                renders[charId] = .plain
                            }
                        } else {
                            await fetchAndApply(url: url, urlKey: urlKey, for: charId, generation: generation)
                        }
                        return
                    }
                }
                if cacheOnly { return }
                // 静默校验：同一 URL 每会话成功后只校验一次；失败不锁死，允许下次进入重试
                if !validatedURLsThisSession.contains(urlKey), validatingURLs.insert(urlKey).inserted {
                    await validate(url: url, urlKey: urlKey, record: record, currentChar: charId, currentGeneration: generation)
                    validatingURLs.remove(urlKey)
                }
            } else {
                if cacheOnly {
                    if generation == generations[charId] {
                        clearImageBinding(for: charId)
                        renders[charId] = .plain
                    }
                    return
                }
                if validatedURLsThisSession.contains(urlKey), let image = memoryImages[urlKey] {
                    if generation == generations[charId] {
                        imageURLByChar[charId] = urlKey
                        renders[charId] = .image(image)
                    }
                    return
                }
                await fetchAndApply(url: url, urlKey: urlKey, for: charId, generation: generation)
            }
        }
    }

    // MARK: 首次拉取 / 静默校验

    private func fetchAndApply(url: URL, urlKey: String, for charId: String, generation: Int) async {
        let image: UIImage?
        if let existing = inflightImageTasks[urlKey] {
            image = await existing.value
        } else {
            let task = Task<UIImage?, Never> { [weak self] in
                guard let self else { return nil }
                return await self.downloadAndStoreImage(url: url, urlKey: urlKey)
            }
            inflightImageTasks[urlKey] = task
            image = await task.value
            if inflightImageTasks[urlKey] == task {
                inflightImageTasks.removeValue(forKey: urlKey)
            }
        }
        guard let image else {
            // 下载/解码失败：保留上次画面；首次无缓存时回落默认背景
            if generation == generations[charId], renders[charId] == nil {
                renders[charId] = .plain
            }
            return
        }
        guard generation == generations[charId] else { return }
        imageURLByChar[charId] = urlKey
        renders[charId] = .image(image)
    }

    /// 同 URL 的首次下载由 inflightImageTasks 合并为一次请求；磁盘/索引只由该任务写入。
    private func downloadAndStoreImage(url: URL, urlKey: String) async -> UIImage? {
        do {
            let outcome = try await Self.fetchImage(url: url, etag: nil, lastModified: nil)
            let data: Data
            let response: HTTPURLResponse
            switch outcome {
            case .data(let fetched, let http):
                data = fetched
                response = http
            case .notModified:
                throw StoreError.unexpectedNotModified
            }
            guard let image = UIImage(data: data) else { throw StoreError.invalidImage }
            let hash = Self.sha256Hex(data)
            let record = FileRecord(
                urlKey: urlKey,
                fileName: Self.fileName(for: urlKey),
                sha256: hash,
                etag: Self.normalizedHeader(response.value(forHTTPHeaderField: "ETag")),
                lastModified: Self.normalizedHeader(response.value(forHTTPHeaderField: "Last-Modified")),
                byteCount: data.count,
                updatedAt: Date().timeIntervalSince1970
            )
            let saved = await writeImageData(data, record: record)
            if saved {
                index.files[urlKey] = record
                persistIndex()
            }
            cacheImage(image, forKey: urlKey)
            validatedURLsThisSession.insert(urlKey)
            return image
        } catch {
            return nil
        }
    }

    /// 回收已不在任何角色当前配置中的旧背景文件/记录(同图共享保留)。
    private func pruneUnreferencedFiles() {
        let referenced = Set(index.settings.values.compactMap { setting -> String? in
            guard setting.mode == .image, let url = ChatService.assetURL(for: setting.value) else { return nil }
            return url.absoluteString
        })
        let staleKeys = index.files.keys.filter { !referenced.contains($0) }
        guard !staleKeys.isEmpty else { return }
        for key in staleKeys {
            if let record = index.files[key], let url = fileURL(for: record) {
                try? FileManager.default.removeItem(at: url)
            }
            index.files.removeValue(forKey: key)
            memoryImages.removeValue(forKey: key)
        }
    }

    private func validate(url: URL, urlKey: String, record: FileRecord,
                          currentChar: String, currentGeneration: Int) async {
        let probeOutcome = await Self.probeHeaders(url: url)
        switch probeOutcome {
        case .unavailable:
            // 网络失败/404：保留本地缓存，下次启动再校验
            return
        case .reachable(let probe):
            if Self.validatorsMatch(probe: probe, record: record) {
                validatedURLsThisSession.insert(urlKey)
                return
            }
        case .unsupported:
            // 服务端不支持 HEAD：退回条件 GET，用内容 hash 判重
            break
        }
        do {
            let outcome = try await Self.fetchImage(url: url, etag: record.etag, lastModified: record.lastModified)
            switch outcome {
            case .notModified(let response):
                updateRecordValidators(urlKey: urlKey, response: response)
                validatedURLsThisSession.insert(urlKey)
                return
            case .data(let data, let response):
                guard let image = UIImage(data: data) else { return }
                let hash = Self.sha256Hex(data)
                if hash == record.sha256 {
                    // 内容 hash 相同：不重写本地文件，只刷新校验元数据
                    updateRecordValidators(urlKey: urlKey, response: response)
                    validatedURLsThisSession.insert(urlKey)
                    return
                }
                let newRecord = FileRecord(
                    urlKey: urlKey,
                    fileName: record.fileName,
                    sha256: hash,
                    etag: Self.normalizedHeader(response.value(forHTTPHeaderField: "ETag")),
                    lastModified: Self.normalizedHeader(response.value(forHTTPHeaderField: "Last-Modified")),
                    byteCount: data.count,
                    updatedAt: Date().timeIntervalSince1970
                )
                let saved = await writeImageData(data, record: newRecord)
                if saved {
                    index.files[urlKey] = newRecord
                    persistIndex()
                }
                cacheImage(image, forKey: urlKey)
                validatedURLsThisSession.insert(urlKey)

                let affected = imageURLByChar.compactMap { $0.value == urlKey ? $0.key : nil }
                for char in affected {
                    if char == currentChar {
                        guard currentGeneration == generations[currentChar] else { continue }
                        renders[char] = .image(image)
                    } else if charStillUses(urlKey: urlKey, charId: char) {
                        renders[char] = .image(image)
                    }
                }
                if currentGeneration == generations[currentChar],
                   imageURLByChar[currentChar] == nil || imageURLByChar[currentChar] == urlKey {
                    imageURLByChar[currentChar] = urlKey
                    renders[currentChar] = .image(image)
                }
            }
        } catch {
            // 校验失败：保留本地缓存
        }
    }

    private func updateRecordValidators(urlKey: String, response: HTTPURLResponse) {
        guard var existing = index.files[urlKey] else { return }
        if let etag = Self.normalizedHeader(response.value(forHTTPHeaderField: "ETag")) {
            existing.etag = etag
        }
        if let lastModified = Self.normalizedHeader(response.value(forHTTPHeaderField: "Last-Modified")) {
            existing.lastModified = lastModified
        }
        index.files[urlKey] = existing
        persistIndex()
    }

    private func charStillUses(urlKey: String, charId: String) -> Bool {
        guard let setting = index.settings[charId], setting.mode == .image,
              let url = ChatService.assetURL(for: setting.value) else { return false }
        return url.absoluteString == urlKey
    }

    // MARK: 本地缓存读写

    private func loadLocalImage(record: FileRecord) async -> UIImage? {
        if let cached = memoryImages[record.urlKey] { return cached }
        guard let url = fileURL(for: record) else { return nil }
        let path = url.path
        let data = await Task.detached(priority: .utility) {
            try? Data(contentsOf: URL(fileURLWithPath: path))
        }.value
        guard let data, let image = UIImage(data: data) else { return nil }
        cacheImage(image, forKey: record.urlKey)
        return image
    }

    private func writeImageData(_ data: Data, record: FileRecord) async -> Bool {
        guard let url = fileURL(for: record) else { return false }
        let path = url.path
        return await Task.detached(priority: .utility) {
            do {
                try data.write(to: URL(fileURLWithPath: path), options: .atomic)
                return true
            } catch {
                return false
            }
        }.value
    }

    private func cacheImage(_ image: UIImage, forKey key: String) {
        if memoryImages[key] == nil, memoryImages.count >= Self.maxMemoryImages,
           let oldest = memoryImages.keys.first {
            memoryImages.removeValue(forKey: oldest)
        }
        memoryImages[key] = image
    }

    private func clearImageBinding(for charId: String) {
        imageURLByChar.removeValue(forKey: charId)
    }

    private func removeRecord(urlKey: String) {
        if let record = index.files[urlKey], let url = fileURL(for: record) {
            try? FileManager.default.removeItem(at: url)
        }
        index.files.removeValue(forKey: urlKey)
        memoryImages.removeValue(forKey: urlKey)
        validatedURLsThisSession.remove(urlKey)
        persistIndex()
    }

    private func fileExists(record: FileRecord) -> Bool {
        guard let url = fileURL(for: record) else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    private func fileURL(for record: FileRecord) -> URL? {
        guard let directory = cacheDirectory else { return nil }
        let name = record.fileName
        guard !name.isEmpty, name == (name as NSString).lastPathComponent, !name.contains("..") else {
            return nil
        }
        return directory.appendingPathComponent(name)
    }

    private static func resolveCacheDirectory() -> URL? {
        let fileManager = FileManager.default
        let base: URL?
        if let group = fileManager.containerURL(forSecurityApplicationGroupIdentifier: AppBranding.appGroupID) {
            base = group.appendingPathComponent("Library/Application Support/ChatBackgrounds", isDirectory: true)
        } else if let support = try? fileManager.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                     appropriateFor: nil, create: true) {
            base = support.appendingPathComponent("DreamLanding/ChatBackgrounds", isDirectory: true)
        } else {
            base = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first?
                .appendingPathComponent("DreamLandingChatBackgrounds", isDirectory: true)
        }
        guard let base else { return nil }
        do {
            try fileManager.createDirectory(at: base, withIntermediateDirectories: true)
            return base
        } catch {
            return nil
        }
    }

    private func loadIndex() {
        guard let directory = cacheDirectory else {
            index = DiskIndex()
            return
        }
        let file = directory.appendingPathComponent("index.json")
        guard let data = try? Data(contentsOf: file),
              let decoded = try? JSONDecoder().decode(DiskIndex.self, from: data) else {
            index = DiskIndex()
            return
        }
        var safeSettings: [String: ChatBgSetting] = [:]
        for (char, setting) in decoded.settings where !char.isEmpty {
            safeSettings[char] = ChatBgSetting(mode: setting.mode, value: setting.value)
        }
        var safeFiles: [String: FileRecord] = [:]
        for (key, record) in decoded.files where !key.isEmpty && key == record.urlKey {
            let name = record.fileName
            if !name.isEmpty, name == (name as NSString).lastPathComponent, !name.contains("..") {
                safeFiles[key] = record
            }
        }
        index = DiskIndex(settings: safeSettings, files: safeFiles)
    }

    private func persistIndex() {
        guard let directory = cacheDirectory else { return }
        guard let data = try? JSONEncoder().encode(index) else { return }
        let file = directory.appendingPathComponent("index.json")
        try? data.write(to: file, options: .atomic)
    }

    // MARK: 网络(只读 GET/HEAD)

    private static func probeHeaders(url: URL) async -> ProbeOutcome {
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 12
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .unavailable }
            if http.statusCode == 405 || http.statusCode == 501 { return .unsupported }
            guard (200...299).contains(http.statusCode) else { return .unavailable }
            return .reachable(HeaderProbe(
                etag: normalizedHeader(http.value(forHTTPHeaderField: "ETag")),
                lastModified: normalizedHeader(http.value(forHTTPHeaderField: "Last-Modified"))
            ))
        } catch {
            return .unavailable
        }
    }

    private static func fetchImage(url: URL, etag: String?, lastModified: String?) async throws -> FetchOutcome {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        if let etag, !etag.isEmpty { request.setValue(etag, forHTTPHeaderField: "If-None-Match") }
        if let lastModified, !lastModified.isEmpty { request.setValue(lastModified, forHTTPHeaderField: "If-Modified-Since") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw StoreError.httpStatus }
        if http.statusCode == 304 { return .notModified(http) }
        guard (200...299).contains(http.statusCode) else { throw StoreError.httpStatus }
        if http.expectedContentLength > Int64(maxImageBytes) || data.count > maxImageBytes {
            throw StoreError.tooLarge
        }
        return .data(data, http)
    }

    private static func validatorsMatch(probe: HeaderProbe, record: FileRecord) -> Bool {
        if let stored = record.etag, let current = probe.etag { return stored == current }
        if let stored = record.lastModified, let current = probe.lastModified { return stored == current }
        return false
    }

    private static func normalizedHeader(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private static func sha256Hex(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static func fileName(for urlKey: String) -> String {
        "bg_" + String(sha256Hex(Data(urlKey.utf8)).prefix(32)) + ".img"
    }
}
