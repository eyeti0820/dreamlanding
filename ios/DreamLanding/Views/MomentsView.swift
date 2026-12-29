import SwiftUI

// MARK: - 朋友圈配色(对齐 web/moments.css 的仿微信 iOS 样式)

private enum WeChatPalette {
    static let pageBackground = Color(red: 0.929, green: 0.929, blue: 0.929)      // #EDEDED
    static let cardWhite = Color.white
    static let primaryText = Color(red: 0.098, green: 0.098, blue: 0.098)         // #191919
    static let linkBlue = Color(red: 0.341, green: 0.420, blue: 0.584)            // #576B95
    static let metaGray = Color(red: 0.698, green: 0.698, blue: 0.698)            // #B2B2B2
    static let likeRed = Color(red: 0.980, green: 0.318, blue: 0.318)             // #FA5151
    static let pillBackground = Color(red: 0.969, green: 0.969, blue: 0.969)      // #F7F7F7
    static let pillDivider = Color(red: 0.878, green: 0.878, blue: 0.878)         // #E0E0E0
    static let divider = Color(red: 0.941, green: 0.941, blue: 0.941)             // #F0F0F0
    static let fieldBorder = Color(red: 0.898, green: 0.898, blue: 0.898)         // #E5E5E5
    static let imagePlaceholder = Color(red: 0.949, green: 0.949, blue: 0.949)    // #F2F2F2
    static let avatarPlaceholder = Color(red: 0.890, green: 0.890, blue: 0.890)   // #E3E3E3
    static let coverFallback = Color(red: 0.173, green: 0.184, blue: 0.227)       // #2C2F3A
}

// MARK: - ViewModel

@MainActor
final class MomentsViewModel: ObservableObject {
    @Published var posts: [MomentsPost] = []
    @Published var master: MomentsActor?
    @Published var isInitialLoading = false
    @Published var isLoadingMore = false
    @Published var hasMore = true
    @Published var loadFailed = false
    @Published var actionBusyPostIDs: Set<Int> = []
    @Published var toast: String?
    @Published var composeError: String?
    /// 进页先秒显缓存、后台拉云端最新 30 帖期间为 true(期间不自动触发翻页请求)
    @Published private(set) var isSyncing = false

    private var didLoadOnce = false
    private var toastToken = 0
    private var mutationEpoch = 0
    private var mutationEpochByPost: [Int: Int] = [:]
    private static let masterDefaultsKey = "moments_master_actor_id"

    init() {
        let cached = CacheStore.loadMomentsPosts()
        if !cached.isEmpty {
            posts = cached
            isSyncing = true
        }
    }

    var masterId: Int? { master?.id }

    func loadInitialIfNeeded() async {
        guard !didLoadOnce else { return }
        didLoadOnce = true
        await loadActors(force: false)
        await loadFirstPage()
        isSyncing = false
        // 首屏失败且没有数据时允许下次 .task 重新尝试
        if posts.isEmpty && loadFailed { didLoadOnce = false }
    }

    func refresh() async {
        await loadActors(force: true)
        await loadFirstPage(force: true)
    }

    /// S5 慢档轮询入口(15s，由统一调度器驱动；进入/回前台也会立即触发一次)。
    /// 已翻页加载更多时保留已加载旧帖，只合并最新窗口，避免 15s 刷新把用户正在看的旧帖冲掉。
    func periodicSync() async {
        if !didLoadOnce {
            await loadInitialIfNeeded()
        } else {
            if isLoadingMore { return }
            await loadFirstPage(force: false, preserveLoadedOlder: true)
        }
    }

    // MARK: 账号(主人 = type master)

    private func loadActors(force: Bool) async {
        if !force, master != nil { return }
        do {
            let actors = try await MomentsService.fetchActors()
            if let found = actors.first(where: { $0.type == "master" }) {
                master = found
                UserDefaults.standard.set(found.id, forKey: Self.masterDefaultsKey)
            }
        } catch {
            // 静默降级: 用上次成功拿到的 master id 兜底
            if master == nil {
                let saved = UserDefaults.standard.integer(forKey: Self.masterDefaultsKey)
                if saved > 0 {
                    master = MomentsActor(id: saved, name: AppBranding.userName, type: "master")
                }
            }
        }
    }

    // MARK: 列表加载 / 分页

    private func loadFirstPage(force: Bool = false, preserveLoadedOlder: Bool = false) async {
        guard !isInitialLoading else { return }
        isInitialLoading = true
        let startEpoch = mutationEpoch
        defer {
            isInitialLoading = false
            isSyncing = false
        }
        guard let response = await SyncScheduler.shared.fetchMomentsPosts(force: force) else {
            // 静默降级: 已有缓存/数据保留, 空列表显示占位(后台取消不置错态)
            if Task.isCancelled { return }
            if posts.isEmpty { loadFailed = true }
            return
        }
        guard !Task.isCancelled else { return }
        let fetched = response.posts.sorted { $0.id > $1.id }
        let merged: [MomentsPost]
        if preserveLoadedOlder {
            // 慢档后台刷新：以云端最新窗口更新同 id 帖，保留本地已翻页加载的更早帖与期间本地变更
            var byId: [Int: MomentsPost] = [:]
            for post in fetched { byId[post.id] = post }
            for post in posts {
                if byId[post.id] != nil {
                    if (mutationEpochByPost[post.id] ?? 0) > startEpoch {
                        byId[post.id] = post
                    }
                } else {
                    byId[post.id] = post
                }
            }
            merged = byId.values.sorted { $0.id > $1.id }
        } else if mutationEpoch == startEpoch {
            merged = fetched
        } else {
            // 拉取期间本地有新操作(发帖/点赞/评论)：保留这些较新的本地版本，避免被旧快照覆盖
            var byId: [Int: MomentsPost] = [:]
            for post in fetched { byId[post.id] = post }
            for post in posts where (mutationEpochByPost[post.id] ?? 0) > startEpoch {
                byId[post.id] = post
            }
            merged = byId.values.sorted { $0.id > $1.id }
        }
        let output = preserveLoadedOlder ? merged : Array(merged.prefix(CacheStore.momentsWindowLimit))
        posts = output
        hasMore = response.hasMore && !output.isEmpty
        loadFailed = false
        CacheStore.saveMomentsPosts(output)
    }

    func loadMoreIfNeeded(currentPost: MomentsPost) async {
        guard !isSyncing, let last = posts.last, currentPost.id == last.id else { return }
        await loadMore()
    }

    private func loadMore() async {
        guard !isLoadingMore, !isInitialLoading, !isSyncing, hasMore else { return }
        guard let oldestId = posts.map({ $0.id }).min() else { return }
        isLoadingMore = true
        defer { isLoadingMore = false }
        do {
            let response = try await MomentsService.fetchPosts(limit: 15, beforeId: oldestId)
            let existing = Set(posts.map { $0.id })
            let fresh = response.posts.filter { !existing.contains($0.id) }
            if !fresh.isEmpty {
                posts.append(contentsOf: fresh)
                posts.sort { $0.id > $1.id }
                persistTopPosts()
            }
            hasMore = response.hasMore && !response.posts.isEmpty
        } catch {
            // 静默: 下次滚动到底再试
        }
    }

    private func apply(_ post: MomentsPost) {
        mutationEpoch += 1
        mutationEpochByPost[post.id] = mutationEpoch
        if let index = posts.firstIndex(where: { $0.id == post.id }) {
            posts[index] = post
        } else {
            posts.append(post)
            posts.sort { $0.id > $1.id }
        }
        persistTopPosts()
    }

    /// 写时修剪 30:最新 30 帖写盘(含本地点赞/评论/新帖后的最新状态)。
    private func persistTopPosts() {
        let top = Array(posts.sorted { $0.id > $1.id }.prefix(CacheStore.momentsWindowLimit))
        CacheStore.saveMomentsPosts(top)
    }

    // MARK: 发帖

    func createPost(content: String) async -> Bool {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            composeError = "说点什么再发表吧"
            return false
        }
        guard trimmed.count <= 1000 else {
            composeError = "内容不能超过 1000 字"
            return false
        }
        composeError = nil

        if master == nil { await loadActors(force: true) }
        guard let actor = master else {
            composeError = "账号信息还没准备好，请稍后再试"
            return false
        }

        do {
            let created = try await MomentsService.createPost(actorId: actor.id, content: trimmed)
            apply(created)
            loadFailed = false
            return true
        } catch {
            composeError = "发送失败，请检查网络后重试"
            return false
        }
    }

    func clearComposeError() {
        composeError = nil
    }

    // MARK: 点赞 / 取消赞

    func toggleLike(for post: MomentsPost) async {
        guard !actionBusyPostIDs.contains(post.id) else { return }
        actionBusyPostIDs.insert(post.id)
        defer { actionBusyPostIDs.remove(post.id) }

        if master == nil { await loadActors(force: true) }
        guard let actor = master else {
            showToast("账号信息还没准备好，稍后再试")
            return
        }

        let snapshot = post
        let alreadyLiked = post.likes.contains { $0.actorId == actor.id }
        let optimisticLikes: [MomentsLike]
        if alreadyLiked {
            optimisticLikes = post.likes.filter { $0.actorId != actor.id }
        } else {
            var likes = post.likes.filter { $0.actorId != actor.id }
            likes.append(MomentsLike(
                actorId: actor.id,
                name: actor.name,
                createdAt: MomentsTime.string(from: Date())
            ))
            optimisticLikes = likes
        }
        apply(post.replacing(likes: optimisticLikes))

        do {
            if alreadyLiked {
                _ = try await MomentsService.unlike(postId: post.id, actorId: actor.id)
            } else {
                _ = try await MomentsService.like(postId: post.id, actorId: actor.id)
            }
            if let fresh = try? await MomentsService.fetchPost(id: post.id) {
                apply(fresh)
            }
        } catch {
            // 409 = 服务端已存在该赞(本地状态过期): 直接拉最新, 不当失败处理
            if case MomentsServiceError.httpStatus(409, _) = error {
                if let fresh = try? await MomentsService.fetchPost(id: post.id) {
                    apply(fresh)
                }
                return
            }
            apply(snapshot)
            if let fresh = try? await MomentsService.fetchPost(id: post.id) {
                apply(fresh)
            } else {
                apply(snapshot)
            }
            showToast(alreadyLiked ? "取消赞失败，请稍后再试" : "点赞失败，请稍后再试")
        }
    }

    // MARK: 评论

    func submitComment(postId: Int, content: String, parentId: Int?) async -> Bool {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if master == nil { await loadActors(force: true) }
        guard let actor = master else {
            showToast("账号信息还没准备好，稍后再试")
            return false
        }

        do {
            let created = try await MomentsService.createComment(
                postId: postId,
                actorId: actor.id,
                content: trimmed,
                parentId: parentId
            )
            if let fresh = try? await MomentsService.fetchPost(id: postId) {
                apply(fresh)
            } else if let index = posts.firstIndex(where: { $0.id == postId }) {
                var updated = posts[index]
                if !updated.comments.contains(where: { $0.id == created.id }) {
                    updated.comments.append(created)
                }
                apply(updated)
            }
            return true
        } catch {
            showToast("评论发送失败，请稍后再试")
            return false
        }
    }

    // MARK: Toast

    private func showToast(_ message: String) {
        toastToken += 1
        let token = toastToken
        toast = message
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self, self.toastToken == token else { return }
            self.toast = nil
        }
    }
}

// MARK: - 朋友圈页面

struct MomentsView: View {
    var showsBack: Bool = true
    @StateObject private var model = MomentsViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var showCompose = false
    @State private var lightbox: MomentLightboxItem?

    var body: some View {
        ZStack {
            WeChatPalette.pageBackground.ignoresSafeArea()
            ScrollView {
                LazyVStack(spacing: 0) {
                    coverHeader
                    feedContent
                }
            }
            .background(WeChatPalette.cardWhite)
            .refreshable { await model.refresh() }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await SyncScheduler.shared.runPeriodicJob(tier: .slow, module: .moments) {
                await model.periodicSync()
            }
        }
        .sheet(isPresented: $showCompose) {
            MomentComposeView(model: model)
        }
        .fullScreenCover(item: $lightbox) { item in
            MomentLightboxView(item: item)
        }
        .overlay(alignment: .bottom) {
            if let toast = model.toast {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(WeChatPalette.cardWhite)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.78))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 3)
                    .padding(.bottom, 28)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: model.toast)
    }

    // MARK: 封面

    private var coverHeader: some View {
        ZStack {
            coverImage
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .clipped()

            LinearGradient(
                colors: [Color.black.opacity(0.32), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            topBar
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(height: 300)
        .clipped()
        .overlay(alignment: .bottomTrailing) {
            meBadge
                .padding(.trailing, 16)
                .padding(.bottom, 12)
        }
        .background(WeChatPalette.coverFallback.ignoresSafeArea(edges: .top))
    }

    @ViewBuilder
    private var coverImage: some View {
        if let url = MomentsService.coverURL {
            AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    WeChatPalette.coverFallback
                }
            }
        } else {
            WeChatPalette.coverFallback
        }
    }

    private var topBar: some View {
        ZStack {
            Text("朋友圈")
                .font(.system(size: 17, weight: .bold))
                .tracking(0.5)
                .foregroundStyle(Color.white)
                .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)

            HStack {
                if showsBack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Color.white)
                            .frame(width: 44, height: 44)
                            .shadow(color: Color.black.opacity(0.45), radius: 2, x: 0, y: 1)
                    }
                    .buttonStyle(.plain)
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }

                Spacer()

                Button {
                    showCompose = true
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 12, weight: .semibold))
                        Text("发布")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(Color.black.opacity(0.28))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .frame(width: 72, alignment: .trailing)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 48)
    }

    private var meBadge: some View {
        HStack(alignment: .bottom, spacing: 8) {
            VStack(spacing: 2) {
                ForEach(Array(AppBranding.userName.enumerated()), id: \.offset) { _, character in
                    Text(String(character))
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(Color.white)
                        .shadow(color: Color.black.opacity(0.65), radius: 2, x: 0, y: 1)
                }
            }
            .padding(.bottom, 2)

            MomentAvatar(
                url: MomentsService.avatarURL(actorId: model.master?.id ?? 6, authorType: "master"),
                size: 64,
                cornerRadius: 4
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.white, lineWidth: 2)
            )
            .shadow(color: Color.black.opacity(0.28), radius: 5, x: 0, y: 2)
        }
        .overlay {
            if ProcessInfo.processInfo.environment["DL_DEBUG_BADGE"] == "1" {
                ZStack(alignment: .topTrailing) {
                    Rectangle()
                        .stroke(Color.red, lineWidth: 2)
                    Text("测")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.yellow)
                        .padding(2)
                }
                .allowsHitTesting(false)
            }
        }
    }

    // MARK: 信息流

    @ViewBuilder
    private var feedContent: some View {
        if model.posts.isEmpty {
            if model.isInitialLoading {
                loadingPlaceholder
            } else if model.loadFailed {
                failedPlaceholder
            } else {
                emptyPlaceholder
            }
        } else {
            ForEach(model.posts) { post in
                MomentPostCard(
                    post: post,
                    masterId: model.masterId,
                    isBusy: model.actionBusyPostIDs.contains(post.id),
                    onToggleLike: { Task { await model.toggleLike(for: post) } },
                    onSendComment: { content, parentId in
                        await model.submitComment(postId: post.id, content: content, parentId: parentId)
                    },
                    onTapImage: { url in
                        lightbox = MomentLightboxItem(url: url)
                    }
                )
                .onAppear {
                    Task { await model.loadMoreIfNeeded(currentPost: post) }
                }
            }
            feedFooter
        }
    }

    private var loadingPlaceholder: some View {
        VStack(spacing: 10) {
            ProgressView()
                .scaleEffect(0.9)
            Text("正在加载朋友圈…")
                .font(.system(size: 14))
                .foregroundStyle(WeChatPalette.metaGray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
        .background(WeChatPalette.cardWhite)
    }

    private var failedPlaceholder: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 26, weight: .regular))
                .foregroundStyle(WeChatPalette.metaGray)
            Text("朋友圈暂时走丢了，下拉刷新再试试")
                .font(.system(size: 14))
                .foregroundStyle(WeChatPalette.metaGray)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
        .background(WeChatPalette.cardWhite)
    }

    private var emptyPlaceholder: some View {
        Text("圈里还静悄悄的，等角色们来发第一条")
            .font(.system(size: 14))
            .foregroundStyle(WeChatPalette.metaGray)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 24)
            .padding(.vertical, 64)
            .background(WeChatPalette.cardWhite)
    }

    private var feedFooter: some View {
        HStack(spacing: 8) {
            if model.isLoadingMore {
                ProgressView()
                    .scaleEffect(0.7)
                Text("正在加载更早的动态…")
            } else if !model.hasMore {
                Text("共 \(model.posts.count) 条 · 没有更多了")
            } else {
                Text("共 \(model.posts.count) 条")
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(WeChatPalette.metaGray)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 24)
        .background(WeChatPalette.cardWhite)
    }
}

// MARK: - 单条动态卡片

private struct CommentReplyItem: Identifiable {
    let comment: MomentsComment
    let parentName: String
    var id: Int { comment.id }
}

private struct CommentThread: Identifiable {
    let top: MomentsComment
    let replies: [CommentReplyItem]
    var id: Int { top.id }
}

private struct MomentPostCard: View {
    let post: MomentsPost
    let masterId: Int?
    let isBusy: Bool
    let onToggleLike: () -> Void
    let onSendComment: (String, Int?) async -> Bool
    let onTapImage: (URL) -> Void

    @State private var showCommentForm = false
    @State private var replyTarget: MomentsComment?
    @State private var draft = ""
    @State private var isSendingComment = false
    @FocusState private var commentFocused: Bool

    private var liked: Bool {
        guard let masterId else { return false }
        return post.likes.contains { $0.actorId == masterId }
    }

    private var avatarURL: URL? {
        MomentsService.avatarURL(actorId: post.actorId, authorType: post.authorType)
    }

    private var likeButtonTitle: String {
        post.likes.isEmpty ? "赞" : "赞 \(post.likes.count)"
    }

    private var commentButtonTitle: String {
        post.comments.isEmpty ? "评论" : "评论 \(post.comments.count)"
    }

    private var canSendComment: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSendingComment
    }

    private var commentThreads: [CommentThread] {
        var byID: [Int: MomentsComment] = [:]
        for comment in post.comments { byID[comment.id] = comment }

        func root(of comment: MomentsComment) -> MomentsComment? {
            var node = comment
            var guardCount = 0
            while let parentID = node.parentId, let parent = byID[parentID], guardCount < 20 {
                node = parent
                guardCount += 1
            }
            return node.parentId == nil ? node : nil
        }

        let tops = post.comments.filter { $0.parentId == nil }
        let kids = post.comments.filter { $0.parentId != nil }
        return tops.map { top in
            let replies: [CommentReplyItem] = kids.compactMap { kid in
                guard let rootComment = root(of: kid), rootComment.id == top.id else { return nil }
                let parentName = kid.parentId.flatMap { byID[$0]?.authorName } ?? top.authorName
                return CommentReplyItem(comment: kid, parentName: parentName)
            }
            return CommentThread(top: top, replies: replies)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 10) {
                MomentAvatar(url: avatarURL, size: 46, cornerRadius: 5)

                VStack(alignment: .leading, spacing: 0) {
                    Text(post.authorName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WeChatPalette.linkBlue)
                        .lineLimit(1)

                    Text(post.content)
                        .font(.system(size: 16))
                        .lineSpacing(3)
                        .foregroundStyle(WeChatPalette.primaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 3)

                    if !post.images.isEmpty {
                        imageGrid
                            .padding(.top, 8)
                    }

                    metaRow
                    opsRow

                    if !post.likes.isEmpty {
                        likeBar
                    }

                    if !post.comments.isEmpty {
                        commentBar
                    }

                    if showCommentForm {
                        commentForm
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(WeChatPalette.divider)
                .frame(height: 1)
        }
        .background(WeChatPalette.cardWhite)
    }

    // MARK: 图片区

    @ViewBuilder
    private var imageGrid: some View {
        if post.images.count == 1, let path = post.images.first {
            singleImage(path)
        } else if post.images.count > 1 {
            LazyVGrid(columns: gridColumns(for: post.images.count), spacing: 5) {
                ForEach(Array(post.images.enumerated()), id: \.offset) { _, path in
                    gridCell(path)
                }
            }
        }
    }

    private func gridColumns(for count: Int) -> [GridItem] {
        let columnCount = count == 2 ? 2 : 3
        return Array(repeating: GridItem(.flexible(), spacing: 5), count: columnCount)
    }

    @ViewBuilder
    private func singleImage(_ path: String) -> some View {
        if let url = MomentsService.assetURL(for: path) {
            AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                if let image = phase.image {
                    image.resizable()
                        .scaledToFit()
                        .frame(maxWidth: 220, maxHeight: 280, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .contentShape(Rectangle())
                        .onTapGesture { onTapImage(url) }
                } else {
                    imagePlaceholderSquare(size: 150)
                }
            }
        } else {
            imagePlaceholderSquare(size: 150)
        }
    }

    private func imagePlaceholderSquare(size: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(WeChatPalette.imagePlaceholder)
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: "photo")
                    .font(.system(size: 18))
                    .foregroundStyle(WeChatPalette.metaGray)
            )
    }

    private func gridCell(_ path: String) -> some View {
        let url = MomentsService.assetURL(for: path)
        return Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                MomentGridImage(url: url)
            }
            .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
            .contentShape(Rectangle())
            .onTapGesture {
                if let url { onTapImage(url) }
            }
    }

    // MARK: Meta / 操作

    private var metaRow: some View {
        HStack(spacing: 8) {
            Text(MomentsTime.relativeTime(from: post.createdAt))
            Text("来自家园")
        }
        .font(.system(size: 12))
        .foregroundStyle(WeChatPalette.metaGray)
        .padding(.top, 8)
    }

    private var opsRow: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                Button(action: onToggleLike) {
                    HStack(spacing: 4) {
                        Text(liked ? "♥" : "♡")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(liked ? WeChatPalette.likeRed : WeChatPalette.linkBlue)
                        Text(likeButtonTitle)
                            .font(.system(size: 13))
                            .foregroundStyle(WeChatPalette.linkBlue)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isBusy)

                Rectangle()
                    .fill(WeChatPalette.pillDivider)
                    .frame(width: 1, height: 32)

                Button {
                    toggleCommentForm()
                } label: {
                    Text(commentButtonTitle)
                        .font(.system(size: 13))
                        .foregroundStyle(WeChatPalette.linkBlue)
                        .padding(.horizontal, 12)
                        .frame(height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(WeChatPalette.pillBackground)
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        }
        .padding(.top, 4)
    }

    // MARK: 点赞栏

    private var likeBar: some View {
        HStack(alignment: .top, spacing: 4) {
            Text("♥")
                .font(.system(size: 13))
                .foregroundStyle(WeChatPalette.likeRed)
            Text(post.likes.map(\.name).filter { !$0.isEmpty }.joined(separator: "、"))
                .font(.system(size: 13))
                .foregroundStyle(WeChatPalette.linkBlue)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(WeChatPalette.pillBackground)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .padding(.top, 6)
    }

    // MARK: 评论栏

    private var commentBar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(commentThreads) { thread in
                commentRow(thread.top, isReply: false, parentName: nil)
                ForEach(thread.replies) { reply in
                    commentRow(reply.comment, isReply: true, parentName: reply.parentName)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WeChatPalette.pillBackground)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .padding(.top, 6)
    }

    private func commentRow(_ comment: MomentsComment, isReply: Bool, parentName: String?) -> some View {
        Button {
            startReply(to: comment)
        } label: {
            Group {
                if isReply, let parentName {
                    (Text(comment.authorName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WeChatPalette.linkBlue)
                     + Text(" 回复 ")
                        .font(.system(size: 13))
                        .foregroundStyle(WeChatPalette.primaryText)
                     + Text("@\(parentName)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WeChatPalette.linkBlue)
                     + Text("：\(comment.content)")
                        .font(.system(size: 13))
                        .foregroundStyle(WeChatPalette.primaryText))
                } else {
                    (Text(comment.authorName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WeChatPalette.linkBlue)
                     + Text("：\(comment.content)")
                        .font(.system(size: 13))
                        .foregroundStyle(WeChatPalette.primaryText))
                }
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 评论输入

    private var commentForm: some View {
        HStack(spacing: 8) {
            TextField(replyTarget.map { "回复 \($0.authorName)…" } ?? "说点什么…", text: $draft)
                .font(.system(size: 14))
                .textFieldStyle(.plain)
                .foregroundStyle(WeChatPalette.primaryText)
                .focused($commentFocused)
                .submitLabel(.send)
                .onSubmit { submitComment() }
                .onChange(of: draft) { _, newValue in
                    if newValue.count > 500 {
                        draft = String(newValue.prefix(500))
                    }
                }

            Button {
                submitComment()
            } label: {
                Text("发送")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WeChatPalette.linkBlue)
                    .opacity(canSendComment ? 1 : 0.45)
            }
            .buttonStyle(.plain)
            .disabled(!canSendComment)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(WeChatPalette.cardWhite)
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(WeChatPalette.fieldBorder, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .padding(.top, 6)
    }

    private func toggleCommentForm() {
        if showCommentForm {
            showCommentForm = false
            replyTarget = nil
            commentFocused = false
        } else {
            replyTarget = nil
            showCommentForm = true
            focusCommentField()
        }
    }

    private func startReply(to comment: MomentsComment) {
        replyTarget = comment
        showCommentForm = true
        focusCommentField()
    }

    /// TextField 刚插入视图树时同 tick 设置 FocusState 偶尔不生效，补一次延迟聚焦。
    private func focusCommentField() {
        commentFocused = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 80_000_000)
            if showCommentForm {
                commentFocused = true
            }
        }
    }

    private func submitComment() {
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty, !isSendingComment else { return }
        let parentID = replyTarget?.id
        isSendingComment = true
        Task {
            let ok = await onSendComment(content, parentID)
            isSendingComment = false
            if ok {
                draft = ""
                replyTarget = nil
                commentFocused = false
                showCommentForm = false
            }
        }
    }
}

// MARK: - 头像 / 网格图片 / 远程占位

private struct MomentAvatar: View {
    let url: URL?
    let size: CGFloat
    var cornerRadius: CGFloat = 5

    var body: some View {
        Group {
            if let url {
                AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        WeChatPalette.avatarPlaceholder
                    }
                }
            } else {
                ZStack {
                    WeChatPalette.avatarPlaceholder
                    Image(systemName: "person.fill")
                        .font(.system(size: size * 0.46, weight: .semibold))
                        .foregroundStyle(Color.white)
                        .offset(y: -size * 0.04)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

private struct MomentGridImage: View {
    let url: URL?

    var body: some View {
        GeometryReader { geo in
            if let url {
                AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                    if let image = phase.image {
                        image.resizable()
                            .scaledToFill()
                            .frame(width: geo.size.width, height: geo.size.height)
                            .clipped()
                    } else {
                        placeholder(size: geo.size)
                    }
                }
            } else {
                placeholder(size: geo.size)
            }
        }
    }

    private func placeholder(size: CGSize) -> some View {
        WeChatPalette.imagePlaceholder
            .frame(width: size.width, height: size.height)
            .overlay(
                Image(systemName: "photo")
                    .font(.system(size: 16))
                    .foregroundStyle(WeChatPalette.metaGray)
            )
    }
}

// MARK: - 发帖弹窗

private struct MomentComposeView: View {
    @ObservedObject var model: MomentsViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var isSending = false
    @FocusState private var editorFocused: Bool

    private var trimmed: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("这一刻的想法…")
                            .font(.system(size: 16))
                            .foregroundStyle(WeChatPalette.metaGray)
                            .padding(.top, 8)
                            .padding(.leading, 5)
                    }
                    TextEditor(text: $text)
                        .font(.system(size: 16))
                        .foregroundStyle(WeChatPalette.primaryText)
                        .scrollContentBackground(.hidden)
                        .background(Color.clear)
                        .focused($editorFocused)
                        .onChange(of: text) { _, newValue in
                            if newValue.count > 1000 {
                                text = String(newValue.prefix(1000))
                            }
                        }
                }
                .frame(minHeight: 180)
                .padding(10)
                .background(WeChatPalette.cardWhite)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(WeChatPalette.fieldBorder, lineWidth: 1)
                )

                HStack(alignment: .top) {
                    Text("\(text.count)/1000")
                        .font(.caption)
                        .foregroundStyle(WeChatPalette.metaGray)
                    Spacer(minLength: 8)
                    if let error = model.composeError {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(WeChatPalette.likeRed)
                            .multilineTextAlignment(.trailing)
                    }
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .background(WeChatPalette.pageBackground.ignoresSafeArea())
            .navigationTitle("发表朋友圈")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .disabled(isSending)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("发表") { publish() }
                            .disabled(trimmed.isEmpty)
                    }
                }
            }
            .onAppear {
                model.clearComposeError()
                editorFocused = true
            }
        }
    }

    private func publish() {
        guard !trimmed.isEmpty, !isSending else { return }
        isSending = true
        Task {
            let ok = await model.createPost(content: trimmed)
            isSending = false
            if ok { dismiss() }
        }
    }
}

// MARK: - 全屏图片查看(简版可缩放)

struct MomentLightboxItem: Identifiable {
    let id = UUID()
    let url: URL
}

private struct MomentLightboxView: View {
    let item: MomentLightboxItem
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
