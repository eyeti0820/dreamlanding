import SwiftUI
import PhotosUI
import ImageIO
import AVFoundation
import UIKit

// MARK: - 群聊纯逻辑(无 SwiftUI 依赖，单文件自测可直接抽段编译)

struct GroupChatMentionResult: Equatable {
    let text: String
    let cursorUTF16: Int
}

enum GroupChatDisplayLogic {
    /// 后端 typing id 数组 → 去重后的显示名数组(保持后端返回顺序)。
    static func typingDisplayNames(from ids: [String]) -> [String] {
        var names: [String] = []
        var seen = Set<String>()
        for id in ids {
            guard let raw = GroupChatService.speakerName(for: id)?
                .trimmingCharacters(in: .whitespacesAndNewlines),
                  !raw.isEmpty else { continue }
            if seen.insert(raw).inserted {
                names.append(raw)
            }
        }
        return names
    }

    /// 「A、B 正在输入…」；3 人及以上按 web 群口径显示「A、B 等正在输入…」。
    static func typingText(from names: [String]) -> String? {
        let cleaned = names
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !cleaned.isEmpty else { return nil }
        if cleaned.count > 2 {
            return "\(cleaned[0])、\(cleaned[1]) 等正在输入…"
        }
        return "\(cleaned.joined(separator: "、")) 正在输入…"
    }

    /// 时间胶囊：首条有 ts 显示；相邻消息间隔 > 300s 才插(对齐 web groupRender/groupAppend)。
    static func shouldShowTimePill(index: Int, currentTs: Double, previousTs: Double?) -> Bool {
        guard currentTs > 0 else { return false }
        if index == 0 { return true }
        guard let previousTs, previousTs > 0 else { return true }
        return currentTs - previousTs > 300
    }

    /// 增量 poll 回包出现比本地 maxSeq 更小的 seq → 视为服务端水位回退(重置/清库)，触发全量重拉。
    static func shouldReloadInitial(incomingSeqs: [Int], localMaxSeq: Int) -> Bool {
        guard localMaxSeq > 0 else { return false }
        return incomingSeqs.contains { $0 > 0 && $0 < localMaxSeq }
    }

    /// 在指定光标/选区处插入「@名字 」(UTF-16 区间，兼容中文与 emoji)。
    static func insertMention(_ name: String, into text: String, replacing range: NSRange) -> GroupChatMentionResult {
        let token = "@\(name) "
        let ns = text as NSString
        let length = ns.length
        let location = min(max(0, range.location), length)
        let replaceLength = min(max(0, range.length), length - location)
        let updated = ns.replacingCharacters(
            in: NSRange(location: location, length: replaceLength),
            with: token
        )
        return GroupChatMentionResult(
            text: updated,
            cursorUTF16: location + (token as NSString).length
        )
    }
}

/// 群聊文本气泡拆句(纯逻辑，无 SwiftUI 依赖，可抽段编译)。
/// 规则：遇 `。！？`(含半角 `!?`) 断句；连续句末标点归前句；句末引号/括号跟随本句；
/// 换行符天然分段；空段丢弃；无句末标点时保留整段。
enum GroupSentenceSplit {
    private static let sentenceTerminators: Set<Character> = ["。", "！", "？", "!", "?"]
    private static let trailingClosers: Set<Character> = ["」", "』", "\"", "”", "’", "）", ")"]
    private static let trimCharacters: CharacterSet = {
        var set = CharacterSet.whitespacesAndNewlines
        set.insert(charactersIn: "　")
        return set
    }()

    static func split(_ raw: String) -> [String] {
        let characters = Array(raw)
        var segments: [String] = []
        var current = ""
        var index = 0

        func flush() {
            let trimmed = current.trimmingCharacters(in: trimCharacters)
            if !trimmed.isEmpty {
                segments.append(trimmed)
            }
            current = ""
        }

        while index < characters.count {
            let character = characters[index]
            if character.isNewline {
                flush()
                index += 1
                continue
            }
            current.append(character)
            index += 1
            guard sentenceTerminators.contains(character) else { continue }

            // 连续句末标点(!!! / ？！)与紧随其后的句末引号均归属本句。
            while index < characters.count {
                let next = characters[index]
                if sentenceTerminators.contains(next) || trailingClosers.contains(next) {
                    current.append(next)
                    index += 1
                } else {
                    break
                }
            }
            flush()
        }
        flush()
        return segments
    }
}

// MARK: - 群聊配色与卡片玻璃语言(浅奶油 + 薄荷绿；深浅色动态)

private func groupDynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
    Color(UIColor { traits in
        let value = traits.userInterfaceStyle == .dark ? dark : light
        let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
        return UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    })
}

private func groupDynamic(light: UIColor, dark: UIColor) -> Color {
    Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? dark : light
    })
}

enum GroupPalette {
    static let canvas = groupDynamic(light: 0xF7F2E7, dark: 0x121714)
    static let mintWash = groupDynamic(light: 0xC7E6D3, dark: 0x2D5442)
    static let creamWash = groupDynamic(light: 0xF4DDC1, dark: 0x4D3E2D)
    static let sageWash = groupDynamic(light: 0xDCEBDD, dark: 0x233C31)

    static let inkPrimary = groupDynamic(light: 0x242720, dark: 0xF1F0E7)
    static let inkSecondary = groupDynamic(light: 0x5F6A61, dark: 0xB3BEB5)
    // light 比原 0x6A746B 略深一档：玻璃底栏/输入框降不透明度后，占位文案仍保证 ≥4.5:1
    static let placeholderText = groupDynamic(light: 0x5E685F, dark: 0x9AA89E)

    static let accentText = groupDynamic(light: 0x2E6B52, dark: 0x9BD4B6)
    static let accentFill = groupDynamic(light: 0x2E6B52, dark: 0x7CC4A1)
    static let accentInk = groupDynamic(light: 0xFFFFFF, dark: 0x0E1C15)
    static let disabledFill = groupDynamic(light: 0xC9D4CC, dark: 0x2A3831)
    static let disabledInk = groupDynamic(light: 0x7B867E, dark: 0x6C7B72)

    static let glassFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.72),
        dark: UIColor(red: 0x1B / 255, green: 0x24 / 255, blue: 0x1F / 255, alpha: 0.78)
    )
    static let glassChromeFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.80),
        dark: UIColor(red: 0x1B / 255, green: 0x24 / 255, blue: 0x1F / 255, alpha: 0.86)
    )
    static let glassHighlight = groupDynamic(
        light: UIColor(white: 1, alpha: 0.40),
        dark: UIColor(white: 1, alpha: 0.08)
    )
    static let bottomBarFill = groupDynamic(
        light: UIColor(red: 0xFB / 255, green: 0xF8 / 255, blue: 0xF0 / 255, alpha: 0.30),
        dark: UIColor(red: 0x18 / 255, green: 0x20 / 255, blue: 0x1C / 255, alpha: 0.50)
    )
    static let inputFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.66),
        dark: UIColor(red: 0x1E / 255, green: 0x28 / 255, blue: 0x22 / 255, alpha: 0.70)
    )
    static let chipFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.74),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let chipStroke = groupDynamic(
        light: UIColor(red: 94 / 255, green: 124 / 255, blue: 106 / 255, alpha: 0.24),
        dark: UIColor(red: 124 / 255, green: 164 / 255, blue: 140 / 255, alpha: 0.32)
    )
    static let nameTagFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.56),
        dark: UIColor(white: 1, alpha: 0.12)
    )
    static let nameTagBorder = groupDynamic(
        light: UIColor(white: 1, alpha: 0.68),
        dark: UIColor(white: 1, alpha: 0.18)
    )
    static let nameTagInk = groupDynamic(light: 0x4A4239, dark: 0xE3DDD2)
    static let hairline = groupDynamic(
        light: UIColor(white: 0.20, alpha: 0.10),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let timePillFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.58),
        dark: UIColor(white: 1, alpha: 0.08)
    )
    static let systemFill = groupDynamic(
        light: UIColor(white: 1, alpha: 0.66),
        dark: UIColor(white: 1, alpha: 0.09)
    )

    static let userBubble = groupDynamic(light: 0xFFFDF6, dark: 0xF2EBDD)
    static let userInk = Color(red: 0x2B / 255, green: 0x25 / 255, blue: 0x1C / 255)
    static let userStroke = groupDynamic(
        light: UIColor(white: 0.12, alpha: 0.08),
        dark: UIColor(white: 0, alpha: 0.10)
    )
    static let narrationInk = groupDynamic(light: 0x35312D, dark: 0xE4DED5)
    static let narrationFill = groupDynamic(
        light: UIColor(red: 0xFB / 255, green: 0xF8 / 255, blue: 0xF1 / 255, alpha: 0.84),
        dark: UIColor(red: 0x22 / 255, green: 0x2C / 255, blue: 0x26 / 255, alpha: 0.82)
    )
    static let crayonSheen = groupDynamic(
        light: UIColor(white: 1, alpha: 0.22),
        dark: UIColor(white: 1, alpha: 0.07)
    )
    static let shadowAmbient = groupDynamic(
        light: UIColor(red: 0.29, green: 0.22, blue: 0.16, alpha: 0.13),
        dark: UIColor(white: 0, alpha: 0.36)
    )
    static let shadowContact = groupDynamic(
        light: UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 0.08),
        dark: UIColor(white: 0, alpha: 0.24)
    )
    static let cardTop = groupDynamic(light: 0xFFFDF8, dark: 0x1D2722)
    static let cardBottom = groupDynamic(light: 0xEAF4EC, dark: 0x22332B)
    static let cardBorder = groupDynamic(
        light: UIColor(white: 1, alpha: 0.78),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let collageBackdrop = groupDynamic(
        light: UIColor(white: 1, alpha: 0.62),
        dark: UIColor(white: 1, alpha: 0.08)
    )
    static let collageBorder = groupDynamic(
        light: UIColor(white: 1, alpha: 0.80),
        dark: UIColor(white: 1, alpha: 0.14)
    )
    static let avatarHairline = groupDynamic(
        light: UIColor(white: 0, alpha: 0.06),
        dark: UIColor(white: 1, alpha: 0.12)
    )
    static let timeText = groupDynamic(light: 0x5F6A61, dark: 0x9AA89E)
    static let typingInk = groupDynamic(light: 0x6A6156, dark: 0xB8B0A4)
    static let badgeRed = Color(red: 0.980, green: 0.318, blue: 0.318) // #FA5151 对齐私聊行未读红点
    static let toastFill = Color.black.opacity(0.78)

    static let neutralSurface = groupDynamic(light: 0xE9E4D8, dark: 0x3A403B)
    static let neutralHighlight = groupDynamic(light: 0xF6F1E7, dark: 0x4B544D)
    static let neutralDeep = groupDynamic(light: 0xD0C7B5, dark: 0x2A302C)
    static let neutralInk = groupDynamic(light: 0x35322D, dark: 0xEDE8DD)
    static let neutralAccent = groupDynamic(light: 0x6B6152, dark: 0xC7BBA6)
    static let neutralAccentSoft = groupDynamic(light: 0xDED5C4, dark: 0x2F342F)
    static let neutralActionInk = groupDynamic(light: 0xFFFFFF, dark: 0x1E1A16)
}

private struct GroupGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 18
    var fill: Color = GroupPalette.glassFill
    var ambientRadius: CGFloat = 10
    var ambientY: CGFloat = 5
    var contactRadius: CGFloat = 1.8
    var contactY: CGFloat = 1

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(fill)
                    shape.fill(
                        LinearGradient(
                            colors: [GroupPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: GroupPalette.shadowAmbient, radius: ambientRadius, x: 0, y: ambientY)
            .shadow(color: GroupPalette.shadowContact, radius: contactRadius, x: 0, y: contactY)
    }
}

private struct GroupGlassChromeModifier<S: Shape>: ViewModifier {
    let shape: S
    var fill: Color = GroupPalette.glassChromeFill

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(fill)
                    shape.fill(
                        LinearGradient(
                            colors: [GroupPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: GroupPalette.shadowAmbient, radius: 7, x: 0, y: 3)
            .shadow(color: GroupPalette.shadowContact, radius: 1.4, x: 0, y: 0.8)
    }
}

private extension View {
    func groupGlass(
        cornerRadius: CGFloat = 18,
        fill: Color = GroupPalette.glassFill,
        ambientRadius: CGFloat = 10,
        ambientY: CGFloat = 5,
        contactRadius: CGFloat = 1.8,
        contactY: CGFloat = 1
    ) -> some View {
        modifier(
            GroupGlassCardModifier(
                cornerRadius: cornerRadius,
                fill: fill,
                ambientRadius: ambientRadius,
                ambientY: ambientY,
                contactRadius: contactRadius,
                contactY: contactY
            )
        )
    }

    func groupGlassChrome<S: Shape>(_ shape: S, fill: Color = GroupPalette.glassChromeFill) -> some View {
        modifier(GroupGlassChromeModifier(shape: shape, fill: fill))
    }
}

// MARK: - 群成员模型(头像/显示名/马卡龙色单一来源)

struct GroupChatMember: Identifiable {
    let id: String
    let name: String
    let avatarPath: String?
    let tone: MeetCharacterTone

    static let all: [GroupChatMember] = [
        GroupChatMember(
            id: "xiazhou",
            name: GroupChatService.speakerNames["xiazhou"] ?? "夏以昼",
            avatarPath: "/media/avatars/xiazhou.jpg",
            tone: MeetCast.tone(for: "xiazhou")
        ),
        GroupChatMember(
            id: "shenxinghui",
            name: GroupChatService.speakerNames["shenxinghui"] ?? "沈星回",
            avatarPath: "/media/avatars/shenxinghui.jpg",
            tone: MeetCast.tone(for: "shenxinghui")
        ),
        GroupChatMember(
            id: "lishen",
            name: GroupChatService.speakerNames["lishen"] ?? "黎深",
            avatarPath: "/media/avatars/lishen.jpg",
            tone: MeetCast.tone(for: "lishen")
        ),
        GroupChatMember(
            id: "qiyu",
            name: GroupChatService.speakerNames["qiyu"] ?? "祁煜",
            avatarPath: "/media/avatars/qiyu.jpg",
            tone: MeetCast.tone(for: "qiyu")
        ),
        GroupChatMember(
            id: "qinche",
            name: GroupChatService.speakerNames["qinche"] ?? "秦彻",
            avatarPath: "/media/avatars/qinche.jpg",
            tone: MeetCast.tone(for: "qinche")
        ),
    ]

    static let user = GroupChatMember(
        id: "user",
        name: AppBranding.userName,
        avatarPath: ChatService.userAvatarPath,
        tone: MeetCast.userTone
    )

    static let collage: [GroupChatMember] = all + [user]

    static let fallbackTone = MeetCharacterTone(
        surface: GroupPalette.neutralSurface,
        surfaceHighlight: GroupPalette.neutralHighlight,
        deep: GroupPalette.neutralDeep,
        ink: GroupPalette.neutralInk,
        accent: GroupPalette.neutralAccent,
        accentSoft: GroupPalette.neutralAccentSoft,
        actionFill: GroupPalette.neutralAccent,
        actionInk: GroupPalette.neutralActionInk
    )

    static func member(for id: String?) -> GroupChatMember {
        if let id, let match = all.first(where: { $0.id == id }) {
            return match
        }
        let trimmed = id?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = GroupChatService.speakerName(for: trimmed.isEmpty ? nil : trimmed) ?? "群成员"
        return GroupChatMember(
            id: trimmed.isEmpty ? "unknown" : trimmed,
            name: name,
            avatarPath: nil,
            tone: fallbackTone
        )
    }
}

// MARK: - 背景(浅奶油 + 薄荷绿柔光)

struct GroupCanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            GroupPalette.canvas
            GeometryReader { proxy in
                ZStack {
                    Circle()
                        .fill(GroupPalette.mintWash)
                        .frame(width: proxy.size.width * 1.02, height: proxy.size.width * 1.02)
                        .blur(radius: 92)
                        .offset(x: proxy.size.width * 0.40, y: -proxy.size.height * 0.18)
                    Circle()
                        .fill(GroupPalette.creamWash)
                        .frame(width: proxy.size.width * 0.90, height: proxy.size.width * 0.90)
                        .blur(radius: 96)
                        .offset(x: -proxy.size.width * 0.42, y: proxy.size.height * 0.14)
                    Circle()
                        .fill(GroupPalette.sageWash)
                        .frame(width: proxy.size.width * 1.06, height: proxy.size.width * 1.06)
                        .blur(radius: 102)
                        .offset(x: -proxy.size.width * 0.04, y: proxy.size.height * 0.62)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .opacity(colorScheme == .dark ? 0.64 : 0.82)
            }
            LinearGradient(
                colors: [Color.white.opacity(colorScheme == .dark ? 0.02 : 0.10), Color.clear],
                startPoint: .top,
                endPoint: .center
            )
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 群聊房间 ViewModel

@MainActor
final class GroupChatRoomViewModel: ObservableObject {
    struct PrependAnchor: Equatable {
        let id: UUID
        let seq: Int
    }

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var typingNames: [String] = []
    @Published private(set) var isInitialLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var isSyncing = false
    @Published private(set) var sendPending = false
    @Published private(set) var isUploading = false
    @Published private(set) var isResetting = false
    @Published private(set) var pendingImages: [PendingImage] = []
    @Published private(set) var toast: String?
    @Published private(set) var restoreDraft: String?
    @Published private(set) var freshSeqs: Set<Int> = []
    @Published private(set) var prependAnchor: PrependAnchor?

    private var renderedSeqs = Set<Int>()
    private var sinceSeq = 0
    private var hasLoadedOnce = false
    private var optimisticCounter = -1
    private var toastToken = 0
    private var hadCacheOnEntry = false

    private static let groupId = GroupChatService.groupId

    init() {
        // 进房先秒显本地缓存(最多 30 条)，随后 pollInitial 拉最近 200 条
        let cached = CacheStore.loadChatMessages(charId: Self.groupId)
        if !cached.isEmpty {
            let visible = ChatDeleteStore.filtering(
                cached,
                deletedSeqs: ChatDeleteStore.deletedSeqs(for: Self.groupId)
            )
            messages = visible
            renderedSeqs = Set(visible.map(\.seq))
            // 水位保留原始缓存最大 seq：被隐藏的最新行不重复拉取，只在展示层剔除
            sinceSeq = cached.map(\.seq).max() ?? 0
            isSyncing = true
            hadCacheOnEntry = true
        }
    }

    func runLoop() async {
        if !hasLoadedOnce {
            hasLoadedOnce = true
            // S17 W1:进群即清红角标 + 撤销群未读通知(对齐 ChatRoomView 620/621)
            let knownMax = max(sinceSeq, messages.filter { $0.seq > 0 }.map(\.seq).max() ?? 0)
            if knownMax > 0 {
                ChatReadStore.seedIfNeeded(charId: Self.groupId, lastSeq: knownMax)
                ChatReadStore.markRead(charId: Self.groupId, seq: knownMax)
            }
            ChatUnreadNotifier.clear(charId: Self.groupId)
        }
        loadFailed = false
        await loadInitial()
        guard !Task.isCancelled, !loadFailed else { return }

        // 开房期间快档 2.5s 驱动增量 poll；页面消失由 SwiftUI 取消 .task 自动注销
        await SyncScheduler.shared.runPeriodicJob(tier: .fast, module: .chatRoom(Self.groupId)) { [weak self] in
            await self?.pollOnce()
        }
    }

    func resetForRetry() {
        loadFailed = false
    }

    // MARK: 初始全量 / 重置重拉

    private func loadInitial() async {
        isInitialLoading = true
        if !messages.isEmpty {
            isSyncing = true
        }

        do {
            let response = try await GroupChatService.pollInitial()
            guard !Task.isCancelled else {
                isInitialLoading = false
                isSyncing = false
                return
            }
            applyInitial(response.msgs)
            loadFailed = false
        } catch {
            if Task.isCancelled {
                isInitialLoading = false
                isSyncing = false
                return
            }
            if messages.filter({ $0.seq > 0 }).isEmpty {
                loadFailed = true
            } else if !hadCacheOnEntry {
                showToast("加载群聊失败")
            }
        }
        isInitialLoading = false
        isSyncing = false
        await refreshTyping()
    }

    private func applyInitial(_ rawMessages: [ChatMessage]) {
        let deleted = ChatDeleteStore.deletedSeqs(for: Self.groupId)
        var bySeq: [Int: ChatMessage] = [:]
        for message in rawMessages
        where message.seq > 0 && message.isVisibleInChat && !deleted.contains(message.seq) {
            bySeq[message.seq] = message
        }
        let fetched = bySeq.values.sorted { $0.seq < $1.seq }
        let fetchedSeqs = Set(fetched.map(\.seq))

        let oldServer = messages.filter { $0.seq > 0 }.sorted { $0.seq < $1.seq }
        let oldFirst = oldServer.first?.seq
        if let oldFirst, fetchedSeqs.contains(oldFirst), let newFirst = fetched.first?.seq, newFirst < oldFirst {
            prependAnchor = PrependAnchor(id: UUID(), seq: oldFirst)
        }

        // 云端快照为主；保留本地乐观行与拉取期间本次会话新到的行，避免覆盖竞态
        let pendingLocal = messages.filter { $0.seq <= 0 }
        let fetchedMax = fetched.last?.seq ?? 0
        let freshLocal = oldServer.filter {
            freshSeqs.contains($0.seq)
                && !fetchedSeqs.contains($0.seq)
                && $0.seq > fetchedMax
                && !deleted.contains($0.seq)
        }
        let mergedServer = (fetched + freshLocal).sorted { $0.seq < $1.seq }
        let merged = mergedServer + pendingLocal

        messages = merged
        renderedSeqs = Set(mergedServer.map(\.seq))
        freshSeqs = Set(freshLocal.map(\.seq))
        // 水位按服务端原始最大 seq 推进(含被本地隐藏的行)，避免轮询反复重拉已隐藏消息
        let rawMax = max(rawMessages.map(\.seq).max() ?? 0, mergedServer.last?.seq ?? 0)
        sinceSeq = rawMax
        CacheStore.saveChatMessages(merged, charId: Self.groupId)
        if let lastVisible = mergedServer.last?.seq {
            ChatReadStore.markRead(charId: Self.groupId, seq: lastVisible)
        }
    }

    private func reloadAfterReset() async {
        // 群重置成功：清空本地隐藏表，历史从新开始(旧消息允许重新显示)
        ChatDeleteStore.removeAll(charId: Self.groupId)
        pendingImages.removeAll()
        CacheStore.saveChatMessages([], charId: Self.groupId)
        prependAnchor = nil
        await loadInitial()
    }

    // MARK: 增量轮询 + typing

    private func pollOnce() async {
        guard !Task.isCancelled, !isResetting else { return }
        let since = sinceSeq
        do {
            let response = try await GroupChatService.pollIncremental(since: since)
            guard !Task.isCancelled else { return }

            if GroupChatDisplayLogic.shouldReloadInitial(
                incomingSeqs: response.msgs.map(\.seq),
                localMaxSeq: since
            ) {
                // 重置后水位回退：清本地缓存 + pollInitial 全量重拉
                CacheStore.saveChatMessages([], charId: Self.groupId)
                messages = []
                renderedSeqs = []
                freshSeqs = []
                sinceSeq = 0
                hadCacheOnEntry = false
                prependAnchor = nil
                await loadInitial()
                return
            }

            applyPoll(response)
            await refreshTyping()
        } catch {
            await refreshTyping()
        }
    }

    private func applyPoll(_ response: ChatPollResponse) {
        let deleted = ChatDeleteStore.deletedSeqs(for: Self.groupId)
        let visible = response.msgs
            .filter { $0.seq > 0 && $0.isVisibleInChat && !deleted.contains($0.seq) }
            .sorted { $0.seq < $1.seq }

        var fresh: [ChatMessage] = []
        for message in visible where !renderedSeqs.contains(message.seq) {
            renderedSeqs.insert(message.seq)
            fresh.append(message)
        }

        if !fresh.isEmpty {
            for message in fresh {
                if let index = messages.firstIndex(where: { $0.seq == message.seq }) {
                    messages[index] = message
                } else {
                    messages.append(message)
                }
            }
            sortMessages()
            freshSeqs.formUnion(fresh.map(\.seq))
            CacheStore.saveChatMessages(messages, charId: Self.groupId)
            if let maxFresh = fresh.map(\.seq).max() {
                ChatReadStore.markRead(charId: Self.groupId, seq: maxFresh)
            }
        }

        if let maxSeq = response.msgs.map(\.seq).max(), maxSeq > sinceSeq {
            sinceSeq = maxSeq
        }
    }

    private func refreshTyping() async {
        guard !Task.isCancelled else { return }
        do {
            let ids = try await GroupChatService.fetchTyping()
            guard !Task.isCancelled else { return }
            let names = GroupChatDisplayLogic.typingDisplayNames(from: ids)
            if names != typingNames {
                typingNames = names
            }
        } catch {
            // typing 是增强信息：网络抖动保留上一次显示，下一轮成功再纠正
        }
    }

    // MARK: 发送(乐观 UI)

    func send(text raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageSeqs = pendingImages.map(\.seq)
        guard !text.isEmpty || !imageSeqs.isEmpty, !sendPending, !isResetting else { return }
        sendPending = true

        var optimisticSeq: Int?
        if !text.isEmpty {
            let seq = optimisticCounter
            optimisticCounter -= 1
            optimisticSeq = seq
            let optimistic = ChatMessage(
                seq: seq,
                charId: Self.groupId,
                role: "user",
                kind: "text",
                content: text,
                ts: Date().timeIntervalSince1970
            )
            messages.append(optimistic)
        }

        Task { [weak self] in
            await self?.performSend(text: text, imageSeqs: imageSeqs, optimisticSeq: optimisticSeq)
        }
    }

    private func performSend(text: String, imageSeqs: [Int], optimisticSeq: Int?) async {
        defer { sendPending = false }
        guard !text.isEmpty || !imageSeqs.isEmpty else { return }
        do {
            let response = try await GroupChatService.sendMessage(text: text, imageSeqs: imageSeqs)
            if response.isNew == true {
                // 发送 /new：撤掉乐观气泡，清缓存后重拉权威行(系统灰行由 W1 meta.system 识别)
                if let optimisticSeq {
                    messages.removeAll { $0.seq == optimisticSeq }
                }
                pendingImages.removeAll()
                await reloadAfterReset()
                showToast("群聊已重置")
                return
            }

            let realSeq = response.seq
            guard realSeq > 0 else {
                if let optimisticSeq {
                    messages.removeAll { $0.seq == optimisticSeq }
                }
                restoreDraft = text
                showToast("发送失败：服务端未返回消息编号")
                return
            }

            pendingImages.removeAll()
            for seq in imageSeqs {
                renderedSeqs.insert(seq)
                sinceSeq = max(sinceSeq, seq)
            }
            freshSeqs.insert(realSeq)

            if let optimisticSeq {
                if renderedSeqs.contains(realSeq) {
                    messages.removeAll { $0.seq == optimisticSeq }
                } else if let index = messages.firstIndex(where: { $0.seq == optimisticSeq }) {
                    let serverTs = response.ts ?? Date().timeIntervalSince1970
                    messages[index] = messages[index].rebinding(seq: realSeq, ts: serverTs)
                    renderedSeqs.insert(realSeq)
                    sortMessages()
                }
            }

            sinceSeq = max(sinceSeq, realSeq)
            ChatReadStore.markRead(charId: Self.groupId, seq: realSeq)
            CacheStore.saveChatMessages(messages, charId: Self.groupId)
            await pollOnce()
        } catch {
            if let optimisticSeq {
                messages.removeAll { $0.seq == optimisticSeq }
            }
            restoreDraft = text
            showToast("发送失败：\(error.localizedDescription)")
        }
    }

    // MARK: 本地删除(长按气泡，仅从本地隐藏，不触碰服务器)

    func deleteMessage(seq: Int) {
        guard seq > 0 else {
            // 乐观 pending 行(seq<=0)：仅内存移除，不入隐藏表
            messages.removeAll { $0.seq == seq }
            return
        }
        ChatDeleteStore.add(charId: Self.groupId, seq: seq)
        messages.removeAll { $0.seq == seq }
        renderedSeqs.remove(seq)
        freshSeqs.remove(seq)
        CacheStore.saveChatMessages(messages, charId: Self.groupId)
    }

    // MARK: 重置(/new，二次确认由 View 触发)

    func resetChat() async {
        guard !isResetting else { return }
        isResetting = true
        defer { isResetting = false }
        do {
            _ = try await GroupChatService.reset()
            await reloadAfterReset()
            showToast("群聊已重置")
        } catch {
            showToast("重置失败：\(error.localizedDescription)")
        }
    }

    // MARK: 发图(PhotosPicker / 上传 / 托盘)

    func handlePicked(item: PhotosPickerItem) async {
        guard pendingImages.count < 3 else {
            showToast("一次最多带3张图")
            return
        }
        guard !isUploading else { return }
        isUploading = true
        defer { isUploading = false }

        let original: Data?
        do {
            original = try await item.loadTransferable(type: Data.self)
        } catch {
            showToast("读取图片失败")
            return
        }
        guard let original, !original.isEmpty else {
            showToast("读取图片失败")
            return
        }

        let isGIF = original.prefix(4) == Data("GIF8".utf8)
        let uploadData: Data
        let fileExtension: String
        if isGIF {
            uploadData = original
            fileExtension = "gif"
        } else {
            guard let jpeg = Self.downscaledJPEG(original) else {
                showToast("图片处理失败")
                return
            }
            uploadData = jpeg
            fileExtension = "jpg"
        }

        do {
            let uploaded = try await GroupChatService.uploadImage(data: uploadData, fileExtension: fileExtension)
            guard pendingImages.count < 3 else {
                _ = try? await ChatService.deleteAttachment(charId: Self.groupId, seq: uploaded.seq)
                showToast("一次最多带3张图")
                return
            }
            let fullImage = UIImage(data: uploadData)
            let thumbnail = fullImage?.preparingThumbnail(of: CGSize(width: 112, height: 112)) ?? fullImage
            pendingImages.append(
                PendingImage(
                    id: UUID(),
                    seq: uploaded.seq,
                    mediaPath: uploaded.mediaPath,
                    thumbnail: thumbnail
                )
            )
            await pollOnce()
        } catch {
            showToast("上传失败：\(error.localizedDescription)")
        }
    }

    func removePending(_ id: UUID) {
        guard let index = pendingImages.firstIndex(where: { $0.id == id }) else { return }
        let removed = pendingImages.remove(at: index)
        Task { [weak self] in
            do {
                _ = try await ChatService.deleteAttachment(charId: Self.groupId, seq: removed.seq)
                guard let self else { return }
                if self.messages.contains(where: { $0.seq == removed.seq }) {
                    self.messages.removeAll { $0.seq == removed.seq }
                    self.renderedSeqs.remove(removed.seq)
                    self.freshSeqs.remove(removed.seq)
                    CacheStore.saveChatMessages(self.messages, charId: Self.groupId)
                }
            } catch {
                self?.showToast("撤回图片失败：\(error.localizedDescription)")
            }
        }
    }

    private nonisolated static func deleteOrphanImages(seqs: [Int]) {
        guard !seqs.isEmpty else { return }
        Task {
            for seq in seqs {
                _ = try? await ChatService.deleteAttachment(charId: GroupChatService.groupId, seq: seq)
            }
        }
    }

    isolated deinit {
        let seqs = pendingImages.map(\.seq)
        Self.deleteOrphanImages(seqs: seqs)
    }

    private static func downscaledJPEG(_ data: Data, maxPixel: CGFloat = 1920, quality: CGFloat = 0.85) -> Data? {
        let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        guard let src, let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ] as CFDictionary) else { return nil }
        let out = UIImage(cgImage: cg).jpegData(compressionQuality: quality)
        if let out, out.count > 8 * 1024 * 1024 { return UIImage(cgImage: cg).jpegData(compressionQuality: 0.6) }
        return out
    }

    // MARK: 辅助

    private func sortMessages() {
        let pending = messages.filter { $0.seq <= 0 }
        var seen = Set<Int>()
        let server = messages
            .filter { $0.seq > 0 }
            .sorted { $0.seq < $1.seq }
            .filter { seen.insert($0.seq).inserted }
        messages = server + pending
    }

    func showToast(_ text: String) {
        toast = text
        toastToken += 1
        let token = toastToken
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self, self.toastToken == token else { return }
            self.toast = nil
        }
    }

    func consumeRestoreDraft() {
        restoreDraft = nil
    }
}

// MARK: - 聊天输入控制器(光标处插入 @ 芯片)

final class GroupChatComposer: ObservableObject {
    @Published var text: String = ""
    weak var textView: UITextView?

    func insertMention(_ name: String) {
        let current = textView?.text ?? text
        let range: NSRange
        if let textView, textView.isFirstResponder {
            range = textView.selectedRange
        } else {
            range = NSRange(location: (current as NSString).length, length: 0)
        }
        let result = GroupChatDisplayLogic.insertMention(name, into: current, replacing: range)
        text = result.text
        if let textView {
            textView.text = result.text
            let length = (result.text as NSString).length
            textView.selectedRange = NSRange(location: min(result.cursorUTF16, length), length: 0)
            textView.scrollRangeToVisible(textView.selectedRange)
            if !textView.isFirstResponder {
                _ = textView.becomeFirstResponder()
            }
        }
    }
}

// MARK: - 群聊房间页

private struct GroupScrollMetrics: Equatable {
    var offset: CGFloat = 0
    var contentHeight: CGFloat = 0
}

private struct GroupScrollMetricsKey: PreferenceKey {
    static var defaultValue = GroupScrollMetrics()
    static func reduce(value: inout GroupScrollMetrics, nextValue: () -> GroupScrollMetrics) {
        value = nextValue()
    }
}

private struct GroupChatLightboxItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct GroupChatView: View {
    @StateObject private var vm = GroupChatRoomViewModel()
    @StateObject private var audio = ChatAudioController()
    @StateObject private var composer = GroupChatComposer()
    @ObservedObject private var bgStore = ChatBackgroundStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pickedItem: PhotosPickerItem?
    @State private var lightbox: GroupChatLightboxItem?
    @State private var showResetConfirm = false
    @State private var deleteTarget: ChatMessage?
    @State private var deleteFeedback = 0
    @State private var runToken = 0
    @State private var isNearBottom = true
    @State private var didInitialScroll = false
    @State private var lastContentHeight: CGFloat = 0
    @State private var lastContentOffset: CGFloat = 0
    @State private var inputFocused = false

    private let bottomAnchorID = "group-chat-bottom-anchor"

    var body: some View {
        ZStack {
            ChatBackgroundBackdropView(charId: GroupChatService.groupId, store: bgStore, dimsImage: true) {
                GroupCanvasBackground()
            }
            VStack(spacing: 0) {
                header
                messageArea
                bottomChrome
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: GroupChatService.groupId) {
            await bgStore.prepare(charId: GroupChatService.groupId)
        }
        .task(id: runToken) { await vm.runLoop() }
        .onDisappear {
            audio.stop()
        }
        .onChange(of: vm.restoreDraft) { _, draft in
            guard let draft else { return }
            if composer.text.isEmpty {
                composer.text = draft
            } else if !composer.text.contains(draft) {
                composer.text = composer.text + "\n" + draft
            }
            DispatchQueue.main.async {
                vm.consumeRestoreDraft()
            }
        }
        .fullScreenCover(item: $lightbox) { item in
            GroupChatImageLightboxView(item: item)
        }
        .confirmationDialog("重置群聊？", isPresented: $showResetConfirm, titleVisibility: .visible) {
            Button("重置", role: .destructive) {
                Task { await vm.resetChat() }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("历史将从新开始")
        }
        .confirmationDialog(
            "删除这条消息？",
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { target in
            Button("删除", role: .destructive) {
                performDelete(target)
            }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text("仅从本地移除")
        }
        .sensoryFeedback(.success, trigger: deleteFeedback)
        .overlay(alignment: .top) {
            if let toast = vm.toast {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(GroupPalette.toastFill)
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 3)
                    .padding(.top, 10)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.toast)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { inputFocused = false }
                    .font(.subheadline.weight(.semibold))
                    .tint(GroupPalette.accentText)
            }
        }
    }

    // MARK: 顶栏

    private var header: some View {
        ZStack {
            HStack(spacing: 8) {
                GroupCollageAvatar(size: 34)
                VStack(alignment: .leading, spacing: 0) {
                    Text("相亲相爱一家人")
                        .font(.system(size: 15.5, weight: .semibold))
                        .tracking(0.3)
                        .foregroundStyle(GroupPalette.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.82)
                    if let typing = headerTypingText {
                        Text(typing)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(GroupPalette.accentText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }
            .padding(.horizontal, 60)

            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GroupPalette.inkPrimary)
                        .frame(width: 44, height: 44)
                        .groupGlassChrome(Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("group-back")
                .accessibilityLabel("返回聊天列表")

                Spacer()

                Button {
                    showResetConfirm = true
                } label: {
                    Group {
                        if vm.isResetting {
                            ProgressView()
                                .controlSize(.small)
                                .tint(GroupPalette.inkPrimary)
                        } else {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(GroupPalette.inkPrimary)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .groupGlassChrome(Circle())
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(vm.isResetting)
                .accessibilityIdentifier("group-reset")
                .accessibilityLabel("重置群聊")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(GroupPalette.glassChromeFill)
                LinearGradient(
                    colors: [GroupPalette.glassHighlight, Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .bottom) {
            GroupPalette.hairline.frame(height: 0.5)
        }
    }

    private var headerTypingText: String? {
        GroupChatDisplayLogic.typingText(from: vm.typingNames)
    }

    // MARK: 消息流

    private var messageArea: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ZStack(alignment: .bottom) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(vm.messages.enumerated()), id: \.element.id) { index, message in
                                let showsTimePill = GroupChatDisplayLogic.shouldShowTimePill(
                                    index: index,
                                    currentTs: message.ts,
                                    previousTs: index > 0 ? vm.messages[index - 1].ts : nil
                                )
                                VStack(spacing: 0) {
                                    if showsTimePill {
                                        GroupTimePill(text: ChatTime.messageTime(from: message.ts))
                                    }

                                    if message.isSystem {
                                        GroupSystemBand(text: message.content.isEmpty ? "群聊提示" : message.content)
                                    } else {
                                        GroupMessageRow(
                                            message: message,
                                            maxBubbleWidth: maxBubbleWidth(for: geometry.size.width),
                                            audio: audio,
                                            isFresh: vm.freshSeqs.contains(message.seq),
                                            onTapImage: { url in
                                                lightbox = GroupChatLightboxItem(url: url)
                                            },
                                            onPlayVoice: { target in
                                                toggleVoice(target)
                                            },
                                            onRequestDelete: { target in
                                                deleteTarget = target
                                            }
                                        )
                                        .padding(
                                            .top,
                                            messageTopPadding(
                                                index: index,
                                                message: message,
                                                showsTimePill: showsTimePill
                                            )
                                        )
                                    }
                                }
                                .id(message.id)
                            }

                            // 为底部 typing 胶囊预留空间(anchor 在其后，滚到底时最后一条气泡不被遮住)
                            Color.clear
                                .frame(height: 55)
                            Color.clear
                                .frame(height: 1)
                                .id(bottomAnchorID)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 8)
                        .background(
                            GeometryReader { contentGeometry in
                                Color.clear.preference(
                                    key: GroupScrollMetricsKey.self,
                                    value: GroupScrollMetrics(
                                        offset: contentGeometry.frame(in: .named("group-scroll")).minY,
                                        contentHeight: contentGeometry.size.height
                                    )
                                )
                            }
                        )
                    }
                    .coordinateSpace(name: "group-scroll")
                    .scrollDismissesKeyboard(.interactively)
                    .onPreferenceChange(GroupScrollMetricsKey.self) { metrics in
                        handleScrollMetrics(metrics, viewportHeight: geometry.size.height)
                    }
                    .onChange(of: vm.messages.last?.seq, initial: true) { _, _ in
                        guard let last = vm.messages.last else { return }
                        if !didInitialScroll {
                            didInitialScroll = true
                            scrollToBottom(proxy: proxy, animated: false)
                        } else if last.isUser || isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: vm.messages.count) { _, _ in
                        if isNearBottom {
                            scrollToBottom(proxy: proxy, animated: false)
                        }
                    }
                    .onChange(of: vm.prependAnchor) { _, anchor in
                        guard let anchor else { return }
                        DispatchQueue.main.async {
                            if isNearBottom {
                                scrollToBottom(proxy: proxy, animated: false)
                            } else {
                                proxy.scrollTo(anchor.seq, anchor: .top)
                            }
                        }
                    }
                    .onChange(of: vm.isSyncing) { _, syncing in
                        if !syncing && isNearBottom {
                            DispatchQueue.main.async {
                                scrollToBottom(proxy: proxy, animated: false)
                            }
                        }
                    }
                    .onChange(of: vm.typingNames.isEmpty) { _, isEmpty in
                        if !isEmpty && isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: inputFocused) { _, focused in
                        if focused { scrollToBottom(proxy: proxy, animated: true) }
                    }

                    stateOverlay

                    if vm.isSyncing {
                        HStack(spacing: 5) {
                            ProgressView()
                                .controlSize(.mini)
                            Text("同步中…")
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(GroupPalette.inkSecondary)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .groupGlassChrome(Capsule())
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("group-sync-indicator")
                        .accessibilityLabel("同步中")
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 8)
                    }

                    if let typing = GroupChatDisplayLogic.typingText(from: vm.typingNames) {
                        GroupTypingCapsule(text: typing)
                            .padding(.horizontal, 20)
                            .padding(.bottom, 10)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                            .allowsHitTesting(false)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded { inputFocused = false }
                )
                .animation(.spring(response: 0.32, dampingFraction: 0.84), value: vm.typingNames)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var stateOverlay: some View {
        if vm.isInitialLoading && vm.messages.isEmpty {
            stateCard {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("加载群聊记录…")
                        .font(.footnote)
                        .foregroundStyle(GroupPalette.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.loadFailed && vm.messages.isEmpty {
            stateCard {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(GroupPalette.inkSecondary)
                    Text("群聊记录加载失败")
                        .font(.subheadline)
                        .foregroundStyle(GroupPalette.inkSecondary)
                    Button {
                        vm.resetForRetry()
                        runToken += 1
                    } label: {
                        Text("重试")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GroupPalette.accentInk)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(GroupPalette.accentFill)
                            .clipShape(Capsule())
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("group-retry")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.messages.isEmpty {
            stateCard {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(GroupPalette.inkSecondary)
                    Text("群里还很安静")
                        .font(.subheadline)
                        .foregroundStyle(GroupPalette.inkSecondary)
                    Text("发句话开始吧")
                        .font(.caption)
                        .foregroundStyle(GroupPalette.inkSecondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func stateCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .groupGlass(cornerRadius: 22)
    }

    /// A6: 换角色/换边行距 16，同角色连续分泡 10；时间胶囊与系统胶囊自带上下 12 留白。
    private func messageTopPadding(index: Int, message: ChatMessage, showsTimePill: Bool) -> CGFloat {
        if showsTimePill || message.isSystem { return 0 }
        guard index > 0 else { return 16 }
        let previous = vm.messages[index - 1]
        if previous.isSystem { return 0 }
        let sameSpeaker = previous.isUser == message.isUser && previous.speakerId == message.speakerId
        return sameSpeaker ? 10 : 16
    }

    private func maxBubbleWidth(for width: CGFloat) -> CGFloat {
        let contentWidth = max(180, width - 24)
        let available = max(120, contentWidth - 42) // 头像 34 + 间距 8
        return min(300, contentWidth * 0.72, available)
    }

    private func handleScrollMetrics(_ metrics: GroupScrollMetrics, viewportHeight: CGFloat) {
        lastContentHeight = metrics.contentHeight
        lastContentOffset = metrics.offset
        let distanceFromBottom = metrics.contentHeight + metrics.offset - viewportHeight
        let nearBottom = distanceFromBottom < 80
        if isNearBottom != nearBottom {
            isNearBottom = nearBottom
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        isNearBottom = true
        DispatchQueue.main.async {
            if animated && !reduceMotion {
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(bottomAnchorID, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(bottomAnchorID, anchor: .bottom)
            }
        }
    }

    private func toggleVoice(_ message: ChatMessage) {
        guard let url = ChatService.assetURL(for: message.mediaPath) else {
            vm.showToast("语音文件不存在")
            return
        }
        Task { @MainActor in
            do {
                try await audio.toggle(seq: message.seq, url: url, fallbackDuration: message.meta?.dur)
            } catch {
                vm.showToast("语音播放失败")
            }
        }
    }

    private func performDelete(_ message: ChatMessage) {
        if audio.currentSeq == message.seq {
            audio.stop()
        }
        vm.deleteMessage(seq: message.seq)
        vm.showToast("已从本地移除")
        deleteFeedback += 1
    }

    // MARK: 底部：@ 芯片栏 + 待发图片 + 输入栏

    private var bottomChrome: some View {
        VStack(spacing: 0) {
            mentionBar
            pendingTray
            composerBar
        }
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(GroupPalette.bottomBarFill)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            GroupPalette.hairline.frame(height: 0.5)
        }
    }

    private var mentionBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(GroupChatMember.all) { member in
                    GroupMentionChip(
                        title: member.name,
                        accent: member.tone.accent,
                        identifier: "group-mention-\(member.id)"
                    ) {
                        composer.insertMention(member.name)
                    }
                }
                GroupMentionChip(
                    title: "全体",
                    systemImage: "person.3.fill",
                    accent: GroupPalette.accentText,
                    identifier: "group-mention-all"
                ) {
                    composer.insertMention("全体")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 2)
        }
        .frame(height: 36)
    }

    @ViewBuilder
    private var pendingTray: some View {
        if !vm.pendingImages.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(vm.pendingImages) { pending in
                        ZStack(alignment: .topTrailing) {
                            Group {
                                if let thumbnail = pending.thumbnail {
                                    Image(uiImage: thumbnail)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    ZStack {
                                        GroupPalette.glassFill
                                        Image(systemName: "photo")
                                            .font(.system(size: 18))
                                            .foregroundStyle(GroupPalette.inkSecondary)
                                    }
                                }
                            }
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(GroupPalette.avatarHairline, lineWidth: 0.7)
                            )
                            .shadow(color: GroupPalette.shadowAmbient, radius: 5, x: 0, y: 2)

                            Button {
                                vm.removePending(pending.id)
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.58))
                                        .frame(width: 20, height: 20)
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color.white)
                                }
                                .frame(width: 32, height: 32)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .offset(x: 9, y: -9)
                            .accessibilityIdentifier("group-pending-remove-\(pending.seq)")
                            .accessibilityLabel("移除图片")
                        }
                        .padding(.top, 6)
                        .padding(.trailing, 6)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 4)
            }
            .frame(height: 76)
            .transition(.move(edge: .bottom).combined(with: .opacity))
        }
    }

    private var trimmedInput: String {
        composer.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var sendDisabled: Bool {
        (trimmedInput.isEmpty && vm.pendingImages.isEmpty)
            || vm.sendPending
            || vm.isUploading
            || vm.isResetting
    }

    private var composerBar: some View {
        let uploading = vm.isUploading
        return HStack(alignment: .bottom, spacing: 8) {
            PhotosPicker(selection: $pickedItem, matching: .images) {
                Group {
                    if uploading {
                        ProgressView()
                            .controlSize(.small)
                            .tint(GroupPalette.inkPrimary)
                    } else {
                        Image(systemName: "photo")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(GroupPalette.inkPrimary)
                    }
                }
                .frame(width: 44, height: 44)
                .groupGlassChrome(Circle())
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(uploading || vm.isResetting)
            .onChange(of: pickedItem) { _, newItem in
                guard let newItem else { return }
                Task { @MainActor in
                    await vm.handlePicked(item: newItem)
                    pickedItem = nil
                }
            }
            .accessibilityIdentifier("group-photo")
            .accessibilityLabel("发送图片")

            HStack(alignment: .bottom, spacing: 6) {
                ZStack(alignment: .topLeading) {
                    if composer.text.isEmpty {
                        Text("说点什么…")
                            .font(.subheadline)
                            .foregroundStyle(GroupPalette.placeholderText)
                            .padding(.top, 9)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    GroupMentionTextView(
                        composer: composer,
                        isFocused: $inputFocused,
                        maxHeight: 104
                    )
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(GroupPalette.inputFill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(GroupPalette.hairline, lineWidth: 0.8)
                )
                .shadow(color: GroupPalette.shadowAmbient, radius: 8, x: 0, y: 3)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [GroupPalette.glassHighlight, Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .allowsHitTesting(false)
                )
            }
            .frame(maxWidth: .infinity)

            Button {
                sendCurrentInput()
            } label: {
                Group {
                    if vm.sendPending {
                        ProgressView()
                            .controlSize(.small)
                            .tint(sendDisabled ? GroupPalette.disabledInk : GroupPalette.accentInk)
                    } else {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(sendDisabled ? GroupPalette.disabledInk : GroupPalette.accentInk)
                    }
                }
                .frame(width: 44, height: 44)
                .background(Circle().fill(sendDisabled ? GroupPalette.disabledFill : GroupPalette.accentFill))
                .overlay(
                    Circle().fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.18), Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .clipShape(Circle())
                .shadow(
                    color: sendDisabled ? Color.clear : GroupPalette.shadowAmbient,
                    radius: 6,
                    x: 0,
                    y: 3
                )
                .contentShape(Circle())
            }
            .buttonStyle(GroupPressScaleButtonStyle())
            .disabled(sendDisabled)
            .animation(.easeInOut(duration: 0.16), value: sendDisabled)
            .accessibilityIdentifier("group-send")
            .accessibilityLabel(vm.sendPending ? "发送中" : "发送")
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 4)
    }

    private func sendCurrentInput() {
        let text = trimmedInput
        guard (!text.isEmpty || !vm.pendingImages.isEmpty), !sendDisabled else { return }
        composer.text = ""
        vm.send(text: text)
    }
}

// MARK: - 消息行与气泡(MeetView 气泡口径 + 浅奶油薄荷卡片)

/// A4/A5: 名字小标签(对齐网页 g-name：12/600、半透明白+毛玻璃、白细边、6pt tone 圆点)。
private struct GroupNameTag: View {
    let name: String
    let tone: MeetCharacterTone

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tone.deep)
                .frame(width: 6, height: 6)
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .tracking(0.2)
                .foregroundStyle(GroupPalette.nameTagInk)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background {
            ZStack {
                Capsule().fill(.ultraThinMaterial)
                Capsule().fill(GroupPalette.nameTagFill)
            }
        }
        .clipShape(Capsule())
        .overlay(
            Capsule().strokeBorder(GroupPalette.nameTagBorder, lineWidth: 0.65)
        )
        .shadow(color: GroupPalette.shadowContact, radius: 1, x: 0, y: 0.8)
        .accessibilityLabel(name)
    }
}

private struct GroupMessageRow: View {
    let message: ChatMessage
    let maxBubbleWidth: CGFloat
    @ObservedObject var audio: ChatAudioController
    let isFresh: Bool
    let onTapImage: (URL) -> Void
    let onPlayVoice: (ChatMessage) -> Void
    let onRequestDelete: (ChatMessage) -> Void

    private var member: GroupChatMember {
        GroupChatMember.member(for: message.speakerId)
    }

    /// 长按气泡菜单：原生 contextMenu + 破坏性红色「删除」(带垃圾桶图标)。
    @ViewBuilder
    private var deleteMenu: some View {
        Button(role: .destructive) {
            onRequestDelete(message)
        } label: {
            Label("删除", systemImage: "trash")
        }
    }

    var body: some View {
        Group {
            if message.isUser {
                userRow
            } else {
                assistantRow
            }
        }
        .modifier(GroupFreshArrival(fresh: isFresh))
    }

    // MARK: 小墨(右侧奶油白)

    private var userRow: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .trailing, spacing: 5) {
                GroupNameTag(name: GroupChatMember.user.name, tone: GroupChatMember.user.tone)
                userContent
                    .contextMenu { deleteMenu }
            }
            GroupAvatarTile(
                avatarPath: GroupChatMember.user.avatarPath,
                name: GroupChatMember.user.name,
                tone: GroupChatMember.user.tone,
                size: 32,
                cornerRadius: 10
            )
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder
    private var userContent: some View {
        if message.isImage {
            imageContent(isUser: true, tone: GroupChatMember.user.tone)
        } else if message.isVoice {
            GroupMessageRow.voiceContent(
                message: message,
                isUser: true,
                tone: GroupChatMember.user.tone,
                maxWidth: maxBubbleWidth,
                audio: audio,
                onPlayVoice: onPlayVoice
            )
        } else {
            let text = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
            // 语音/图片在各自分支；乐观 pending 行(seq<=0)整条不拆，避免发送中抖动。
            let fallback = text.isEmpty ? "……" : text
            let bubbles = message.seq <= 0 ? [fallback] : GroupMessageRow.sentences(fallback)
            VStack(alignment: .trailing, spacing: 6) {
                ForEach(Array(bubbles.enumerated()), id: \.offset) { _, segment in
                    Text(segment)
                        .font(.system(size: 15.5, weight: .medium))
                        .tracking(0.15)
                        .foregroundStyle(GroupPalette.userInk)
                        .lineSpacing(5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background {
                            let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                            ZStack {
                                shape.fill(GroupPalette.userBubble)
                                shape.fill(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.34), Color.clear],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                shape.strokeBorder(GroupPalette.userStroke, lineWidth: 0.8)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
                        .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
                        .frame(maxWidth: maxBubbleWidth, alignment: .trailing)
                }
            }
            .frame(maxWidth: maxBubbleWidth, alignment: .trailing)
        }
    }

    // MARK: 角色(左侧马卡龙气泡 + 显示名小字)

    private var assistantRow: some View {
        HStack(alignment: .top, spacing: 8) {
            GroupAvatarTile(
                avatarPath: member.avatarPath,
                name: member.name,
                tone: member.tone,
                size: 34,
                cornerRadius: 11
            )
            VStack(alignment: .leading, spacing: 5) {
                nameTag
                assistantContent
            }
            .contextMenu { deleteMenu }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var nameTag: some View {
        GroupNameTag(name: member.name, tone: member.tone)
    }

    @ViewBuilder
    private var assistantContent: some View {
        if message.isImage {
            imageContent(isUser: false, tone: member.tone)
        } else if message.isVoice {
            GroupMessageRow.voiceContent(
                message: message,
                isUser: false,
                tone: member.tone,
                maxWidth: maxBubbleWidth,
                audio: audio,
                onPlayVoice: onPlayVoice
            )
        } else {
            let trimmed = message.content.trimmingCharacters(in: .whitespacesAndNewlines)
            let parts = MeetBubbleParser.parse(trimmed.isEmpty ? "……" : message.content)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    // pending/非服务端行不拆；语音/图片已在上方分支排除。
                    let sentences = message.seq <= 0 ? [part.text] : GroupMessageRow.sentences(part.text)
                    switch part.kind {
                    case .narration:
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(sentences.enumerated()), id: \.offset) { _, sentence in
                                Text(sentence)
                                    .font(.system(size: 15, weight: .medium))
                                    .tracking(0.15)
                                    .italic()
                                    .foregroundStyle(GroupPalette.narrationInk)
                                    .lineSpacing(5)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 10)
                                    .groupGlass(
                                        cornerRadius: 16,
                                        fill: GroupPalette.narrationFill,
                                        ambientRadius: 6,
                                        ambientY: 4,
                                        contactRadius: 1.5,
                                        contactY: 1
                                    )
                                    .frame(maxWidth: maxBubbleWidth, alignment: .leading)
                            }
                        }
                    case .say:
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(sentences.enumerated()), id: \.offset) { subIndex, sentence in
                                GroupCrayonBubble(
                                    tone: member.tone,
                                    seed: GroupMessageRow.seed(seq: message.seq, index: index, subIndex: subIndex),
                                    cornerRadius: 16
                                ) {
                                    Text(sentence)
                                        .font(.system(size: 15.5, weight: .medium))
                                        .tracking(0.15)
                                        .foregroundStyle(member.tone.ink)
                                        .lineSpacing(5)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                }
                                .frame(maxWidth: maxBubbleWidth, alignment: .leading)
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: 图片 / 语音

    @ViewBuilder
    private func imageContent(isUser: Bool, tone: MeetCharacterTone) -> some View {
        let url = ChatService.assetURL(for: message.mediaPath)
        VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
            if let url {
                Button {
                    onTapImage(url)
                } label: {
                    AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                        if let image = phase.image {
                            image.resizable()
                                .scaledToFit()
                                .frame(maxWidth: 180, maxHeight: 240)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.45), lineWidth: 0.8)
                                )
                                .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
                                .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
                        } else {
                            imagePlaceholder()
                        }
                    }
                }
                .buttonStyle(GroupPressScaleButtonStyle())
                .accessibilityLabel("查看图片")
            } else {
                imagePlaceholder()
            }

            if let vision = message.meta?.vision, !vision.isEmpty {
                HStack(spacing: 3) {
                    Image(systemName: "eye")
                        .font(.system(size: 10, weight: .medium))
                    Text("已识图")
                        .font(.caption2.weight(.medium))
                }
                .foregroundStyle(GroupPalette.inkSecondary)
            }
        }
        .frame(maxWidth: maxBubbleWidth, alignment: isUser ? .trailing : .leading)
    }

    private func imagePlaceholder() -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(message.isUser ? GroupPalette.userBubble : GroupPalette.glassFill)
            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(GroupPalette.inkSecondary)
        }
        .frame(width: 140, height: 140)
        .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
        .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
    }

    @ViewBuilder
    private static func voiceContent(
        message: ChatMessage,
        isUser: Bool,
        tone: MeetCharacterTone,
        maxWidth: CGFloat,
        audio: ChatAudioController,
        onPlayVoice: @escaping (ChatMessage) -> Void
    ) -> some View {
        if ChatService.assetURL(for: message.mediaPath) != nil {
            GroupVoiceBubble(
                message: message,
                isUser: isUser,
                tone: tone,
                maxWidth: maxWidth,
                audio: audio,
                onToggle: { onPlayVoice(message) }
            )
        } else if isUser {
            Text("[语音]")
                .font(.system(size: 15.5, weight: .medium))
                .tracking(0.15)
                .foregroundStyle(GroupPalette.userInk)
                .lineSpacing(5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(GroupPalette.userBubble)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
                .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
                .frame(maxWidth: maxWidth, alignment: .trailing)
        } else {
            Text("[语音]")
                .font(.system(size: 15.5, weight: .medium))
                .tracking(0.15)
                .foregroundStyle(tone.ink)
                .lineSpacing(5)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(tone.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
                .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
                .frame(maxWidth: maxWidth, alignment: .leading)
        }
    }

    private static func sentences(_ text: String) -> [String] {
        let segments = GroupSentenceSplit.split(text)
        return segments.isEmpty ? ["……"] : segments
    }

    private static func seed(seq: Int, index: Int, subIndex: Int) -> UInt64 {
        let base = UInt64(bitPattern: Int64(seq)) &* 0x9E3779B97F4A7C15
        let order = (UInt64(UInt32(truncatingIfNeeded: index)) << 32)
            | UInt64(UInt32(truncatingIfNeeded: subIndex))
        return base &+ (order &+ 1) &* 0x517CC1B727220A95
    }
}

// MARK: - 新消息入场(轻微上浮，尊重减弱动态效果)

private struct GroupFreshArrival: ViewModifier {
    let fresh: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(fresh && !shown ? 0 : 1)
            .offset(y: fresh && !shown && !reduceMotion ? 8 : 0)
            .onAppear {
                guard fresh else {
                    shown = true
                    return
                }
                if reduceMotion {
                    shown = true
                } else {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                        shown = true
                    }
                }
            }
    }
}

private struct GroupPressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

// MARK: - 角色气泡彩铅底块(对齐 MeetView 质感)

private struct GroupCrayonRNG {
    private var state: UInt64
    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
    mutating func unit() -> CGFloat {
        CGFloat((next() >> 16) & 0xFFFF) / 65535.0
    }
    mutating func range(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        lo + (hi - lo) * unit()
    }
}

private struct GroupCrayonSurface: View {
    let tone: MeetCharacterTone
    let seed: UInt64

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 0, h > 0 else { return }
            var rng = GroupCrayonRNG(
                seed: UInt64(max(1, Int(w * 23 + h * 53))) ^ (seed &* 0x9E3779B97F4A7C15)
            )
            let highlight = tone.surfaceHighlight
            let deep = tone.deep

            let washCount = max(3, Int(h / 24))
            for i in 0..<washCount {
                let progress = CGFloat(i) / CGFloat(max(1, washCount - 1))
                let baseY = progress * h + rng.range(-3, 3)
                let startX = rng.range(-8, w * 0.12)
                let endX = rng.range(w * 0.88, w + 8)
                let midX = (startX + endX) * 0.5
                let slope = rng.range(-0.07, 0.02)
                let endY = baseY + (endX - startX) * slope + rng.range(-2, 2)

                var stroke = Path()
                stroke.move(to: CGPoint(x: startX, y: baseY))
                stroke.addQuadCurve(
                    to: CGPoint(x: endX, y: endY),
                    control: CGPoint(x: midX, y: baseY + (midX - startX) * slope + rng.range(-2, 2))
                )
                let pick = rng.unit()
                let color = pick < 0.58 ? highlight : deep
                let alpha = pick < 0.58 ? rng.range(0.14, 0.26) : rng.range(0.04, 0.09)
                context.stroke(
                    stroke,
                    with: .color(color.opacity(Double(alpha))),
                    style: StrokeStyle(lineWidth: rng.range(8, 14), lineCap: .round, lineJoin: .round)
                )
            }

            let dryCount = max(10, Int(h * 0.22))
            for _ in 0..<dryCount {
                let startX = rng.range(-8, w * 0.3)
                let span = rng.range(w * 0.45, w)
                let endX = min(w + 8, startX + span)
                let baseY = rng.range(1, max(5, h - 1))
                let slope = rng.range(-0.07, 0.03)
                let midX = (startX + endX) * 0.5
                let endY = baseY + (endX - startX) * slope + rng.range(-2, 2)

                var path = Path()
                path.move(to: CGPoint(x: startX, y: baseY))
                path.addQuadCurve(
                    to: CGPoint(x: endX, y: endY),
                    control: CGPoint(x: midX, y: baseY + (midX - startX) * slope + rng.range(-2, 2))
                )
                let isDeep = rng.unit() < 0.58
                let color = isDeep ? deep : highlight
                let alpha = isDeep ? rng.range(0.07, 0.14) : rng.range(0.14, 0.24)
                context.stroke(
                    path,
                    with: .color(color.opacity(Double(alpha))),
                    style: StrokeStyle(lineWidth: rng.range(1.0, 2.0), lineCap: .round)
                )
            }

            let toothCount = min(90, max(24, Int(w * h / 380)))
            for _ in 0..<toothCount {
                let gx = rng.range(0, w)
                let gy = rng.range(0, h)
                let isHighlight = rng.unit() < 0.55
                let gw = rng.range(0.8, 1.8)
                let gh = rng.range(0.6, 1.3)
                let dot = Path(CGRect(x: gx - gw * 0.5, y: gy - gh * 0.5, width: gw, height: gh))
                let color = isHighlight ? highlight : deep
                let alpha = isHighlight ? rng.range(0.20, 0.36) : rng.range(0.05, 0.11)
                context.fill(dot, with: .color(color.opacity(Double(alpha))))
            }
        }
        .background(tone.surface)
        .allowsHitTesting(false)
    }
}

private struct GroupCrayonBubble<Content: View>: View {
    let tone: MeetCharacterTone
    let seed: UInt64
    let cornerRadius: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background {
                ZStack {
                    GroupCrayonSurface(tone: tone, seed: seed)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [GroupPalette.crayonSheen, Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
            .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
    }
}

// MARK: - 语音气泡(波形 + 时长 + ChatAudioController)

private struct GroupVoiceBubble: View {
    let message: ChatMessage
    let isUser: Bool
    let tone: MeetCharacterTone
    let maxWidth: CGFloat
    @ObservedObject var audio: ChatAudioController
    let onToggle: () -> Void

    private var isCurrent: Bool { audio.currentSeq == message.seq }
    private var isPlaying: Bool { isCurrent && audio.isPlaying }
    private var progress: Double { isCurrent ? audio.progress : 0 }
    private var displayDuration: Double {
        if let dur = message.meta?.dur, dur > 0 { return dur }
        return isCurrent ? audio.loadedDuration : 0
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(playFill)
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(playIcon)
                }
                .frame(width: 30, height: 30)

                GroupWaveform(
                    progress: progress,
                    seed: message.seq,
                    activeColor: waveActive,
                    trackColor: waveTrack
                )
                .frame(width: 104, height: 26)
                .accessibilityHidden(true)

                Text(durationLabel)
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(durationColor)
                    .frame(minWidth: 26, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(bubbleBackground)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isUser ? GroupPalette.userStroke : tone.deep.opacity(0.18), lineWidth: 0.7)
            )
            .shadow(color: GroupPalette.shadowAmbient, radius: 6, x: 0, y: 4)
            .shadow(color: GroupPalette.shadowContact, radius: 1.5, x: 0, y: 1)
        }
        .buttonStyle(GroupPressScaleButtonStyle())
        .frame(maxWidth: maxWidth, alignment: isUser ? .trailing : .leading)
        .accessibilityIdentifier("group-voice-\(message.seq)")
        .accessibilityLabel("语音消息，\(durationLabel)，\(isPlaying ? "正在播放，点按暂停" : "点按播放")")
    }

    private var bubbleBackground: Color {
        isUser ? GroupPalette.userBubble : tone.surface
    }

    private var playFill: Color {
        isUser ? GroupPalette.accentFill : tone.actionFill
    }

    private var playIcon: Color {
        isUser ? GroupPalette.accentInk : tone.actionInk
    }

    private var waveActive: Color {
        isUser ? GroupPalette.accentText : tone.accent
    }

    private var waveTrack: Color {
        isUser ? GroupPalette.userInk.opacity(0.16) : tone.ink.opacity(0.16)
    }

    private var durationColor: Color {
        isUser ? GroupPalette.userInk.opacity(0.78) : tone.ink.opacity(0.82)
    }

    private var durationLabel: String {
        let duration = displayDuration
        return duration > 0 ? "\(Int(duration.rounded()))″" : "0″"
    }
}

private struct GroupWaveform: View {
    let progress: Double
    let seed: Int
    let activeColor: Color
    let trackColor: Color

    private let barCount = 18

    var body: some View {
        let clamped = max(0, min(1, progress))
        HStack(alignment: .center, spacing: 2.5) {
            ForEach(0..<barCount, id: \.self) { index in
                Capsule()
                    .fill(Double(index) / Double(max(1, barCount - 1)) <= clamped ? activeColor : trackColor)
                    .frame(width: 3, height: barHeight(index))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.linear(duration: 0.1), value: clamped)
    }

    private func barHeight(_ index: Int) -> CGFloat {
        let mixed = UInt64(bitPattern: Int64(seed)) &* 0x9E3779B97F4A7C15
            &+ UInt64(index + 3) &* 0x517CC1B727220A95
        let unit = CGFloat((mixed >> 16) & 0xFFFF) / 65535.0
        return 6 + unit * 16
    }
}

// MARK: - 系统灰字胶囊 / 时间胶囊 / typing 胶囊

private struct GroupSystemBand: View {
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 26)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(GroupPalette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .groupGlassChrome(Capsule(), fill: GroupPalette.systemFill)
            Spacer(minLength: 26)
        }
        .padding(.vertical, 12)
    }
}

private struct GroupTimePill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(GroupPalette.inkSecondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 4)
            .groupGlassChrome(Capsule(), fill: GroupPalette.timePillFill)
            .padding(.vertical, 12)
    }
}

private struct GroupTypingCapsule: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: 0.32)) { timeline in
                let step = reduceMotion
                    ? 0
                    : Int(timeline.date.timeIntervalSinceReferenceDate / 0.32) % 3
                HStack(spacing: 3) {
                    ForEach(0..<3, id: \.self) { index in
                        Circle()
                            .fill(GroupPalette.accentText)
                            .frame(width: 5, height: 5)
                            .opacity(index == step ? 1 : 0.32)
                    }
                }
                .animation(.easeInOut(duration: 0.22), value: step)
            }
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(GroupPalette.typingInk)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .groupGlassChrome(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(text)
    }
}

// MARK: - 头像 / 六格拼贴

struct GroupAvatarTile: View {
    let avatarPath: String?
    let name: String
    let tone: MeetCharacterTone
    let size: CGFloat
    var width: CGFloat? = nil
    var height: CGFloat? = nil
    var cornerRadius: CGFloat? = nil

    private var tileWidth: CGFloat { width ?? size }
    private var tileHeight: CGFloat { height ?? size }
    private var tileRadius: CGFloat { cornerRadius ?? size * 0.30 }

    var body: some View {
        Group {
            if let url = ChatService.assetURL(for: avatarPath) {
                AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                    if let image = phase.image {
                        image.resizable()
                            .scaledToFill()
                    } else {
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: tileWidth, height: tileHeight)
        .clipShape(RoundedRectangle(cornerRadius: tileRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: tileRadius, style: .continuous)
                .strokeBorder(GroupPalette.avatarHairline, lineWidth: 0.7)
        )
        .shadow(color: GroupPalette.shadowContact, radius: 2, x: 0, y: 1)
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        let minSide = min(tileWidth, tileHeight)
        return ZStack {
            tone.surface
            Text(initial)
                .font(.system(size: max(9, minSide * 0.44), weight: .bold))
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private var initial: String {
        if let last = name.trimmingCharacters(in: .whitespacesAndNewlines).last {
            return String(last)
        }
        return "?"
    }
}

struct GroupCollageAvatar: View {
    var size: CGFloat = 54

    var body: some View {
        let padding = max(2.5, size * 0.055)
        let gap = max(1.5, size * 0.035)
        let cellWidth = max(6, (size - padding * 2 - gap * 2) / 3)
        let cellHeight = max(8, (size - padding * 2 - gap) / 2)
        let radius = min(cellWidth, cellHeight) * 0.28
        let members = GroupChatMember.collage

        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(GroupPalette.collageBackdrop)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                        .strokeBorder(GroupPalette.collageBorder, lineWidth: 0.8)
                )
                .shadow(color: GroupPalette.shadowAmbient, radius: 5, x: 0, y: 2.5)
                .shadow(color: GroupPalette.shadowContact, radius: 1.2, x: 0, y: 0.8)

            VStack(spacing: gap) {
                HStack(spacing: gap) {
                    tile(members[0], width: cellWidth, height: cellHeight, radius: radius)
                    tile(members[1], width: cellWidth, height: cellHeight, radius: radius)
                    tile(members[2], width: cellWidth, height: cellHeight, radius: radius)
                }
                HStack(spacing: gap) {
                    tile(members[3], width: cellWidth, height: cellHeight, radius: radius)
                    tile(members[4], width: cellWidth, height: cellHeight, radius: radius)
                    tile(members[5], width: cellWidth, height: cellHeight, radius: radius)
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func tile(_ member: GroupChatMember, width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        GroupAvatarTile(
            avatarPath: member.avatarPath,
            name: member.name,
            tone: member.tone,
            size: min(width, height),
            width: width,
            height: height,
            cornerRadius: radius
        )
        .shadow(color: .clear, radius: 0)
    }
}

// MARK: - @ 提及芯片

private struct GroupMentionChip: View {
    let title: String
    var systemImage: String? = nil
    let accent: Color
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accent)
                } else {
                    Circle()
                        .fill(accent)
                        .frame(width: 6, height: 6)
                }
                Text(title)
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(GroupPalette.inkPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background {
                let shape = Capsule()
                ZStack {
                    shape.fill(GroupPalette.chipFill)
                    shape.fill(
                        LinearGradient(
                            colors: [GroupPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .overlay(
                Capsule().strokeBorder(GroupPalette.chipStroke, lineWidth: 0.7)
            )
            .clipShape(Capsule())
            .shadow(color: GroupPalette.shadowContact, radius: 1, x: 0, y: 1)
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(GroupPressScaleButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityLabel("提及\(title)")
    }
}

// MARK: - 输入框(UIKit 光标插入 + 自动增高)

struct GroupMentionTextView: UIViewRepresentable {
    @ObservedObject var composer: GroupChatComposer
    @Binding var isFocused: Bool
    let maxHeight: CGFloat

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let textView = UITextView()
        textView.delegate = context.coordinator
        textView.backgroundColor = .clear
        textView.text = composer.text
        textView.font = UIFont.preferredFont(forTextStyle: .subheadline)
        textView.adjustsFontForContentSizeCategory = true
        textView.textColor = UIColor(GroupPalette.inkPrimary)
        textView.tintColor = UIColor(GroupPalette.accentText)
        textView.isScrollEnabled = true
        textView.showsVerticalScrollIndicator = false
        textView.alwaysBounceVertical = false
        textView.textContainerInset = UIEdgeInsets(top: 9, left: 0, bottom: 9, right: 0)
        textView.textContainer.lineFragmentPadding = 0
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        composer.textView = textView
        return textView
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        context.coordinator.parent = self
        if composer.textView !== uiView {
            composer.textView = uiView
        }
        if uiView.markedTextRange == nil && uiView.text != composer.text {
            uiView.text = composer.text
            uiView.invalidateIntrinsicContentSize()
        }
        if isFocused != uiView.isFirstResponder {
            DispatchQueue.main.async {
                if isFocused, !uiView.isFirstResponder {
                    _ = uiView.becomeFirstResponder()
                } else if !isFocused, uiView.isFirstResponder {
                    _ = uiView.resignFirstResponder()
                }
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let width = proposal.width ?? (uiView.bounds.width > 0 ? uiView.bounds.width : 220)
        let font = uiView.font ?? UIFont.preferredFont(forTextStyle: .subheadline)
        let text = composer.text
        let textWidth = max(1, width - uiView.textContainerInset.left - uiView.textContainerInset.right)
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        let contentHeight = ceil(rect.height) + uiView.textContainerInset.top + uiView.textContainerInset.bottom
        let height = min(max(contentHeight, 36), maxHeight)
        return CGSize(width: width, height: height)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: GroupMentionTextView

        init(_ parent: GroupMentionTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.composer.text = textView.text ?? ""
            textView.invalidateIntrinsicContentSize()
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            if !parent.isFocused {
                parent.isFocused = true
            }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            if parent.isFocused {
                parent.isFocused = false
            }
        }
    }
}

// MARK: - 置顶群卡(拼贴头像 + 缓存摘要 + typing + S17 未读红点)

/// 未读红点数字：样式对齐 ChatDigestRow(11pt semibold / 白字 / ≥18pt 胶囊 / #FA5151)。
struct GroupUnreadBadge: View {
    let unread: Int

    var body: some View {
        Text(unread > 99 ? "99+" : "\(unread)")
            .font(.system(size: 11, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(Color.white)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
            .background(GroupPalette.badgeRed)
            .clipShape(Capsule())
            .accessibilityLabel("\(unread) 条未读")
    }
}

@MainActor
final class GroupChatCardModel: ObservableObject {
    @Published private(set) var digest = GroupChatDigest(lastSeq: 0, lastTs: nil, preview: "", typingIds: [])
    @Published private(set) var unread = 0

    private var messages: [ChatMessage] = []
    private var typingIds: [String] = []
    private var refreshInFlight = false

    var typingNames: [String] {
        GroupChatDisplayLogic.typingDisplayNames(from: digest.typingIds)
    }

    func reloadFromCache() {
        messages = CacheStore.loadChatMessages(charId: GroupChatService.groupId)
        digest = GroupChatService.buildDigest(messages: messages, typingIds: typingIds)
        syncUnread()
    }

    func refresh() async {
        guard !refreshInFlight else { return }
        refreshInFlight = true
        defer { refreshInFlight = false }

        messages = CacheStore.loadChatMessages(charId: GroupChatService.groupId)
        var ids = typingIds
        if let fetched = try? await GroupChatService.fetchTyping() {
            ids = fetched
        }
        guard !Task.isCancelled else { return }
        typingIds = ids
        // 拉 typing 期间调度器/群房间可能已更新缓存,以最新缓存重算 digest 与红点
        messages = CacheStore.loadChatMessages(charId: GroupChatService.groupId)
        digest = GroupChatService.buildDigest(messages: messages, typingIds: ids)
        syncUnread()
    }

    private func syncUnread() {
        // 首次见到水位先 seedIfNeeded 基线=当前 lastSeq(防历史轰炸),再求 unread=max(0,lastSeq-readSeq)
        unread = GroupChatService.unreadCount(lastSeq: digest.lastSeq)
    }

    func runPolling() async {
        await refresh()
        while !Task.isCancelled {
            do {
                try await Task.sleep(nanoseconds: 15_000_000_000)
            } catch {
                return
            }
            guard !Task.isCancelled else { return }
            await refresh()
        }
    }
}

struct GroupChatCardSection: View {
    @StateObject private var model = GroupChatCardModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationLink {
            GroupChatView()
        } label: {
            GroupChatCardRow(digest: model.digest, typingNames: model.typingNames, unread: model.unread)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("group-chat-row")
        .accessibilityLabel(accessibilityText)
        .onAppear {
            model.reloadFromCache()
        }
        .task(id: scenePhase) {
            model.reloadFromCache()
            guard scenePhase == .active else { return }
            await model.runPolling()
        }
    }

    private var accessibilityText: String {
        var parts = ["相亲相爱一家人群聊"]
        if model.unread > 0 {
            parts.append("\(model.unread) 条未读")
        }
        if let typing = GroupChatDisplayLogic.typingText(from: model.typingNames) {
            parts.append(typing)
        } else {
            let preview = model.digest.preview.trimmingCharacters(in: .whitespacesAndNewlines)
            if !preview.isEmpty { parts.append(preview) }
        }
        return parts.joined(separator: "，")
    }
}

private struct GroupChatCardRow: View {
    let digest: GroupChatDigest
    let typingNames: [String]
    let unread: Int

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            GroupCollageAvatar(size: 54)

            VStack(alignment: .leading, spacing: 4) {
                Text("相亲相爱一家人")
                    .font(.headline)
                    .foregroundStyle(GroupPalette.inkPrimary)
                    .lineLimit(1)

                if let typing = GroupChatDisplayLogic.typingText(from: typingNames) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(GroupPalette.accentText)
                            .frame(width: 5, height: 5)
                        Text(typing)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(GroupPalette.accentText)
                            .lineLimit(1)
                    }
                } else {
                    Text(previewText)
                        .font(.footnote)
                        .foregroundStyle(GroupPalette.inkSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 6)

            VStack(alignment: .trailing, spacing: 5) {
                Text(ChatTime.relativeListTime(from: digest.lastTs))
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(GroupPalette.timeText)
                    .lineLimit(1)
                if unread > 0 {
                    GroupUnreadBadge(unread: unread)
                        .accessibilityHidden(true)
                        .transition(.scale(scale: 0.7).combined(with: .opacity))
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(GroupPalette.inkSecondary.opacity(0.55))
                }
            }
            .animation(.snappy(duration: 0.22), value: unread > 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background {
            let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            shape
                .fill(
                    LinearGradient(
                        colors: [GroupPalette.cardTop, GroupPalette.cardBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(shape.fill(LinearGradient(colors: [Color.white.opacity(0.28), Color.clear], startPoint: .topLeading, endPoint: .center)))
                .overlay(shape.strokeBorder(GroupPalette.cardBorder, lineWidth: 0.8))
                .shadow(color: GroupPalette.shadowAmbient, radius: 10, x: 0, y: 5)
                .shadow(color: GroupPalette.shadowContact, radius: 2, x: 0, y: 1)
        }
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var previewText: String {
        let trimmed = digest.preview.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "和五个角色一起聊天" : trimmed
    }
}

// MARK: - 全屏图片查看(复用 ChatView 模式，独立定义避免改动 ChatView 本体)

private struct GroupChatImageLightboxView: View {
    let item: GroupChatLightboxItem
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
                .onTapGesture { dismiss() }

            AsyncImage(url: item.url, transaction: Transaction(animation: .none)) { phase in
                if let image = phase.image {
                    image.resizable()
                        .scaledToFit()
                        .scaleEffect(scale)
                        .offset(offset)
                        .gesture(magnificationGesture.simultaneously(with: dragGesture))
                        .onTapGesture(count: 2) { toggleZoom() }
                } else if phase.error != nil {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 30))
                        Text("图片加载失败")
                            .font(.footnote)
                    }
                    .foregroundStyle(Color.white.opacity(0.75))
                } else {
                    ProgressView()
                        .tint(Color.white)
                }
            }
            .padding(16)

            VStack {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.18))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭图片")
                    .padding(.trailing, 16)
                    .padding(.top, 8)
                }
                Spacer()
            }
        }
    }

    private var magnificationGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(max(baseScale * value.magnification, 1), 4)
            }
            .onEnded { _ in
                baseScale = scale
                if scale <= 1.01 { resetZoom() }
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1 else { return }
                offset = CGSize(
                    width: baseOffset.width + value.translation.width,
                    height: baseOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                if scale <= 1.01 {
                    resetZoom()
                } else {
                    baseOffset = offset
                }
            }
    }

    private func toggleZoom() {
        withAnimation(.easeInOut(duration: 0.2)) {
            if scale > 1.01 {
                resetZoom()
            } else {
                scale = 2
                baseScale = 2
            }
        }
    }

    private func resetZoom() {
        scale = 1
        baseScale = 1
        offset = .zero
        baseOffset = .zero
    }
}
