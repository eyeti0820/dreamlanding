import SwiftUI
import PhotosUI
import ImageIO
import AVFoundation

// MARK: - 配色(仿微信 IM；深浅色动态)

private enum ChatPalette {
    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    static let listBackground = dynamic(
        light: UIColor(red: 0.929, green: 0.929, blue: 0.929, alpha: 1),
        dark: UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
    )
    static let chatBackground = dynamic(
        light: UIColor(red: 0.969, green: 0.969, blue: 0.969, alpha: 1),
        dark: UIColor(red: 0.071, green: 0.071, blue: 0.078, alpha: 1)
    )
    static let headerBackground = dynamic(
        light: UIColor(red: 0.929, green: 0.929, blue: 0.929, alpha: 1),
        dark: UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
    )
    static let listRow = dynamic(
        light: UIColor.white,
        dark: UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
    )
    static let barBackground = dynamic(
        light: UIColor(red: 0.969, green: 0.969, blue: 0.969, alpha: 1),
        dark: UIColor(red: 0.110, green: 0.110, blue: 0.118, alpha: 1)
    )
    static let inputBackground = dynamic(
        light: UIColor.white,
        dark: UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1)
    )
    static let divider = dynamic(
        light: UIColor(red: 0.863, green: 0.863, blue: 0.863, alpha: 1),
        dark: UIColor(white: 1.0, alpha: 0.12)
    )
    static let primaryText = dynamic(
        light: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1),
        dark: UIColor(red: 0.949, green: 0.949, blue: 0.949, alpha: 1)
    )
    static let secondaryText = dynamic(
        light: UIColor(red: 0.600, green: 0.600, blue: 0.600, alpha: 1),
        dark: UIColor(red: 0.604, green: 0.604, blue: 0.624, alpha: 1)
    )
    static let timeText = dynamic(
        light: UIColor(red: 0.698, green: 0.698, blue: 0.698, alpha: 1),
        dark: UIColor(red: 0.435, green: 0.435, blue: 0.451, alpha: 1)
    )
    static let linkBlue = dynamic(
        light: UIColor(red: 0.357, green: 0.557, blue: 0.937, alpha: 1),
        dark: UIColor(red: 0.498, green: 0.690, blue: 0.969, alpha: 1)
    )
    static let typingBlue = dynamic(
        light: UIColor(red: 0.357, green: 0.557, blue: 0.937, alpha: 1),
        dark: UIColor(red: 0.498, green: 0.690, blue: 0.969, alpha: 1)
    )
    static let accentGreen = Color(red: 0.027, green: 0.757, blue: 0.376) // #07C160
    /// 状态卡重试按钮用更深绿(白字对比 ≥5.4:1)，不改动既有聊天发送键
    static let stateActionGreen = Color(red: 10 / 255, green: 122 / 255, blue: 62 / 255) // #0A7A3E
    static let badgeRed = Color(red: 0.980, green: 0.318, blue: 0.318) // #FA5151
    static let bubbleUser = dynamic(
        light: UIColor(red: 0.584, green: 0.925, blue: 0.412, alpha: 1), // #95EC69
        dark: UIColor(red: 0.243, green: 0.710, blue: 0.459, alpha: 1)
    )
    static let bubbleUserText = dynamic(
        light: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1),
        dark: UIColor.white
    )
    static let bubbleChar = dynamic(
        light: UIColor.white,
        dark: UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1)
    )
    static let bubbleCharText = dynamic(
        light: UIColor(red: 0.067, green: 0.067, blue: 0.067, alpha: 1),
        dark: UIColor(red: 0.949, green: 0.949, blue: 0.949, alpha: 1)
    )
    static let parenBubble = dynamic(
        light: UIColor(red: 0.941, green: 0.937, blue: 0.925, alpha: 1),
        dark: UIColor(red: 0.141, green: 0.141, blue: 0.149, alpha: 1)
    )
    static let parenText = dynamic(
        light: UIColor(red: 0.420, green: 0.420, blue: 0.420, alpha: 1),
        dark: UIColor(red: 0.627, green: 0.627, blue: 0.647, alpha: 1)
    )
    static let systemPillBg = dynamic(
        light: UIColor(red: 0.784, green: 0.784, blue: 0.784, alpha: 1),
        dark: UIColor(red: 0.290, green: 0.290, blue: 0.310, alpha: 1)
    )
    static let systemPillText = Color.white
    static let timePillBg = dynamic(
        light: UIColor(red: 0.878, green: 0.878, blue: 0.878, alpha: 1),
        dark: UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1)
    )
    static let timePillText = dynamic(
        light: UIColor(red: 0.620, green: 0.620, blue: 0.620, alpha: 1),
        dark: UIColor(red: 0.604, green: 0.604, blue: 0.624, alpha: 1)
    )
    static let errorPillBg = dynamic(
        light: UIColor(red: 1.000, green: 0.914, blue: 0.914, alpha: 1),
        dark: UIColor(red: 0.290, green: 0.141, blue: 0.141, alpha: 1)
    )
    static let errorText = dynamic(
        light: UIColor(red: 0.839, green: 0.271, blue: 0.271, alpha: 1),
        dark: UIColor(red: 1.000, green: 0.502, blue: 0.502, alpha: 1)
    )
    static let imagePlaceholder = dynamic(
        light: UIColor(red: 0.937, green: 0.937, blue: 0.937, alpha: 1),
        dark: UIColor(red: 0.173, green: 0.173, blue: 0.180, alpha: 1)
    )
    static let voiceAccent = Color(red: 0.847, green: 0.620, blue: 0.580) // #D89E94
    static let voiceDurationText = Color(red: 0.769, green: 0.514, blue: 0.478) // #C4837A
    static let toastBackground = Color.black.opacity(0.78)
}

private extension ChatCast {
    static func color(for charId: String) -> Color {
        switch charId {
        case "xiazhou":
            return Color(red: 91 / 255, green: 141 / 255, blue: 239 / 255)
        case "shenxinghui":
            return Color(red: 154 / 255, green: 127 / 255, blue: 209 / 255)
        case "lishen":
            return Color(red: 63 / 255, green: 168 / 255, blue: 160 / 255)
        case "qiyu":
            return Color(red: 232 / 255, green: 131 / 255, blue: 79 / 255)
        case "qinche":
            return Color(red: 199 / 255, green: 81 / 255, blue: 90 / 255)
        default:
            return Color(red: 0.541, green: 0.592, blue: 0.659)
        }
    }
}

// MARK: - 头像(优先 digest.avatar 图片，失败/为空回退角色色块)

private struct ChatAvatar: View {
    let avatarPath: String?
    let name: String
    let charId: String?
    let size: CGFloat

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
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: max(5, size * 0.13), style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: max(5, size * 0.13), style: .continuous)
                .stroke(Color.black.opacity(0.05), lineWidth: 0.5)
        )
    }

    private var fallback: some View {
        ZStack {
            fillColor
            Text(initial)
                .font(.system(size: size * 0.4, weight: .semibold))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private var fillColor: Color {
        guard let charId else {
            return Color(red: 0.541, green: 0.592, blue: 0.659)
        }
        return ChatCast.color(for: charId)
    }

    private var initial: String {
        if let last = name.last { return String(last) }
        return "?"
    }
}

// MARK: - 会话列表 ViewModel

@MainActor
final class ChatListViewModel: ObservableObject {
    @Published private(set) var digests: [ChatDigest] = []
    @Published private(set) var readSeqs: [String: Int] = [:]
    @Published private(set) var isInitialLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var hasFetchedOnce = false

    /// S5: 列表页为慢档(15s)，由统一调度器驱动；页面消失自动注销，后台暂停。
    func runPolling() async {
        await SyncScheduler.shared.runPeriodicJob(tier: .slow, module: .chatList) { [weak self] in
            await self?.refresh()
        }
    }

    func refresh(force: Bool = false) async {
        if !hasFetchedOnce { isInitialLoading = true }
        defer { isInitialLoading = false }
        guard let chars = await SyncScheduler.shared.fetchChatDigests(force: force) else {
            // 取消(页面消失/切后台)不标记首刷完成，避免未知角色 deep_link 误判为“加载成功且无此角色”
            if Task.isCancelled { return }
            hasFetchedOnce = true
            if digests.isEmpty { loadFailed = true }
            return
        }
        guard !Task.isCancelled else { return }
        for digest in chars {
            ChatReadStore.seedIfNeeded(charId: digest.charId, lastSeq: digest.lastSeq)
        }
        digests = chars
        reloadReadState()
        loadFailed = false
        hasFetchedOnce = true
    }

    func reloadReadState() {
        var map: [String: Int] = [:]
        for digest in digests {
            if let seq = ChatReadStore.readSeq(for: digest.charId) {
                map[digest.charId] = seq
            }
        }
        readSeqs = map
    }

    func unreadCount(for digest: ChatDigest) -> Int {
        if let read = readSeqs[digest.charId] {
            return max(0, digest.lastSeq - read)
        }
        return ChatReadStore.unreadCount(charId: digest.charId, lastSeq: digest.lastSeq)
    }
}

// MARK: - 会话列表页(替换 GaiaNavigation chat 占位)

struct ChatListView: View {
    var showsBack: Bool = true
    @StateObject private var model = ChatListViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var meetSheetDigest: ChatDigest?
    @State private var pendingMeetLaunch: MeetLaunchRoute?
    @State private var meetRoute: MeetLaunchRoute?
    @ObservedObject private var router = AppRouter.shared
    @State private var deepLinkDigest: ChatDigest?

    var body: some View {
        ZStack {
            ChatPalette.listBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                groupSection
                content
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.runPolling() }
        .onAppear {
            model.reloadReadState()
            handleChatDeepLinkIfNeeded()
        }
        .onChange(of: router.chatOpenRequest?.id, initial: true) { _, _ in
            handleChatDeepLinkIfNeeded()
        }
        .onChange(of: model.digests, initial: true) { _, _ in
            handleChatDeepLinkIfNeeded()
        }
        .onChange(of: model.hasFetchedOnce, initial: true) { _, _ in
            handleChatDeepLinkIfNeeded()
        }
        .navigationDestination(item: $deepLinkDigest) { digest in
            if digest.charId == GroupChatService.groupId {
                GroupChatView()
            } else {
                ChatRoomView(digest: digest)
            }
        }
        .sheet(item: $meetSheetDigest, onDismiss: {
            if let pending = pendingMeetLaunch {
                pendingMeetLaunch = nil
                meetRoute = pending
            }
        }) { digest in
            MeetEntrySheet(digest: digest) { scene, note in
                pendingMeetLaunch = MeetLaunchRoute(digest: digest, scene: scene, note: note)
                meetSheetDigest = nil
            }
        }
        .navigationDestination(item: $meetRoute) { route in
            MeetRoomView(digest: route.digest, initialScene: route.scene, initialNote: route.note)
        }
    }

    /// S5 deep_link 直达聊天室：等 digest 列表就绪后消费 pending 请求；
    /// 离线/首次加载失败时用本地角色表构造兜底 digest(聊天室仍可秒显缓存)。
    /// 拉取失败且未知角色时不消费请求，保留待下次刷新成功再判断，避免静默丢深链。
    private func handleChatDeepLinkIfNeeded() {
        guard let request = router.chatOpenRequest else { return }
        // S17:群聊通知深链 dreamlanding://chat?char_id=group 直推群房间(不参与私聊 digest 匹配)
        if request.charId == GroupChatService.groupId {
            router.consumeChatOpenRequest(request.id)
            deepLinkDigest = ChatDigest(
                charId: request.charId,
                name: "相亲相爱一家人",
                avatar: "",
                lastSeq: 0
            )
            return
        }
        if let digest = model.digests.first(where: { $0.charId == request.charId }) {
            router.consumeChatOpenRequest(request.id)
            deepLinkDigest = digest
            return
        }
        guard model.hasFetchedOnce, !model.isInitialLoading else { return }
        if ChatCast.names[request.charId] != nil {
            router.consumeChatOpenRequest(request.id)
            deepLinkDigest = ChatDigest(
                charId: request.charId,
                name: ChatCast.name(for: request.charId),
                avatar: "",
                lastSeq: 0
            )
            return
        }
        // 未知角色：若本次加载成功(非离线失败)仍查无此角色则视为无效请求并消费；
        // 若加载失败则保留，待后续刷新成功后再决定
        if !model.loadFailed {
            router.consumeChatOpenRequest(request.id)
        }
    }

    /// S16: 置顶群聊卡片(固定 section；不参与既有私聊角色行逻辑；未读/通知聚合留 S17)。
    private var groupSection: some View {
        GroupChatCardSection()
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .background(ChatPalette.listBackground)
    }

    private var header: some View {
        ZStack {
            Text("聊天")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(ChatPalette.primaryText)

            HStack {
                if showsBack {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.bold))
                            Text("返回")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(DreamTheme.cardBackground)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(DreamTheme.inkBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 64, height: 1)
                }
                Spacer()
                Color.clear.frame(width: 64, height: 1)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(ChatPalette.headerBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ChatPalette.divider)
                .frame(height: 0.5)
        }
    }

    @ViewBuilder
    private var content: some View {
        if model.isInitialLoading && model.digests.isEmpty {
            loadingState
        } else if model.loadFailed && model.digests.isEmpty {
            failedState
        } else if model.digests.isEmpty {
            emptyState
        } else {
            listContent
        }
    }

    private var loadingState: some View {
        VStack(spacing: 10) {
            ProgressView()
            Text("加载会话…")
                .font(.footnote)
                .foregroundStyle(ChatPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ChatPalette.listBackground)
    }

    private var failedState: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(ChatPalette.secondaryText)
            Text("会话列表加载失败")
                .font(.subheadline)
                .foregroundStyle(ChatPalette.secondaryText)
            Button {
                Task { await model.refresh(force: true) }
            } label: {
                Text("重试")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
                    .background(ChatPalette.accentGreen)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ChatPalette.listBackground)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 30, weight: .regular))
                .foregroundStyle(ChatPalette.secondaryText)
            Text("还没有会话")
                .font(.footnote)
                .foregroundStyle(ChatPalette.secondaryText)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ChatPalette.listBackground)
    }

    private var listContent: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(model.digests) { digest in
                    HStack(spacing: 0) {
                        NavigationLink {
                            ChatRoomView(digest: digest)
                        } label: {
                            ChatDigestRow(digest: digest, unread: model.unreadCount(for: digest))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("chat-row-\(digest.charId)")

                        MeetRowEntryButton(digest: digest) {
                            meetSheetDigest = digest
                        }
                        .padding(.trailing, 10)
                    }
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(ChatPalette.divider)
                            .frame(height: 0.5)
                            .padding(.leading, 72)
                    }
                }
            }
            .background(ChatPalette.listRow)
        }
        .background(ChatPalette.listRow)
        .refreshable { await model.refresh(force: true) }
    }
}

private struct ChatDigestRow: View {
    let digest: ChatDigest
    let unread: Int

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ChatAvatar(avatarPath: digest.avatar, name: digest.displayName, charId: digest.charId, size: 48)

            VStack(alignment: .leading, spacing: 4) {
                Text(digest.displayName)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(ChatPalette.primaryText)
                    .lineLimit(1)
                Text(previewText)
                    .font(.system(size: 13))
                    .foregroundStyle(digest.typing ? ChatPalette.typingBlue : ChatPalette.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                Text(ChatTime.relativeListTime(from: digest.lastTs))
                    .font(.system(size: 11))
                    .foregroundStyle(ChatPalette.timeText)
                    .lineLimit(1)

                if unread > 0 {
                    Text(unread > 99 ? "99+" : "\(unread)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(ChatPalette.badgeRed)
                        .clipShape(Capsule())
                        .accessibilityLabel("\(unread) 条未读")
                } else {
                    Color.clear.frame(width: 0, height: 0)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .background(ChatPalette.listRow)
    }

    private var previewText: String {
        if digest.typing { return "对方正在输入…" }
        let trimmed = digest.preview.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "开始聊天" : trimmed
    }
}

// MARK: - 聊天室 ViewModel

struct PendingImage: Identifiable {
    let id: UUID
    let seq: Int
    let mediaPath: String
    let thumbnail: UIImage?
}

@MainActor
final class ChatRoomViewModel: ObservableObject {
    struct PrependAnchor: Equatable {
        let id: UUID
        let seq: Int
    }

    let digest: ChatDigest
    var charId: String { digest.charId }

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var errorBySeq: [Int: String] = [:]
    @Published private(set) var staggerSeqs: Set<Int> = []
    @Published private(set) var isTyping = false
    @Published private(set) var isInitialLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var isLoadingEarlier = false
    @Published private(set) var hasMoreHistory = false
    @Published private(set) var isSending = false
    @Published private(set) var pendingImages: [PendingImage] = []
    @Published private(set) var isUploading = false
    @Published private(set) var toast: String?
    @Published private(set) var restoreDraft: String?
    @Published private(set) var prependAnchor: PrependAnchor?
    /// 进页先用本地缓存秒显、后台拉云端最新窗口期间为 true(UI 标记“同步中”)
    @Published private(set) var isSyncing = false

    private var renderedSeqs = Set<Int>()
    private var sinceSeq = 0
    private var hasLoadedOnce = false
    private var optimisticCounter = -1
    private var retryingSeqs = Set<Int>()
    private var retryGuardPollID: [Int: Int] = [:]
    private var pollRequestCounter = 0
    private var toastToken = 0
    private var modeReconcileTask: Task<Void, Never>?
    private var modeReconcileToken = UUID()
    private var hasReconciledMode = false
    private var hadCacheOnEntry = false
    private var freshSeqsThisSession = Set<Int>()

    private static let pageSize = 50
    private static let latestWindowLimit = CacheStore.chatWindowLimit

    init(digest: ChatDigest) {
        self.digest = digest
        // 进页先秒显本地缓存(最多 30 条)，由 runLoop 后台再拉云端窗口替换
        let cached = CacheStore.loadChatMessages(charId: digest.charId)
        if !cached.isEmpty {
            let visible = ChatDeleteStore.filtering(
                cached,
                deletedSeqs: ChatDeleteStore.deletedSeqs(for: digest.charId)
            )
            messages = visible
            renderedSeqs = Set(visible.map(\.seq))
            // 水位保留原始缓存最大 seq：被本地隐藏的最新行不重复拉取，只在展示层剔除
            sinceSeq = cached.last?.seq ?? 0
            errorBySeq = Self.errors(in: visible)
            // 缓存满了 30 条说明可能还有更早消息；云端刷新失败后仍可上滑在线翻旧(不入缓存)
            hasMoreHistory = cached.count >= Self.latestWindowLimit
            isSyncing = true
            hadCacheOnEntry = true
        }
    }

    private static func errors(in messages: [ChatMessage], excluding: Set<Int> = []) -> [Int: String] {
        var errors: [Int: String] = [:]
        for message in messages where !excluding.contains(message.seq) {
            if let raw = message.meta?.error {
                errors[message.seq] = ChatDisplayError.message(from: raw)
            }
        }
        return errors
    }

    // MARK: 进入准备 + 快档轮询(统一调度器 2.5s；后台暂停；页面消失注销)

    func runLoop() async {
        if !hasLoadedOnce {
            hasLoadedOnce = true
            // 点进聊天室即清红角标 + 撤销该角色未读本地通知
            ChatReadStore.markRead(charId: charId, seq: digest.lastSeq)
            ChatUnreadNotifier.clear(charId: charId)
        }
        // 对齐 web openChat：服务端若残留 meet(上次退出失败/被杀/响应丢失)，进聊天室先静默切回 chat
        isInitialLoading = true
        await ensureModeReconciled()
        guard !Task.isCancelled else {
            isInitialLoading = false
            return
        }
        await loadLatestHistory()
        guard !Task.isCancelled, !loadFailed else { return }

        // 快档 job：进入立即 poll 一次，之后由统一调度器按 2.5s 节拍触发
        await SyncScheduler.shared.runPeriodicJob(tier: .fast, module: .chatRoom(charId)) { [weak self] in
            await self?.pollOnce()
        }
    }

    func resetForRetry() {
        loadFailed = false
    }

    func cancelModeReconcile() {
        modeReconcileToken = UUID()
        modeReconcileTask?.cancel()
        modeReconcileTask = nil
    }

    // MARK: 聊天模式对账(只读 GET + 必要时 quiet chat 纠偏)

    private func ensureModeReconciled() async {
        if hasReconciledMode { return }
        if let task = modeReconcileTask {
            await task.value
            return
        }
        let token = UUID()
        let task = Task { [weak self] in
            guard let self else { return }
            await self.reconcileMeetModeIfNeeded()
            if self.modeReconcileToken == token {
                self.modeReconcileTask = nil
            }
        }
        modeReconcileToken = token
        modeReconcileTask = task
        await task.value
    }

    /// 发送/重试等写操作前：若首次对账网络失败，再补试一次再放行写请求。
    private func ensureModeReconciledForWrite() async {
        await ensureModeReconciled()
        if !hasReconciledMode {
            await ensureModeReconciled()
        }
    }

    private func reconcileMeetModeIfNeeded() async {
        if Task.isCancelled { return }
        let pending = MeetPendingExitStore.isPending(charId: charId)
        var serverMayBeMeet = pending || digest.mode == "meet"
        var resolved = false
        if let live = try? await ChatService.fetchMode(charId: charId), let mode = live.mode {
            serverMayBeMeet = (mode == "meet") || pending
            resolved = true
        }
        if Task.isCancelled { return }
        if !resolved && !serverMayBeMeet {
            // 无法只读对账且列表快照非 meet：不阻塞聊天；发消息/重试前会再验一次
            return
        }
        guard serverMayBeMeet else {
            hasReconciledMode = true
            return
        }
        do {
            let response = try await ChatService.setMode(charId: charId, mode: "chat", scene: "", note: "", quiet: true)
            if Task.isCancelled { return }
            if response.ok == true, response.mode == "chat" {
                MeetPendingExitStore.clear(charId: charId)
                hasReconciledMode = true
            } else {
                // 2xx 但响应不完整/非 chat：不清 pending，留待下次重试
                MeetPendingExitStore.markPending(charId: charId)
                hasReconciledMode = false
            }
        } catch {
            if Task.isCancelled { return }
            // 纠偏失败：保留 pending 标记，下次进入聊天室/发送/重试时再试
            MeetPendingExitStore.markPending(charId: charId)
            hasReconciledMode = false
        }
    }

    // MARK: 历史(首次 50 条)

    private func loadLatestHistory() async {
        loadFailed = false
        isInitialLoading = true
        defer {
            isInitialLoading = false
            isSyncing = false
        }

        do {
            let fetched = try await ChatService.fetchHistory(
                charId: charId,
                beforeSeq: nil,
                limit: Self.latestWindowLimit
            )
            guard !Task.isCancelled else { return }
            let deleted = ChatDeleteStore.deletedSeqs(for: charId)
            let cloudVisible = fetched
                .filter { $0.isVisibleInChat && !deleted.contains($0.seq) }
                .sorted { $0.seq < $1.seq }
            let cloudMaxSeq = max(fetched.map(\.seq).max() ?? 0, cloudVisible.map(\.seq).max() ?? 0)

            // 云端最新窗口为准；只保留本地乐观 pending 与拉取期间本次会话新到的行(防先显后刷覆盖竞态)
            var bySeq: [Int: ChatMessage] = [:]
            for message in cloudVisible where message.seq > 0 {
                bySeq[message.seq] = message
            }
            for message in messages
            where message.seq > 0
                && freshSeqsThisSession.contains(message.seq)
                && bySeq[message.seq] == nil
                && !deleted.contains(message.seq) {
                bySeq[message.seq] = message
            }
            let merged = Array(bySeq.values.sorted { $0.seq < $1.seq }.suffix(Self.latestWindowLimit))
            let pending = messages.filter { $0.seq <= 0 }

            messages = merged + pending
            renderedSeqs = Set(merged.map(\.seq))
            sinceSeq = max(sinceSeq, cloudMaxSeq)
            errorBySeq = Self.errors(in: merged, excluding: retryingSeqs)
            hasMoreHistory = fetched.count >= Self.latestWindowLimit && !merged.isEmpty
            isTyping = false
            staggerSeqs = []

            CacheStore.saveChatMessages(merged, charId: charId)

            if let lastVisible = merged.last?.seq {
                ChatReadStore.markRead(charId: charId, seq: lastVisible)
            }
        } catch {
            if messages.filter({ $0.seq > 0 }).isEmpty {
                loadFailed = true
            } else if !hadCacheOnEntry {
                showToast("加载聊天记录失败")
            }
        }
    }

    // MARK: 上滑加载更早(before_seq 游标分页，返回后由 View 保持视口)

    func requestLoadEarlier() {
        guard hasLoadedOnce, !isInitialLoading, !loadFailed,
              hasMoreHistory, !isLoadingEarlier else { return }
        guard let firstServer = messages.first(where: { $0.seq > 0 })?.seq, firstServer > 1 else {
            hasMoreHistory = false
            return
        }
        isLoadingEarlier = true
        let before = firstServer
        Task { [weak self] in
            await self?.loadEarlier(before: before)
        }
    }

    private func loadEarlier(before: Int) async {
        defer { isLoadingEarlier = false }
        do {
            let fetched = try await ChatService.fetchHistory(charId: charId, beforeSeq: before, limit: Self.pageSize)
            let deleted = ChatDeleteStore.deletedSeqs(for: charId)
            let visible = fetched
                .filter { $0.isVisibleInChat && !deleted.contains($0.seq) && !renderedSeqs.contains($0.seq) }
                .sorted { $0.seq < $1.seq }

            if fetched.count < Self.pageSize || visible.isEmpty {
                hasMoreHistory = false
            }
            if !visible.isEmpty {
                for message in visible {
                    renderedSeqs.insert(message.seq)
                    if let raw = message.meta?.error {
                        errorBySeq[message.seq] = ChatDisplayError.message(from: raw)
                    }
                }
                messages.insert(contentsOf: visible, at: 0)
                sortMessages()
                prependAnchor = PrependAnchor(id: UUID(), seq: before)
            }
        } catch {
            showToast("加载更早消息失败")
        }
    }

    // MARK: 增量轮询

    private func pollOnce() async {
        guard !Task.isCancelled else { return }
        pollRequestCounter += 1
        let requestID = pollRequestCounter
        let since = sinceSeq
        do {
            let response = try await ChatService.poll(charId: charId, since: since, full: false)
            guard !Task.isCancelled else { return }
            applyPoll(response, requestID: requestID)
        } catch {
            // 网络抖动静默，下一轮再试
        }
    }

    private func applyPoll(_ response: ChatPollResponse, requestID: Int) {
        if !response.typing {
            // 仅清除“POST /retry 已受理之后才发起的 poll”确认结束的 seq，避免旧 poll 闪回旧错误
            for seq in Array(retryingSeqs) {
                if let guardID = retryGuardPollID[seq], requestID > guardID {
                    retryingSeqs.remove(seq)
                    retryGuardPollID.removeValue(forKey: seq)
                }
            }
        }

        var errors: [Int: String] = [:]
        for entry in response.errSeqs where !retryingSeqs.contains(entry.seq) {
            errors[entry.seq] = ChatDisplayError.message(from: entry.error)
        }
        errorBySeq = errors

        let deleted = ChatDeleteStore.deletedSeqs(for: charId)
        let visible = response.msgs
            .filter { $0.isVisibleInChat && !deleted.contains($0.seq) }
            .sorted { $0.seq < $1.seq }
        let fresh = visible.filter { !renderedSeqs.contains($0.seq) }
        if !fresh.isEmpty {
            for message in fresh {
                renderedSeqs.insert(message.seq)
                freshSeqsThisSession.insert(message.seq)
                messages.append(message)
            }
            sortMessages()
            CacheStore.saveChatMessages(messages, charId: charId)
            staggerSeqs = Set(fresh.map(\.seq))
            if let maxSeq = fresh.map(\.seq).max() {
                ChatReadStore.markRead(charId: charId, seq: maxSeq)
            }
        } else {
            staggerSeqs = []
        }

        if let lastRaw = response.msgs.map(\.seq).max() {
            sinceSeq = max(sinceSeq, lastRaw)
        }
        if isTyping != response.typing {
            isTyping = response.typing
        }
    }

    // MARK: 发图(上传 / 预览托盘 / 撤回)

    /// 选图后：读取原图 → GIF 直传，其余降采样 JPEG → 上传 → 进托盘并立即 poll 取回服务端 image_in 行。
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
            let uploaded = try await ChatService.uploadImage(
                charId: charId,
                data: uploadData,
                fileExtension: fileExtension
            )
            guard pendingImages.count < 3 else {
                // 并发上传满载：撤回多出的孤儿图，保持上限 3
                _ = try? await ChatService.deleteAttachment(charId: charId, seq: uploaded.seq)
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

    /// 托盘移除：本地立即移除，后台 att_del 撤回未挂载图片；失败仅 toast。
    func removePending(_ id: UUID) {
        guard let index = pendingImages.firstIndex(where: { $0.id == id }) else { return }
        let removed = pendingImages.remove(at: index)
        let char = charId
        Task { [weak self] in
            do {
                _ = try await ChatService.deleteAttachment(charId: char, seq: removed.seq)
            } catch {
                self?.showToast("撤回图片失败：\(error.localizedDescription)")
            }
        }
    }

    /// 离开聊天室且托盘仍有未发送图片时，逐个 att_del 撤回孤儿图。
    func withdrawOrphanImages() {
        let seqs = pendingImages.map(\.seq)
        guard !seqs.isEmpty else { return }
        pendingImages.removeAll()
        Self.deleteOrphanImages(charId: charId, seqs: seqs)
    }

    private nonisolated static func deleteOrphanImages(charId: String, seqs: [Int]) {
        guard !seqs.isEmpty else { return }
        Task {
            for seq in seqs {
                _ = try? await ChatService.deleteAttachment(charId: charId, seq: seq)
            }
        }
    }

    isolated deinit {
        let char = digest.charId
        let seqs = pendingImages.map(\.seq)
        Self.deleteOrphanImages(charId: char, seqs: seqs)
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

    // MARK: 发送(乐观 UI)

    func send(text raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageSeqs = pendingImages.map(\.seq)
        guard !text.isEmpty || !imageSeqs.isEmpty, !isSending else { return }
        isSending = true

        var optimisticSeq: Int?
        if !text.isEmpty {
            let seq = optimisticCounter
            optimisticCounter -= 1
            optimisticSeq = seq
            let optimistic = ChatMessage(
                seq: seq,
                charId: charId,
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
        defer { isSending = false }
        guard !text.isEmpty || !imageSeqs.isEmpty else { return }
        await ensureModeReconciledForWrite()
        do {
            let response = try await ChatService.sendMessage(charId: charId, text: text, imageSeqs: imageSeqs)
            if response.isNew == true {
                // `/new` 服务端只落系统提示行(无 user 行)：撤掉本地乐观气泡，立即 poll 取真行
                if let optimisticSeq {
                    messages.removeAll { $0.seq == optimisticSeq }
                }
                pendingImages.removeAll()
                await pollOnce()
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
            freshSeqsThisSession.insert(realSeq)

            if let optimisticSeq {
                if renderedSeqs.contains(realSeq) {
                    // 并发 poll 已先带回该行(服务端权威行已在列表)
                    messages.removeAll { $0.seq == optimisticSeq }
                } else if let index = messages.firstIndex(where: { $0.seq == optimisticSeq }) {
                    let serverTs = response.ts ?? Date().timeIntervalSince1970
                    messages[index] = messages[index].rebinding(seq: realSeq, ts: serverTs)
                    renderedSeqs.insert(realSeq)
                    sortMessages()
                }
            }

            sinceSeq = max(sinceSeq, realSeq)
            ChatReadStore.markRead(charId: charId, seq: realSeq)
            errorBySeq.removeValue(forKey: realSeq)
            CacheStore.saveChatMessages(messages, charId: charId)
            await pollOnce()
        } catch {
            if let optimisticSeq {
                messages.removeAll { $0.seq == optimisticSeq }
            }
            // 失败时保留 pendingImages，用户可重试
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
        ChatDeleteStore.add(charId: charId, seq: seq)
        messages.removeAll { $0.seq == seq }
        renderedSeqs.remove(seq)
        freshSeqsThisSession.remove(seq)
        errorBySeq.removeValue(forKey: seq)
        retryingSeqs.remove(seq)
        retryGuardPollID.removeValue(forKey: seq)
        staggerSeqs.remove(seq)
        CacheStore.saveChatMessages(messages, charId: charId)
    }

    // MARK: 失败重试(点击红 ⚠️)

    func retry(seq: Int) {
        guard seq > 0, !retryingSeqs.contains(seq) else { return }
        let previousError = errorBySeq[seq]
        retryingSeqs.insert(seq)
        errorBySeq.removeValue(forKey: seq)

        Task { [weak self] in
            guard let self else { return }
            await self.ensureModeReconciledForWrite()
            do {
                _ = try await ChatService.retry(charId: self.charId, seq: seq)
                // 记录受理时刻的 poll 序号：早于此刻发起(或同序号在途)的旧 poll 不参与清除
                self.retryGuardPollID[seq] = self.pollRequestCounter
                self.showToast("已重新发送，等待回复")
                await self.pollOnce()
            } catch {
                self.retryingSeqs.remove(seq)
                self.retryGuardPollID.removeValue(forKey: seq)
                if let previousError {
                    self.errorBySeq[seq] = previousError
                }
                self.showToast("重试失败：\(error.localizedDescription)")
                await self.pollOnce()
            }
        }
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

// MARK: - 聊天室页

private struct ChatScrollMetrics: Equatable {
    var offset: CGFloat = 0
    var contentHeight: CGFloat = 0
}

private struct ChatScrollMetricsKey: PreferenceKey {
    static var defaultValue = ChatScrollMetrics()
    static func reduce(value: inout ChatScrollMetrics, nextValue: () -> ChatScrollMetrics) {
        value = nextValue()
    }
}

private struct ChatLightboxItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ChatRoomView: View {
    let digest: ChatDigest
    @StateObject private var vm: ChatRoomViewModel
    @StateObject private var audio = ChatAudioController()
    @ObservedObject private var bgStore = ChatBackgroundStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var inputText = ""
    @State private var pickedItem: PhotosPickerItem?
    @State private var lightbox: ChatLightboxItem?
    @State private var deleteTarget: ChatMessage?
    @State private var deleteFeedback = 0
    @State private var runToken = 0
    @State private var didScrollDownFromTop = false
    @State private var isNearBottom = true
    @State private var didInitialScroll = false
    @State private var lastContentHeight: CGFloat = 0
    @State private var lastContentOffset: CGFloat = 0
    @FocusState private var inputFocused: Bool

    private let bottomAnchorID = "chat-room-bottom-anchor"

    init(digest: ChatDigest) {
        self.digest = digest
        _vm = StateObject(wrappedValue: ChatRoomViewModel(digest: digest))
    }

    var body: some View {
        ZStack {
            ChatBackgroundBackdropView(charId: digest.charId, store: bgStore, dimsImage: true) {
                ChatPalette.chatBackground
            }
            VStack(spacing: 0) {
                header
                messageArea
                pendingTray
                inputBar
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: digest.charId) { await bgStore.prepare(charId: digest.charId) }
        .task(id: runToken) { await vm.runLoop() }
        .onDisappear {
            vm.cancelModeReconcile()
            audio.stop()
        }
        .onChange(of: vm.restoreDraft) { _, draft in
            guard let draft else { return }
            if inputText.isEmpty {
                inputText = draft
            } else if !inputText.contains(draft) {
                // 发送等待期间用户又输入了新内容：合并保留，避免失败草稿被静默丢弃
                inputText = inputText + "\n" + draft
            }
            DispatchQueue.main.async {
                vm.consumeRestoreDraft()
            }
        }
        .fullScreenCover(item: $lightbox) { item in
            ChatImageLightboxView(item: item)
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
                    .background(ChatPalette.toastBackground)
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 3)
                    .padding(.top, 10)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.toast)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("完成") { inputFocused = false }
                    .font(.subheadline.weight(.semibold))
                    .tint(ChatPalette.accentGreen)
            }
        }
    }

    // MARK: 顶栏

    private var header: some View {
        ZStack {
            HStack(spacing: 8) {
                ChatAvatar(
                    avatarPath: digest.avatar,
                    name: digest.displayName,
                    charId: digest.charId,
                    size: 32
                )
                Text(digest.displayName)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(ChatPalette.primaryText)
                    .lineLimit(1)
            }
            .padding(.horizontal, 84)

            HStack {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                        Text("返回")
                            .font(.system(size: 16, weight: .regular))
                    }
                    .foregroundStyle(ChatPalette.primaryText)
                    .padding(.vertical, 8)
                    .padding(.trailing, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chat-back")

                Spacer()
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 6)
        .background(ChatPalette.headerBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(ChatPalette.divider)
                .frame(height: 0.5)
        }
    }

    // MARK: 消息流

    private var messageArea: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ZStack {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if vm.isLoadingEarlier {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("加载更早消息…")
                                        .font(.system(size: 11))
                                        .foregroundStyle(ChatPalette.secondaryText)
                                }
                                .padding(.vertical, 8)
                            }

                            ForEach(Array(vm.messages.enumerated()), id: \.element.id) { index, message in
                                VStack(spacing: 0) {
                                    if showsTimePill(at: index) {
                                        ChatTimePill(text: ChatTime.messageTime(from: message.ts))
                                    }

                                    ChatMessageRow(
                                        message: message,
                                        digest: digest,
                                        maxBubbleWidth: maxBubbleWidth(for: geometry.size.width),
                                        audio: audio,
                                        isStaggered: vm.staggerSeqs.contains(message.seq),
                                        onTapImage: { url in
                                            lightbox = ChatLightboxItem(url: url)
                                        },
                                        onPlayVoice: { target in
                                            toggleVoice(target)
                                        },
                                        onBubbleReveal: {
                                            if isNearBottom {
                                                scrollToBottom(proxy: proxy, animated: true)
                                            }
                                        },
                                        onRequestDelete: { target in
                                            deleteTarget = target
                                        }
                                    )
                                    .id(message.id)

                                    if message.seq > 0, let error = vm.errorBySeq[message.seq] {
                                        ChatErrorPill(error: error) {
                                            vm.retry(seq: message.seq)
                                        }
                                    }
                                }
                            }

                            if vm.isTyping {
                                ChatTypingRow(digest: digest)
                            }

                            Color.clear
                                .frame(height: 1)
                                .id(bottomAnchorID)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                        .background(
                            GeometryReader { contentGeometry in
                                Color.clear.preference(
                                    key: ChatScrollMetricsKey.self,
                                    value: ChatScrollMetrics(
                                        offset: contentGeometry.frame(in: .named("chat-scroll")).minY,
                                        contentHeight: contentGeometry.size.height
                                    )
                                )
                            }
                        )
                    }
                    .coordinateSpace(name: "chat-scroll")
                    .scrollDismissesKeyboard(.interactively)
                    .onPreferenceChange(ChatScrollMetricsKey.self) { metrics in
                        handleScrollMetrics(metrics, viewportHeight: geometry.size.height)
                    }
                    // initial:true 覆盖“进页已带本地缓存”的首屏(此前无缓存时靠异步加载触发)
                    .onChange(of: vm.messages.last?.seq, initial: true) { _, _ in
                        guard let last = vm.messages.last else { return }
                        if !didInitialScroll {
                            didInitialScroll = true
                            scrollToBottom(proxy: proxy, animated: false)
                        } else if last.isUser || isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: vm.isTyping) { _, typing in
                        if typing && isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: vm.prependAnchor) { _, anchor in
                        guard let anchor else { return }
                        DispatchQueue.main.async {
                            proxy.scrollTo(anchor.seq, anchor: .top)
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
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(ChatPalette.secondaryText)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(ChatPalette.listRow.opacity(0.94))
                        .clipShape(Capsule())
                        .overlay(
                            Capsule().stroke(ChatPalette.divider, lineWidth: 0.5)
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("chat-sync-indicator")
                        .accessibilityLabel("同步中")
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded { inputFocused = false }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var hasCustomChatBackground: Bool {
        if case .plain = bgStore.render(for: digest.charId) { return false }
        return true
    }

    private var stateSecondaryText: Color {
        ChatPalette.primaryText.opacity(0.72)
    }

    @ViewBuilder
    private var chatStateBackground: some View {
        if hasCustomChatBackground {
            Color.clear
        } else {
            ChatPalette.chatBackground
        }
    }

    @ViewBuilder
    private func stateCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let card = content()
        if hasCustomChatBackground {
            card
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .background(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(ChatPalette.listRow.opacity(0.94))
                        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 5)
                )
        } else {
            card
        }
    }

    @ViewBuilder
    private var stateOverlay: some View {
        if vm.isInitialLoading && vm.messages.isEmpty {
            stateCard {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("加载聊天记录…")
                        .font(.footnote)
                        .foregroundStyle(stateSecondaryText)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(chatStateBackground)
        } else if vm.loadFailed && vm.messages.isEmpty {
            stateCard {
                VStack(spacing: 12) {
                    Image(systemName: "wifi.exclamationmark")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(stateSecondaryText)
                    Text("聊天记录加载失败")
                        .font(.subheadline)
                        .foregroundStyle(stateSecondaryText)
                    Button {
                        vm.resetForRetry()
                        runToken += 1
                    } label: {
                        Text("重试")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .background(ChatPalette.stateActionGreen)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(chatStateBackground)
        } else if vm.messages.isEmpty && !vm.isTyping {
            stateCard {
                VStack(spacing: 8) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 30, weight: .regular))
                        .foregroundStyle(stateSecondaryText)
                    Text("还没有聊天记录")
                        .font(.subheadline)
                        .foregroundStyle(stateSecondaryText)
                    Text("发一句话开始吧")
                        .font(.caption)
                        .foregroundStyle(stateSecondaryText)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(chatStateBackground)
        }
    }

    private func maxBubbleWidth(for width: CGFloat) -> CGFloat {
        let contentWidth = max(180, width - 24)
        let available = max(120, contentWidth - 46) // 扣掉头像 38 + 间距 8
        return min(300, contentWidth * 0.70, available)
    }

    private func showsTimePill(at index: Int) -> Bool {
        guard vm.messages.indices.contains(index) else { return false }
        let message = vm.messages[index]
        if index == 0 { return message.ts > 0 }
        return message.ts - vm.messages[index - 1].ts > 300
    }

    private func handleScrollMetrics(_ metrics: ChatScrollMetrics, viewportHeight: CGFloat) {
        let heightChanged = abs(metrics.contentHeight - lastContentHeight) > 0.5
        let offsetChanged = abs(metrics.offset - lastContentOffset) > 0.5
        lastContentHeight = metrics.contentHeight
        lastContentOffset = metrics.offset

        let distanceFromBottom = metrics.contentHeight + metrics.offset - viewportHeight
        let nearBottom = distanceFromBottom < 80
        // 新消息/切泡只增内容高度、不改滚动偏移：原本在底部时保持“在底部”，交给自动滚动
        if !(heightChanged && !offsetChanged && isNearBottom) {
            if isNearBottom != nearBottom {
                isNearBottom = nearBottom
            }
        }
        if metrics.offset < -100 {
            didScrollDownFromTop = true
        }
        guard didScrollDownFromTop,
              metrics.offset > -80,
              metrics.contentHeight > viewportHeight + 120,
              vm.hasMoreHistory,
              !vm.isLoadingEarlier,
              !vm.isInitialLoading,
              !vm.loadFailed else { return }
        didScrollDownFromTop = false
        vm.requestLoadEarlier()
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        isNearBottom = true
        DispatchQueue.main.async {
            if animated {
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

    // MARK: 输入栏

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var sendDisabled: Bool {
        (trimmedInput.isEmpty && vm.pendingImages.isEmpty) || vm.isSending || vm.isUploading
    }

    @ViewBuilder
    private var pendingTray: some View {
        if !vm.pendingImages.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(vm.pendingImages) { pending in
                        ZStack(alignment: .topTrailing) {
                            Group {
                                if let thumbnail = pending.thumbnail {
                                    Image(uiImage: thumbnail)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    ZStack {
                                        ChatPalette.imagePlaceholder
                                        Image(systemName: "photo")
                                            .font(.system(size: 18))
                                            .foregroundStyle(ChatPalette.secondaryText)
                                    }
                                }
                            }
                            .frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                            Button {
                                vm.removePending(pending.id)
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.55))
                                        .frame(width: 18, height: 18)
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(Color.white)
                                }
                            }
                            .buttonStyle(.plain)
                            .offset(x: 5, y: -5)
                            .accessibilityIdentifier("chat-pending-remove-\(pending.seq)")
                            .accessibilityLabel("移除图片")
                        }
                        .padding(.top, 5)
                        .padding(.trailing, 5)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
            }
            .background(ChatPalette.barBackground)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .fill(ChatPalette.divider)
                    .frame(height: 0.5)
            }
            .accessibilityIdentifier("chat-pending-tray")
        }
    }

    private var inputBar: some View {
        let uploading = vm.isUploading
        return HStack(alignment: .bottom, spacing: 8) {
            PhotosPicker(selection: $pickedItem, matching: .images) {
                if uploading {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 28, height: 28)
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 20))
                        .foregroundStyle(ChatPalette.secondaryText)
                        .frame(width: 28, height: 28)
                }
            }
            .buttonStyle(.plain)
            .disabled(uploading)
            .onChange(of: pickedItem) { _, newItem in
                guard let newItem else { return }
                Task { @MainActor in
                    await vm.handlePicked(item: newItem)
                    pickedItem = nil
                }
            }
            .accessibilityIdentifier("chat-photo")
            .accessibilityLabel("发送图片")

            TextField("发消息…", text: $inputText, axis: .vertical)
                .font(.system(size: 15.5))
                .foregroundStyle(ChatPalette.primaryText)
                .lineLimit(1...4)
                .textFieldStyle(.plain)
                .focused($inputFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(ChatPalette.inputBackground)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(ChatPalette.divider, lineWidth: 0.5)
                )
                .accessibilityIdentifier("chat-input")

            Button {
                sendCurrentInput()
            } label: {
                Text("发送")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(sendDisabled ? ChatPalette.accentGreen.opacity(0.45) : ChatPalette.accentGreen)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(sendDisabled)
            .accessibilityIdentifier("chat-send")
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(ChatPalette.barBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(ChatPalette.divider)
                .frame(height: 0.5)
        }
    }

    private func sendCurrentInput() {
        let text = trimmedInput
        guard (!text.isEmpty || !vm.pendingImages.isEmpty), !vm.isSending, !vm.isUploading else { return }
        inputText = ""
        // 乐观 UI：文本非空时 ViewModel 同步追加本地用户消息，再异步 POST /api/msg（图片走 image_seqs）
        vm.send(text: text)
    }
}

// MARK: - 消息行与气泡

private struct ChatMessageRow: View {
    let message: ChatMessage
    let digest: ChatDigest
    let maxBubbleWidth: CGFloat
    let audio: ChatAudioController
    let isStaggered: Bool
    let onTapImage: (URL) -> Void
    let onPlayVoice: (ChatMessage) -> Void
    let onBubbleReveal: () -> Void
    let onRequestDelete: (ChatMessage) -> Void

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
            if message.isSystem {
                systemRow
            } else if message.isUser {
                userRow
            } else {
                assistantRow
            }
        }
        .padding(.vertical, 6)
    }

    private var systemRow: some View {
        HStack {
            Spacer(minLength: 30)
            Text(message.content)
                .font(.system(size: 12))
                .foregroundStyle(ChatPalette.systemPillText)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(ChatPalette.systemPillBg)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            Spacer(minLength: 30)
        }
        .padding(.vertical, 4)
    }

    private var userRow: some View {
        HStack(alignment: .top, spacing: 8) {
            userContent
                .contextMenu { deleteMenu }
            ChatAvatar(avatarPath: ChatService.userAvatarPath, name: "我", charId: nil, size: 38)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder
    private var userContent: some View {
        if message.isImage {
            imageContent
        } else if message.isVoice {
            voiceContent(isUser: true)
        } else {
            ChatTextBubble(
                text: message.content,
                isUser: true,
                isParen: false,
                maxWidth: maxBubbleWidth
            )
        }
    }

    private var assistantRow: some View {
        HStack(alignment: .top, spacing: 8) {
            ChatAvatar(avatarPath: digest.avatar, name: digest.displayName, charId: digest.charId, size: 38)
            assistantContent
                .contextMenu { deleteMenu }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var assistantContent: some View {
        if message.isImage {
            imageContent
        } else if message.isVoice {
            voiceContent(isUser: false)
        } else {
            ChatMessageBubbleGroup(
                parts: ChatBubbleSplitter.split(message.content),
                isUser: false,
                maxBubbleWidth: maxBubbleWidth,
                stagger: isStaggered,
                onReveal: onBubbleReveal
            )
        }
    }

    private var imageContent: some View {
        let url = ChatService.assetURL(for: message.mediaPath)
        return VStack(alignment: message.isUser ? .trailing : .leading, spacing: 3) {
            if let url {
                Button {
                    onTapImage(url)
                } label: {
                    AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                        if let image = phase.image {
                            image.resizable()
                                .scaledToFit()
                                .frame(maxWidth: 180, maxHeight: 240)
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        } else {
                            imagePlaceholder
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看图片")
            } else {
                imagePlaceholder
            }

            if let vision = message.meta?.vision, !vision.isEmpty {
                Text("👁 已识图")
                    .font(.system(size: 11))
                    .foregroundStyle(ChatPalette.secondaryText)
            }
        }
    }

    private var imagePlaceholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(ChatPalette.imagePlaceholder)
            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(ChatPalette.secondaryText)
        }
        .frame(width: 140, height: 140)
    }

    @ViewBuilder
    private func voiceContent(isUser: Bool) -> some View {
        if ChatService.assetURL(for: message.mediaPath) != nil {
            ChatVoiceBubble(
                message: message,
                isUser: isUser,
                audio: audio
            ) {
                onPlayVoice(message)
            }
        } else {
            ChatTextBubble(
                text: "[语音]",
                isUser: isUser,
                isParen: false,
                maxWidth: maxBubbleWidth
            )
        }
    }
}

private struct ChatTextBubble: View {
    let text: String
    let isUser: Bool
    let isParen: Bool
    let maxWidth: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: isParen ? 13.5 : 15.5))
            .italic(isParen)
            .foregroundStyle(isParen ? ChatPalette.parenText : (isUser ? ChatPalette.bubbleUserText : ChatPalette.bubbleCharText))
            .lineSpacing(isParen ? 6 : 4)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            .padding(.vertical, isParen ? 8 : 9)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .shadow(color: Color.black.opacity(isParen ? 0 : 0.04), radius: 1, x: 0, y: 1)
            .frame(maxWidth: maxWidth, alignment: isUser ? .trailing : .leading)
    }

    private var background: Color {
        if isParen { return ChatPalette.parenBubble }
        return isUser ? ChatPalette.bubbleUser : ChatPalette.bubbleChar
    }
}

/// 角色消息切泡组：按 300ms 逐泡弹出(历史消息 stagger=false 直接全显)。
private struct ChatMessageBubbleGroup: View {
    let parts: [ChatBubbleSplitter.Segment]
    let isUser: Bool
    let maxBubbleWidth: CGFloat
    let stagger: Bool
    let onReveal: () -> Void
    @State private var revealed: Int

    init(parts: [ChatBubbleSplitter.Segment], isUser: Bool, maxBubbleWidth: CGFloat,
         stagger: Bool, onReveal: @escaping () -> Void) {
        self.parts = parts
        self.isUser = isUser
        self.maxBubbleWidth = maxBubbleWidth
        self.stagger = stagger
        self.onReveal = onReveal
        _revealed = State(initialValue: stagger ? 0 : parts.count)
    }

    var body: some View {
        VStack(alignment: isUser ? .trailing : .leading, spacing: 8) {
            ForEach(Array(parts.prefix(revealed).enumerated()), id: \.offset) { _, part in
                ChatTextBubble(
                    text: part.text,
                    isUser: isUser,
                    isParen: part.paren,
                    maxWidth: maxBubbleWidth
                )
                .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .task {
            guard stagger, !parts.isEmpty else { return }
            if revealed == 0 {
                withAnimation(.easeOut(duration: 0.18)) {
                    revealed = 1
                }
                onReveal()
            }
            while revealed < parts.count {
                do {
                    try await Task.sleep(nanoseconds: 300_000_000)
                } catch {
                    return
                }
                if Task.isCancelled { return }
                withAnimation(.easeOut(duration: 0.18)) {
                    revealed = min(parts.count, revealed + 1)
                }
                onReveal()
            }
        }
    }
}

private struct ChatVoiceBubble: View {
    let message: ChatMessage
    let isUser: Bool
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
        HStack(spacing: 10) {
            Button(action: onToggle) {
                ZStack {
                    Circle()
                        .fill(buttonFill)
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(buttonIcon)
                }
                .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isPlaying ? "暂停语音" : "播放语音")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(trackColor)
                        .frame(height: 4)
                    Capsule()
                        .fill(fillColor)
                        .frame(width: max(0, min(1, progress)) * geo.size.width, height: 4)
                }
                .frame(maxHeight: .infinity)
            }
            .frame(width: 110, height: 30)

            Text(durationLabel)
                .font(.system(size: 12))
                .foregroundStyle(durationColor)
                .frame(minWidth: 22, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(isUser ? ChatPalette.bubbleUser : ChatPalette.bubbleChar)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color.black.opacity(0.04), radius: 1, x: 0, y: 1)
    }

    private var buttonFill: Color {
        isUser ? Color.white.opacity(0.94) : ChatPalette.voiceAccent
    }

    private var buttonIcon: Color {
        isUser ? ChatPalette.voiceAccent : Color.white
    }

    private var trackColor: Color {
        isUser ? Color.white.opacity(0.45) : ChatPalette.voiceAccent.opacity(0.28)
    }

    private var fillColor: Color {
        isUser ? Color.white : ChatPalette.voiceAccent
    }

    private var durationColor: Color {
        isUser ? Color.white.opacity(0.95) : ChatPalette.voiceDurationText
    }

    private var durationLabel: String {
        let duration = displayDuration
        return duration > 0 ? "\(Int(duration.rounded()))\"" : "0\""
    }
}

private struct ChatTypingRow: View {
    let digest: ChatDigest

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ChatAvatar(avatarPath: digest.avatar, name: digest.displayName, charId: digest.charId, size: 38)
            ChatTypingBubble()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 6)
    }
}

private struct ChatTypingBubble: View {
    @State private var pulse = false

    var body: some View {
        Text("正在输入…")
            .font(.system(size: 15))
            .foregroundStyle(ChatPalette.secondaryText)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(ChatPalette.bubbleChar)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(pulse ? 0.45 : 1.0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

private struct ChatTimePill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(ChatPalette.timePillText)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(ChatPalette.timePillBg)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            .padding(.vertical, 10)
    }
}

private struct ChatErrorPill: View {
    let error: String
    let onTap: () -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 30)
            Button(action: onTap) {
                Text("⚠ \(error) · 点击重试")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ChatPalette.errorText)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(ChatPalette.errorPillBg)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .buttonStyle(.plain)
            Spacer(minLength: 30)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - 语音播放(AVAudioPlayer)

@MainActor
final class ChatAudioController: ObservableObject {
    @Published private(set) var currentSeq: Int?
    @Published private(set) var isPlaying = false
    @Published private(set) var progress: Double = 0
    @Published private(set) var loadedDuration: TimeInterval = 0

    private var player: AVAudioPlayer?
    private var progressTask: Task<Void, Never>?
    private var dataCache: [URL: Data] = [:]
    private var loadToken = 0

    func toggle(seq: Int, url: URL, fallbackDuration: Double?) async throws {
        if currentSeq == seq, let player {
            if player.isPlaying {
                player.pause()
                isPlaying = false
                stopProgressTask()
            } else {
                configureSession()
                if player.duration > 0, player.currentTime >= player.duration - 0.05 {
                    player.currentTime = 0
                    progress = 0
                }
                guard player.play() else { throw URLError(.cannotDecodeContentData) }
                isPlaying = true
                startProgressTask()
            }
            return
        }

        loadToken += 1
        let token = loadToken
        resetPlayerState()

        let data: Data
        let fetchedFromNetwork: Bool
        if let cached = dataCache[url] {
            data = cached
            fetchedFromNetwork = false
        } else {
            let (fetched, response) = try await URLSession.shared.data(from: url)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                throw URLError(.badServerResponse)
            }
            data = fetched
            fetchedFromNetwork = true
        }
        guard token == loadToken else { return }

        let player = try AVAudioPlayer(data: data)
        player.prepareToPlay()
        configureSession()

        self.player = player
        self.currentSeq = seq
        self.loadedDuration = player.duration > 0 ? player.duration : (fallbackDuration ?? 0)
        self.progress = 0
        guard player.play() else { throw URLError(.cannotDecodeContentData) }
        self.isPlaying = true
        startProgressTask()

        // 仅 AVAudioPlayer 校验/播放成功后才入缓存，防止坏 200 常驻；上限 12 条语音
        if fetchedFromNetwork {
            if dataCache.count >= 12, let oldestKey = dataCache.keys.first {
                dataCache.removeValue(forKey: oldestKey)
            }
            dataCache[url] = data
        }
    }

    func stop() {
        loadToken += 1
        resetPlayerState()
        deactivateSession()
    }

    private func resetPlayerState() {
        stopProgressTask()
        player?.stop()
        player = nil
        currentSeq = nil
        isPlaying = false
        progress = 0
        loadedDuration = 0
    }

    private func configureSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [])
        try? session.setActive(true)
    }

    private func deactivateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: [.notifyOthersOnDeactivation])
    }

    private func startProgressTask() {
        stopProgressTask()
        progressTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 100_000_000)
                } catch {
                    break
                }
                guard let self, !Task.isCancelled else { break }
                self.tick()
            }
        }
    }

    private func stopProgressTask() {
        progressTask?.cancel()
        progressTask = nil
    }

    private func tick() {
        guard let player else { return }
        if player.isPlaying {
            let duration = player.duration > 0 ? player.duration : loadedDuration
            loadedDuration = duration
            if duration > 0 {
                progress = min(1, max(0, player.currentTime / duration))
            }
            if !isPlaying { isPlaying = true }
        } else {
            let finished = player.duration > 0 && player.currentTime >= player.duration - 0.05
            progress = finished ? 0 : progress
            isPlaying = false
            stopProgressTask()
            if finished {
                deactivateSession()
            }
        }
    }
}

// MARK: - 全屏图片查看(缩略图点击；双指/双击缩放+拖动)

private struct ChatImageLightboxView: View {
    let item: ChatLightboxItem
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
