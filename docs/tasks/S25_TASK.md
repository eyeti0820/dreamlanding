# S25 任务书 — 键盘「完成」工具条移除(三界面统一) + 见面模式长按删本地

## 背景
1) S23 给私聊(ChatView)加了键盘上方「完成」工具条，群聊(GroupChatView)也有同款。主人实测：私聊键盘弹出时该工具条占用键盘上沿、与发送按钮争抢点击区，且「点消息区空白收键盘」手势已覆盖其功能 = 多余。见面模式(MeetRoomView)本就无工具条。故移除私聊+群聊两处，三界面统一为「点空白收键盘」。
2) S18 为私聊/群聊实现了长按气泡→确认→仅本地移除(不触服务器)。见面模式未接入，本任务补齐同款体验。

## 需求 W1 — 移除键盘「完成」工具条(2处)
- ChatView.swift：删除 body 收口的 `.toolbar { ToolbarItemGroup(placement: .keyboard) {...} }` 整块(现约1292-1299行，含 Spacer+Button("完成"))。S23 引入。
- GroupChatView.swift：删除同款整块(现约1095-1102行)。群聊输入框是 UIKit 桥(GroupMentionTextView)，该 SwiftUI 键盘 toolbar 在其上实际从不渲染 = 死码；删除即三界面统一。
- 保留不动：S23 的点空白收键盘手势、scrollDismissesKeyboard、`inputFocused` 相关逻辑。
- 验证：删除后 grep 两文件确认无 `ToolbarItemGroup(placement: .keyboard)` 残留。

## 需求 W2 — 见面模式长按删本地(移植 S18，全本地、服务器零触碰)
数据层 MeetRoomViewModel：
- 新增 `func deleteMessage(seq: Int)`，镜像 ChatView 版(附录A3)：seq>0 → `ChatDeleteStore.add(charId:seq:)`+`messages.removeAll { $0.seq == seq }`+`renderedSeqs.remove`+`freshSeqsThisSession.remove`+`errorBySeq.removeValue(forKey:)`+`retryingSeqs.remove`/`retryGuardPollID.removeValue`(Meet 无 stagger 等字段则跳过)+`CacheStore.saveMeetMessages(messages, charId:)`；seq<=0 乐观行仅内存移除不入表。
- 三处入口加 `ChatDeleteStore.filtering(messages, deletedSeqs: ChatDeleteStore.deletedSeqs(for: charId))` 过滤：
  a) init 缓存秒显(附录A8, cached 一行后)；
  b) loadLatestHistory 云端合并(附录A9)：删过的行不得因云端刷新复活(fetched/cloudVisible/mergedVisible 任一出口生效即可，选定一处并保证语义)；
  c) applyPoll fresh 增量(附录A10)：poll 新到的已删行不得上屏。
  sinceSeq 水位照旧取原始最大 seq，勿因过滤降水位(对齐 ChatView 做法)。
- 复用同一 ChatDeleteStore(同 charId 键)：meet 行与 chat 行经 isVisibleInMeet 天然互斥，两视角无交叉污染，语义=「该消息本地隐藏」。

UI 层 MeetRoomView / MeetMessageRow：
- MeetRoomView 加 `@State private var deleteTarget: ChatMessage?` + `@State private var deleteFeedback = 0`，confirmationDialog 镜像附录A4(标题「删除这条消息？」/正文 message.content 摘要/「仅从本设备移除，不影响对方」语义文案/红色删除按钮+取消)，`.sensoryFeedback(.success, trigger: deleteFeedback)` 挂 body 收口。
- `performDelete(_:)` 镜像附录A6：`vm.deleteMessage(seq:)` + `vm.showToast("已从本地移除")` + `deleteFeedback += 1` + `deleteTarget = nil`(弹窗关闭逻辑)。MeetView 无语音播放态(纯展示)，无需 audio.stop。
- MeetMessageRow 加 `let onRequestDelete: (ChatMessage) -> Void` 参数(附录A11 现签名)，userRow/assistantRow 内容气泡挂 `.contextMenu { deleteMenu }`，deleteMenu=红色「删除」按钮(Label+trash 图标) 调 onRequestDelete(message)(参考附录A5)；系统横幅(MeetSystemBand)不挂菜单。
- 调用点(附录A11, 约2349)传入 `onRequestDelete: { deleteTarget = $0 }`。
- 防遮挡：contextMenu 为系统长按菜单，与 S24 的点空白收键盘 TapGesture 共存(simultaneousGesture 不冲突)。

## 红线
- 改动面仅 ios/DreamLanding/Views/{ChatView,GroupChatView,MeetView}.swift 三文件；server/、ios/DreamLanding.xcodeproj、Services/ 零 diff(ChatDeleteStore 本体一行不动)。
- 8795 服务常驻无 reload：勿重启勿改 server；删除操作仅本地 UserDefaults，绝不调任何服务器删除/撤回接口；模拟器验证时勿发真实消息(可打字不发)。
- 不留调试打印/TODO/注释噪音；不 git commit(主会话统一 commit)。
- 见面模式删除语义与私聊一致：本地隐藏、重启不复活、云端不通知。

## 验收(全部满足)
1. 构建：`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build` 0 error，warning 无新增。
2. swiftc -parse 三文件通过。
3. 模拟器(iPhone 18 Pro, 0403C1A2-2C3E-47DA-ACD9-294A98E88C3C)截图验证：
   a) 私聊+群聊：点输入框弹键盘，键盘上沿无「完成」条；点消息区空白键盘收起(S23 手势仍有效)。
   b) 见面模式：长按气泡→红色删除→确认→气泡消失+toast「已从本地移除」；杀 App 重进见面房，该消息不复现。
   截图存 agent 可控临时目录(dsh 环境 serve-sim 无 node 时用 `xcrun simctl io booted screenshot`)。
4. 残留清理：_dsh_work/dd、截图、log 在验收后全删(保留 git 管理的文书)。
5. 报告：执行完成后写 docs/tasks/S25_DONE.md(做了什么/改动面/验证证据/清理记录)。

## 附录(当前源码基准,行号为编写时快照,执行时以锚文本定位为准)


### A1 ChatView.swift 1288-1302 = W1目标1:键盘工具条(删除对象)
```swift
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
```


### A2 GroupChatView.swift 1088-1106 = W1目标2:同款工具条(死码,删除)
```swift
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
```


### A3 ChatView.swift 1105-1124 = S18 deleteMessage 参考实现
```swift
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
```


### A4 ChatView.swift 1205-1278 = 状态声明+确认弹窗+触感反馈参考(1209-1210 decl,1255-1278 dialog)
```swift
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
```


### A5 ChatView.swift 1824-1843 = deleteMenu(红色删除按钮)参考
```swift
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
```


### A6 ChatView.swift 1860-1896 = contextMenu 挂载参考
```swift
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

```


### A6b ChatView.swift 1650-1664 = performDelete 参考实现
```swift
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

```


### A7 ChatService.swift 692-756 = ChatDeleteStore 完整 API
```swift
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
```


### A8 MeetView.swift 1505-1526 = MeetRoomViewModel init 缓存秒显(过滤点a)
```swift
    private static let latestWindowLimit = CacheStore.meetWindowLimit

    init(digest: ChatDigest, initialScene: String, initialNote: String) {
        self.digest = digest
        self.scene = MeetSceneCatalog.normalizedScene(initialScene)
        self.note = MeetSceneCatalog.normalizedNote(initialNote)
        // 进页先秒显本地见面流缓存(最多 30 条)，run() 并发后台刷新云端最新窗口
        let cached = CacheStore.loadMeetMessages(charId: digest.charId)
        if !cached.isEmpty {
            messages = cached
            renderedSeqs = Set(cached.map(\.seq))
            sinceSeq = cached.last?.seq ?? 0
            errorBySeq = Self.errors(in: cached)
            firstRawSeq = cached.first?.seq ?? 0
            // 缓存满了 30 条说明可能还有更早记录；云端刷新失败后仍可上滑在线翻旧(不入缓存)
            hasMoreHistory = cached.count >= Self.latestWindowLimit
            isSyncing = true
            hadCacheOnEntry = true
        }
    }

    // MARK: 主循环(进入见面 → 历史 → 统一调度器快档 2.5s poll；后台暂停)
```


### A9 MeetView.swift 1735-1800 = loadLatestHistory 云端合并(过滤点b)
```swift
            isInitialLoading = false
            isSyncing = false
        }

        do {
            var fetched = try await ChatService.fetchHistory(
                charId: charId,
                beforeSeq: nil,
                limit: Self.latestWindowLimit,
                mode: "meet"
            )
            let latestRawMax = fetched.map(\.seq).max() ?? 0
            sinceSeq = max(sinceSeq, latestRawMax)

            var lastPageCount = fetched.count
            var rawFirst = fetched.first?.seq ?? 0
            var visibleRows = fetched.filter { $0.isVisibleInMeet }
            var pages = 1
            // 见面行可能被窗口内的 chat 行挤出：首屏自动多翻几页，避免空白误判为没有见面记录
            while visibleRows.isEmpty, fetched.count >= Self.pageSize, rawFirst > 1,
                  pages < 10, !Task.isCancelled {
                let earlier = try await ChatService.fetchHistory(
                    charId: charId,
                    beforeSeq: rawFirst,
                    limit: Self.pageSize,
                    mode: "meet"
                )
                if earlier.isEmpty { break }
                fetched = earlier + fetched
                rawFirst = earlier.first?.seq ?? rawFirst
                lastPageCount = earlier.count
                visibleRows = fetched.filter { $0.isVisibleInMeet }
                pages += 1
                if earlier.count < Self.pageSize { break }
            }
            guard !Task.isCancelled else { return }

            let cloudVisible = fetched
                .filter { $0.isVisibleInMeet && $0.seq > 0 }
                .sorted { $0.seq < $1.seq }

            // 云端可见行覆盖同 seq；保留缓存中更早的可见行补足窗口，并保留本次会话新到的行(防覆盖竞态)
            var bySeq: [Int: ChatMessage] = [:]
            for message in messages
            where message.seq > 0 && message.isVisibleInMeet
                && (message.seq <= latestRawMax || freshSeqsThisSession.contains(message.seq)) {
                bySeq[message.seq] = message
            }
            for message in cloudVisible {
                bySeq[message.seq] = message
            }
            let mergedVisible = Array(bySeq.values.sorted { $0.seq < $1.seq }.suffix(Self.latestWindowLimit))
            let pending = messages.filter { $0.seq <= 0 }
            messages = mergedVisible + pending
            renderedSeqs = Set(mergedVisible.map(\.seq))
            errorBySeq = Self.errors(in: mergedVisible, excluding: retryingSeqs)
            firstRawSeq = rawFirst
            hasMoreHistory = lastPageCount >= Self.pageSize && firstRawSeq > 1
            isTyping = false

            CacheStore.saveMeetMessages(mergedVisible, charId: charId)
        } catch {
            if messages.filter({ $0.seq > 0 }).isEmpty {
                loadFailed = true
            } else if !hadCacheOnEntry {
                showToast("加载见面记录失败")
```


### A10 MeetView.swift 1890-1935 = applyPoll fresh 增量(过滤点c)
```swift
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

        let visible = response.msgs.filter { $0.isVisibleInMeet }.sorted { $0.seq < $1.seq }
        let fresh = visible.filter { !renderedSeqs.contains($0.seq) }
        if !fresh.isEmpty {
            for message in fresh {
                renderedSeqs.insert(message.seq)
                freshSeqsThisSession.insert(message.seq)
            }
            withAnimation(.easeOut(duration: 0.22)) {
                messages.append(contentsOf: fresh)
            }
            sortMessages()
            CacheStore.saveMeetMessages(messages, charId: charId)
        }

        if let lastRaw = response.msgs.map(\.seq).max() {
            sinceSeq = max(sinceSeq, lastRaw)
        }
        if isTyping != response.typing {
            isTyping = response.typing
        }
```


### A11 MeetView.swift 2344-2362 = MeetMessageRow 调用点
```swift

                                    if message.isSystem {
                                        MeetSystemBand(text: message.content)
                                            .id(message.id)
                                    } else {
                                        MeetMessageRow(
                                            message: message,
                                            digest: digest,
                                            tone: tone,
                                            maxBubbleWidth: maxBubbleWidth(for: geometry.size.width)
                                        )
                                        .id(message.id)
                                    }

                                    if message.seq > 0, let error = vm.errorBySeq[message.seq] {
                                        MeetErrorPill(error: error) {
                                            vm.retry(seq: message.seq)
                                        }
                                    }
```


### A11b MeetView.swift 2713-2733 = MeetMessageRow 结构签名
```swift
private struct MeetMessageRow: View {
    let message: ChatMessage
    let digest: ChatDigest
    let tone: MeetCharacterTone
    let maxBubbleWidth: CGFloat

    var body: some View {
        Group {
            if message.isUser {
                userRow
            } else {
                assistantRow
            }
        }
        .padding(.vertical, 7)
    }

    // MARK: 用户

    private var userRow: some View {
        HStack(alignment: .top, spacing: 8) {
```
