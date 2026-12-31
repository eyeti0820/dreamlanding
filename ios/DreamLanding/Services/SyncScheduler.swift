import Foundation
import SwiftUI

// MARK: - 统一同步调度器(S5)

/// 前台分级快轮询层：
/// - 快档 2.5s：聊天室 / 见面室(fast job)
/// - 慢档 15s：列表与其他前台页(聊天列表 / 见面首页 / 朋友圈 / 书架 / 首页)，有快档页面在时暂停
/// - 后台：停掉唯一定时循环、取消在途任务、不再触发任何轮询
/// - 内务任务：每 15s 检查 `/chat/api/chars` 未读并通知；每 300s 检查家园朋友圈/故事增量并通知
///   (原 SignalCollector 的 300s Timer + didBecomeActive 观察者已并入本调度器，全 App 只有一个调度循环)
/// 秒同步：scenePhase 变为 active(冷启/回前台)立即触发所有前台任务与未被页面覆盖的模块增量。
@MainActor
final class SyncScheduler {
    static let shared = SyncScheduler()

    static let fastInterval: TimeInterval = 2.5
    static let slowInterval: TimeInterval = 15
    static let unreadCheckInterval: TimeInterval = 15
    static let homeFeedInterval: TimeInterval = 300
    /// 模块快照短 TTL：同一时刻多个触发源(秒同步/页面出现/内务任务)共享一次网络请求，避免重复请求。
    static let snapshotFreshness: TimeInterval = 1.0

    private var jobs: [UUID: SyncJob] = [:]
    private(set) var isForeground = false
    private var tickerTask: Task<Void, Never>?
    private var tickerGeneration = 0

    // MARK: 共享模块请求(单飞 + 短 TTL 快照)

    private var chatDigestCache: (value: [ChatDigest], at: Date)?
    private var chatDigestTask: (token: UUID, task: Task<[ChatDigest]?, Never>)?

    private var groupDigestCache: (value: GroupChatDigest, at: Date)?
    private var groupDigestTask: (token: UUID, task: Task<GroupChatDigest?, Never>)?

    private var momentsCache: (value: MomentsPostsResponse, at: Date)?
    private var momentsTask: (token: UUID, task: Task<MomentsPostsResponse?, Never>)?

    private var storiesCache: (value: [StoryBook], at: Date)?
    private var storiesTask: (token: UUID, task: Task<[StoryBook]?, Never>)?

    private var summaryCache: (value: StateSummaryResponse, at: Date)?
    private var summaryTask: (token: UUID, task: Task<Result<StateSummaryResponse, Error>, Never>)?

    // 未读通知评估与数据拉取解耦(权限弹窗不会阻塞列表刷新)
    private var pendingUnreadDigests: [ChatDigest]?
    private var unreadEvaluationTask: Task<Void, Never>?
    private var unreadEvaluationToken: UUID?

    private var pendingGroupDigest: GroupChatDigest?
    private var groupEvaluationTask: Task<Void, Never>?
    private var groupEvaluationToken: UUID?

    private init() {
        registerInternalJob(interval: Self.unreadCheckInterval) { [weak self] in
            await self?.runChatUnreadCheck()
        }
        registerInternalJob(interval: Self.homeFeedInterval) { [weak self] in
            await self?.runHomeFeedCheck()
        }
    }

    // MARK: - 任务注册(页面生命周期驱动)

    /// 页面在 `.task` 中调用；SwiftUI 取消 `.task`(页面消失)时自动注销，后台时仅暂停不注销。
    /// 返回时该任务已被移除，通常 `.task` 随之结束。
    func runPeriodicJob(
        tier: SyncTier,
        module: SyncModule,
        immediate: Bool = true,
        action: @escaping @MainActor () async -> Void
    ) async {
        guard !Task.isCancelled else { return }
        // 同一页面模块去重：旧任务若因取消回调延迟尚未移除，先清理，避免同模块双轮询
        if let existing = jobs.values.first(where: { $0.module == module }) {
            removeJob(existing.id, resumeSlow: false)
        }
        let id = UUID()
        let job = SyncJob(
            id: id,
            tier: tier,
            module: module,
            interval: tier == .fast ? Self.fastInterval : Self.slowInterval,
            action: action
        )
        jobs[id] = job
        if tier == .fast {
            // 进入快档页面(聊天室/见面室)：暂停并取消在途慢档轮询，避免多页同时轮询
            pauseSlowJobsForFastPage()
        }
        if isForeground {
            if tier == .slow && hasActiveFastJob {
                job.nextDue = nil
            } else if immediate {
                trigger(job)
            } else {
                job.nextDue = Date().addingTimeInterval(job.interval)
            }
        }
        restartTicker()

        await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                if Task.isCancelled {
                    continuation.resume()
                } else {
                    job.waiter = continuation
                }
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.removeJob(id)
            }
        }
        // 幂等兜底：仅取消路径/正常返回后确保清理
        removeJob(id)
    }

    private func removeJob(_ id: UUID, resumeSlow: Bool = true) {
        guard let job = jobs.removeValue(forKey: id) else { return }
        job.runTask?.cancel()
        job.runTask = nil
        job.runToken = nil
        job.isRunning = false
        job.rerunRequested = false
        if let waiter = job.waiter {
            job.waiter = nil
            waiter.resume()
        }
        // 快档页面退出：仍存活的慢档页面(如被压在 NavigationStack 下的列表)立即补一次刷新
        if resumeSlow, job.tier == .fast, isForeground, !hasActiveFastJob {
            for slow in jobs.values where slow.tier == .slow && !slow.isRunning {
                trigger(slow)
            }
        }
        restartTicker()
    }

    private var hasActiveFastJob: Bool {
        jobs.values.contains { $0.tier == .fast }
    }

    private func pauseSlowJobsForFastPage() {
        for job in jobs.values where job.tier == .slow {
            if job.isRunning {
                job.runTask?.cancel()
                job.runTask = nil
                job.runToken = nil
                job.isRunning = false
                job.rerunRequested = false
            }
            job.nextDue = nil
        }
    }

    private func hasActiveModule(_ module: SyncModule) -> Bool {
        jobs.values.contains { $0.module == module }
    }

    private var suppressedChatCharIds: Set<String> {
        var ids = Set<String>()
        for job in jobs.values {
            switch job.module {
            case .chatRoom(let charId), .meetRoom(let charId):
                ids.insert(charId)
            default:
                break
            }
        }
        return ids
    }

    // MARK: - 场景生命周期

    /// App 唯一场景相位入口(由 DreamLandingApp 调用)。active→立即秒同步；inactive/background→真停。
    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            guard !isForeground else { return }
            isForeground = true
            triggerForegroundSync()
            restartTicker()
        case .inactive, .background:
            stopForegroundPolling()
        @unknown default:
            stopForegroundPolling()
        }
    }

    /// 秒同步：立即触发所有符合条件的已注册任务 + 拉取所有模块增量(共享单飞)。
    private func triggerForegroundSync() {
        guard isForeground else { return }
        let hasFast = hasActiveFastJob
        for job in jobs.values {
            if let tier = job.tier, tier == .slow, hasFast { continue }
            trigger(job)
        }
        // 未被前台页面任务覆盖的模块也立即拉增量；与页面/内务任务共享同一在途请求
        Task { @MainActor [weak self] in
            await self?.runGlobalForegroundSync()
        }
    }

    private func runGlobalForegroundSync() async {
        guard isForeground else { return }
        async let chat: Void = { _ = await self.fetchChatDigests(force: true) }()
        async let moments: Void = { _ = await self.fetchMomentsPosts(force: true) }()
        async let stories: Void = { _ = await self.fetchStories(force: true) }()
        let shouldFetchSummary = isForeground && DreamConfigStore.shared.isConfigured
        async let summary: Void = {
            guard shouldFetchSummary else { return }
            _ = try? await self.refreshSummaryInForeground(force: true)
        }()
        _ = await (chat, moments, stories, summary)
    }

    /// 后台真停：停止唯一定时循环、取消在途轮询与在途共享模块请求、清空快照缓存(回前台强制新拉)。
    private func stopForegroundPolling() {
        guard isForeground else { return }
        isForeground = false
        tickerGeneration += 1
        tickerTask?.cancel()
        tickerTask = nil
        for job in jobs.values {
            job.runTask?.cancel()
            job.runTask = nil
            job.runToken = nil
            job.isRunning = false
            job.rerunRequested = false
            job.nextDue = nil
        }
        cancelModuleTasks()
        unreadEvaluationTask?.cancel()
        unreadEvaluationTask = nil
        unreadEvaluationToken = nil
        pendingUnreadDigests = nil
        groupEvaluationTask?.cancel()
        groupEvaluationTask = nil
        groupEvaluationToken = nil
        pendingGroupDigest = nil
    }

    private func cancelModuleTasks() {
        chatDigestTask?.task.cancel()
        chatDigestTask = nil
        chatDigestCache = nil

        groupDigestTask?.task.cancel()
        groupDigestTask = nil
        groupDigestCache = nil

        momentsTask?.task.cancel()
        momentsTask = nil
        momentsCache = nil

        storiesTask?.task.cancel()
        storiesTask = nil
        storiesCache = nil

        summaryTask?.task.cancel()
        summaryTask = nil
        summaryCache = nil
    }

    // MARK: - 唯一调度循环

    private func registerInternalJob(
        interval: TimeInterval,
        action: @escaping @MainActor () async -> Void
    ) {
        let job = SyncJob(id: UUID(), tier: nil, module: nil, interval: interval, action: action)
        jobs[job.id] = job
    }

    private func trigger(_ job: SyncJob) {
        guard isForeground else { return }
        if job.isRunning {
            // 在途轮询尚未结束：只记一次尾随重跑，避免并发重复请求
            job.rerunRequested = true
            return
        }
        let token = UUID()
        job.runToken = token
        job.isRunning = true
        job.rerunRequested = false
        job.nextDue = nil
        let action = job.action
        job.runTask = Task { @MainActor [weak self, weak job] in
            await action()
            self?.completeJob(job, token: token)
        }
    }

    private func completeJob(_ job: SyncJob?, token: UUID) {
        guard let job, job.runToken == token else { return }
        job.isRunning = false
        job.runTask = nil
        job.runToken = nil
        guard isForeground else { return }
        job.nextDue = Date().addingTimeInterval(job.interval)
        if job.rerunRequested {
            job.rerunRequested = false
            trigger(job)
        }
        restartTicker()
    }

    private func restartTicker() {
        tickerTask?.cancel()
        tickerTask = nil
        tickerGeneration += 1
        let generation = tickerGeneration
        guard isForeground else { return }
        tickerTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                guard generation == self.tickerGeneration, self.isForeground else { return }
                let now = Date()
                let hasFast = self.hasActiveFastJob
                for job in self.jobs.values
                where job.isInternal || job.tier == .fast || !hasFast {
                    if !job.isRunning, let due = job.nextDue, due <= now {
                        self.trigger(job)
                    }
                }
                let nextDates = self.jobs.values.compactMap { job -> Date? in
                    guard !job.isRunning else { return nil }
                    if !job.isInternal, let tier = job.tier, tier == .slow, hasFast { return nil }
                    return job.nextDue
                }
                let delay: TimeInterval
                if let next = nextDates.min() {
                    delay = max(0.05, min(next.timeIntervalSinceNow, 60))
                } else {
                    // 所有任务都在途时短暂等待；任务完成会 restartTicker，不会形成高频空转
                    delay = 1.0
                }
                do {
                    try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                } catch {
                    return
                }
            }
        }
    }

    // MARK: - 内务任务实现

    private func runChatUnreadCheck() async {
        _ = await fetchChatDigests(force: true)
        guard !Task.isCancelled else { return }
        // S17: 私聊 digest 之后追加群 digest(只读增量)评估；群房间开着时 suppressed 天然含 "group"
        if let groupDigest = await fetchGroupChatDigest(force: true) {
            scheduleGroupUnreadEvaluation(for: groupDigest)
        }
    }

    private func runHomeFeedCheck() async {
        async let postsTask = fetchMomentsPosts(force: true)
        async let storiesTask = fetchStories(force: true)
        let posts = await postsTask
        let stories = await storiesTask
        guard !Task.isCancelled, let posts, let stories else { return }
        await HomeFeedMonitor.process(posts: posts.posts, stories: stories)
    }

    // MARK: - 共享模块拉取(单飞 + 短 TTL；供页面 ViewModel 与内务任务共用)

    /// GET /chat/api/chars 单飞：返回数据不等待权限弹窗；未读通知评估串行异步进行。
    func fetchChatDigests(force: Bool = false, maxAge: TimeInterval = 1.0) async -> [ChatDigest]? {
        // 后台真停：任何调度来源在非前台态/已取消时都不得发起新的网络请求
        guard isForeground, !Task.isCancelled else { return nil }
        if !force, let cache = chatDigestCache, Date().timeIntervalSince(cache.at) < maxAge {
            return cache.value
        }
        if let pending = chatDigestTask {
            return await pending.task.value
        }
        let token = UUID()
        let task = Task<[ChatDigest]?, Never> { [weak self] in
            // Task 体内再次守卫：外层检查后到 Task 真正执行前可能已切后台并被取消
            guard let self, self.isForeground, !Task.isCancelled else { return nil }
            do {
                let chars = try await ChatService.fetchChars()
                guard self.isForeground, !Task.isCancelled else { return nil }
                self.chatDigestCache = (chars, Date())
                self.scheduleUnreadEvaluation(for: chars)
                return chars
            } catch {
                return nil
            }
        }
        chatDigestTask = (token, task)
        let value = await task.value
        if chatDigestTask?.token == token { chatDigestTask = nil }
        return value
    }

    /// 串行评估聊天未读：多次 digest 更新只保留最新快照排队；权限弹窗/投递不阻塞数据链路。
    private func scheduleUnreadEvaluation(for digests: [ChatDigest]) {
        pendingUnreadDigests = digests
        guard isForeground, unreadEvaluationTask == nil, !Task.isCancelled else { return }
        let token = UUID()
        unreadEvaluationToken = token
        unreadEvaluationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled, self.isForeground, self.unreadEvaluationToken == token {
                guard let next = self.pendingUnreadDigests else { break }
                self.pendingUnreadDigests = nil
                await ChatUnreadNotifier.evaluate(next, suppressedCharIds: self.suppressedChatCharIds)
            }
            if self.unreadEvaluationToken == token {
                self.unreadEvaluationTask = nil
                self.unreadEvaluationToken = nil
            }
        }
    }

    /// 群消息只读增量 digest（S17）：本地缓存最大 seq 作为 since 调 pollIncremental；无缓存首次走 pollInitial。
    /// 单飞 + 1s 短 TTL 与私聊 digest 对齐；拉到新消息时合并落盘(群房间打开中由房间维护缓存，不覆盖)，
    /// 供 runChatUnreadCheck 聚合通知与群卡红点共用；不新增定时器。
    func fetchGroupChatDigest(force: Bool = false, maxAge: TimeInterval = 1.0) async -> GroupChatDigest? {
        guard isForeground, !Task.isCancelled else { return nil }
        if !force, let cache = groupDigestCache, Date().timeIntervalSince(cache.at) < maxAge {
            return cache.value
        }
        if let pending = groupDigestTask {
            return await pending.task.value
        }
        let token = UUID()
        let task = Task<GroupChatDigest?, Never> { [weak self] in
            guard let self, self.isForeground, !Task.isCancelled else { return nil }
            let cachedMessages = CacheStore.loadChatMessages(charId: GroupChatService.groupId)
            let since = cachedMessages.map(\.seq).max() ?? 0
            let fetched: [ChatMessage]
            do {
                let response: ChatPollResponse
                if since > 0 {
                    response = try await GroupChatService.pollIncremental(since: since)
                } else {
                    response = try await GroupChatService.pollInitial()
                }
                guard self.isForeground, !Task.isCancelled else { return nil }
                fetched = response.msgs.filter { $0.seq > 0 && $0.isVisibleInChat }
            } catch {
                return nil
            }
            // 再读一次缓存，合并房间期间可能新落盘的行；群房间激活时由房间维护缓存，不覆盖
            let latestCached = CacheStore.loadChatMessages(charId: GroupChatService.groupId)
            let merged = Self.mergedGroupMessages(cache: latestCached, incoming: fetched)
            if !fetched.isEmpty, !self.suppressedChatCharIds.contains(GroupChatService.groupId) {
                CacheStore.saveChatMessages(merged, charId: GroupChatService.groupId)
            }
            let digest = GroupChatService.buildDigest(messages: merged, typingIds: [])
            guard self.isForeground, !Task.isCancelled else { return nil }
            self.groupDigestCache = (digest, Date())
            return digest
        }
        groupDigestTask = (token, task)
        let value = await task.value
        if groupDigestTask?.token == token { groupDigestTask = nil }
        return value
    }

    private static func mergedGroupMessages(cache: [ChatMessage], incoming: [ChatMessage]) -> [ChatMessage] {
        var bySeq: [Int: ChatMessage] = [:]
        for message in cache where message.seq > 0 && message.isVisibleInChat {
            bySeq[message.seq] = message
        }
        for message in incoming where message.seq > 0 && message.isVisibleInChat {
            bySeq[message.seq] = message
        }
        return Array(bySeq.values.sorted { $0.seq < $1.seq }.suffix(CacheStore.chatWindowLimit))
    }

    /// 群聚合通知串行评估：多次群 digest 更新只保留最新快照排队；评估时实时取 suppressed 集合。
    private func scheduleGroupUnreadEvaluation(for digest: GroupChatDigest) {
        pendingGroupDigest = digest
        guard isForeground, groupEvaluationTask == nil, !Task.isCancelled else { return }
        let token = UUID()
        groupEvaluationToken = token
        groupEvaluationTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled, self.isForeground, self.groupEvaluationToken == token {
                guard let next = self.pendingGroupDigest else { break }
                self.pendingGroupDigest = nil
                let suppressed = self.suppressedChatCharIds.contains(GroupChatService.groupId)
                await ChatUnreadNotifier.evaluateGroup(next, suppressed: suppressed)
            }
            if self.groupEvaluationToken == token {
                self.groupEvaluationTask = nil
                self.groupEvaluationToken = nil
            }
        }
    }

    /// GET /api/posts?limit=30 单飞；页面未激活时顺带刷新朋友圈缓存(激活页面自行合并后落盘)。
    func fetchMomentsPosts(force: Bool = false, maxAge: TimeInterval = 1.0) async -> MomentsPostsResponse? {
        guard isForeground, !Task.isCancelled else { return nil }
        if !force, let cache = momentsCache, Date().timeIntervalSince(cache.at) < maxAge {
            return cache.value
        }
        if let pending = momentsTask {
            return await pending.task.value
        }
        let token = UUID()
        let task = Task<MomentsPostsResponse?, Never> { [weak self] in
            guard let self, self.isForeground, !Task.isCancelled else { return nil }
            do {
                let response = try await MomentsService.fetchPosts(limit: CacheStore.momentsWindowLimit)
                guard self.isForeground, !Task.isCancelled else { return nil }
                self.storeMomentsSnapshot(response)
                return response
            } catch {
                return nil
            }
        }
        momentsTask = (token, task)
        let value = await task.value
        if momentsTask?.token == token { momentsTask = nil }
        return value
    }

    private func storeMomentsSnapshot(_ response: MomentsPostsResponse) {
        momentsCache = (response, Date())
        guard !hasActiveModule(.moments) else { return }
        let trimmed = Array(response.posts.sorted { $0.id > $1.id }.prefix(CacheStore.momentsWindowLimit))
        if !trimmed.isEmpty { CacheStore.saveMomentsPosts(trimmed) }
    }

    /// GET /api/stories 单飞；页面未激活时顺带刷新书架缓存。
    func fetchStories(force: Bool = false, maxAge: TimeInterval = 1.0) async -> [StoryBook]? {
        guard isForeground, !Task.isCancelled else { return nil }
        if !force, let cache = storiesCache, Date().timeIntervalSince(cache.at) < maxAge {
            return cache.value
        }
        if let pending = storiesTask {
            return await pending.task.value
        }
        let token = UUID()
        let task = Task<[StoryBook]?, Never> { [weak self] in
            guard let self, self.isForeground, !Task.isCancelled else { return nil }
            do {
                let stories = try await StoryService.fetchStories()
                guard self.isForeground, !Task.isCancelled else { return nil }
                self.storeStoriesSnapshot(stories)
                return stories
            } catch {
                return nil
            }
        }
        storiesTask = (token, task)
        let value = await task.value
        if storiesTask?.token == token { storiesTask = nil }
        return value
    }

    private func storeStoriesSnapshot(_ stories: [StoryBook]) {
        storiesCache = (stories, Date())
        if !hasActiveModule(.stories) { CacheStore.saveStories(stories) }
    }

    /// 调度器/回前台触发的摘要刷新：非前台态或已取消时直接拒绝，避免后台仍发起网络。
    func refreshSummaryInForeground(force: Bool = false, maxAge: TimeInterval = 1.0) async throws -> StateSummaryResponse {
        try await refreshSummary(force: force, maxAge: maxAge, requireForeground: true)
    }

    /// GET /api/state/summary 单飞(天气/值班/纸条等)；保留抛错供首页手动刷新展示错误。
    /// requireForeground=true 时连同 Task 体内都校验前台态；首页首屏/手动刷新可传 false。
    func refreshSummary(force: Bool = false, maxAge: TimeInterval = 1.0, requireForeground: Bool = false) async throws -> StateSummaryResponse {
        guard !Task.isCancelled, (!requireForeground || isForeground) else { throw CancellationError() }
        if !force, let cache = summaryCache, Date().timeIntervalSince(cache.at) < maxAge {
            return cache.value
        }
        if let pending = summaryTask {
            return try await pending.task.value.get()
        }
        let token = UUID()
        let task = Task<Result<StateSummaryResponse, Error>, Never> { [weak self] in
            guard let self, !Task.isCancelled, (!requireForeground || self.isForeground) else {
                return .failure(CancellationError())
            }
            do {
                let value = try await DreamAPIClient.shared.fetchSummary()
                guard !Task.isCancelled, (!requireForeground || self.isForeground) else {
                    return .failure(CancellationError())
                }
                self.summaryCache = (value, Date())
                return .success(value)
            } catch {
                return .failure(error)
            }
        }
        summaryTask = (token, task)
        let result = await task.value
        if summaryTask?.token == token { summaryTask = nil }
        return try result.get()
    }
}

// MARK: - 类型定义

enum SyncTier: Hashable {
    case fast
    case slow
}

enum SyncModule: Hashable {
    case chatList
    case chatRoom(String)
    case meetHome
    case meetRoom(String)
    case moments
    case stories
    case home
}

@MainActor
private final class SyncJob {
    let id: UUID
    let tier: SyncTier?
    let module: SyncModule?
    let interval: TimeInterval
    let action: @MainActor () async -> Void
    var nextDue: Date?
    var isRunning = false
    var rerunRequested = false
    var runTask: Task<Void, Never>?
    var runToken: UUID?
    var waiter: CheckedContinuation<Void, Never>?

    var isInternal: Bool { tier == nil }

    init(
        id: UUID,
        tier: SyncTier?,
        module: SyncModule?,
        interval: TimeInterval,
        action: @escaping @MainActor () async -> Void
    ) {
        self.id = id
        self.tier = tier
        self.module = module
        self.interval = interval
        self.action = action
    }
}
