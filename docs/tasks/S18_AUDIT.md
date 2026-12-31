# S18 独立审计报告(长按删除消息 · 群聊 + 私聊 · 仅本地)

- 审计日期: 2026-12-31
- 审计身份: 独立审计员(未参与 S18 实现)
- 审计基准: `docs/tasks/S18_TASK.md`、仓库根 `findings_群聊.md`(§2 契约 + §10)、`progress_群聊.md`、`docs/tasks/S18_DONE.md`(执行方自述,逐项实物核验,不轻信)
- 审计约束: 仅写入本报告 `docs/tasks/S18_AUDIT.md`;未改任何源码/文档;未执行 `git add/commit`;未碰后端/服务;未启动、操作或写入模拟器容器(仅用 `simctl get_app_container` 只读核对既有容器缓存/prefs 与 `/tmp/dl_s18_shots` 既有截图文件)
- 实物核验方式: `git diff`/`git status` 逐 hunk 走查 + 调用链/副作用推演 + 独立全新 DerivedData `xcodebuild`(标准 flag,并行一次增量复跑) + 独立重写 `swiftc` 断言(编译真实仓库源码,75 条) + 只读容器状态核对
- 改动总览(`git diff --numstat HEAD`): 源码 3 文件 **+243/-17**(`ChatService.swift` +66/-1、`ChatView.swift` +85/-7、`GroupChatView.swift` +92/-9);文档 `findings_群聊.md` +12、`progress_群聊.md` +23、`task_plan_群聊.md` +2/-1;新增未跟踪 `docs/tasks/S18_TASK.md`、`docs/tasks/S18_DONE.md`;无新源码文件、无 pbxproj 改动
- 总体结论: **FAIL**。W1/W2/W3 功能实现与构建、断言均通过,但存在 **1 项明确红线/范围违约**:任务书红线 3 与本次审计重点 6 要求「聊天列表/群卡/S17 新增代码禁动 / 0 diff」,而执行方修改了群卡模型 `GroupChatCardModel`(`GroupChatView.swift:2559-2590`,3 处调用点 + 新增 9 行 helper),需回退该部分后复审。

---

## 一、逐项审计证据

### 1. W1 `ChatDeleteStore`:范式 / 编解码容错 / 幂等 / removeAll — **PASS**

- 位置与范式:`ChatService.swift:692-750`,紧贴 `ChatReadStore`,采用 `keyPrefix + charId`、`UserDefaults` 注入、纯函数拆分的同构风格;`storageKey(for:) = "dl_chat_deleted_seqs_" + charId`(`:694-696`),私聊为角色 id、群为 `"group"`。
- API 完整:`decodeSeqs(_:)`(`:700`) / `encodeSeqs(_:)`(`:709`) / `inserting(seq:into:)`(`:719`) / `filtering(_:deletedSeqs:)`(`:727`) / `deletedSeqs(for:defaults:)`(`:732`) / `add(charId:seq:defaults:)`(`:737`) / `removeAll(charId:defaults:)`(`:746`)。
- 容错推演:
  - `decodeSeqs` 对 nil / 空串 / 非 JSON / 截断 JSON / 对象 / `null` / 非整型数组 / 混合类型均因 `try? JSONDecoder().decode([Int].self)` 失败返回 `[]`;`[-1,0,5]` 过滤非正值只留 `{5}`;重复值走 `Set` 去重;大整数在 `Int` 范围内正常。
  - `encodeSeqs` 过滤 `<=0`、排序、去重后输出无空格 JSON 升序数组(空集合为 `"[]"`),与容器实际值 `[1688]` / `[1649]` 一致。
  - `inserting` 对 `seq <= 0` 原样返回(乐观 pending 行不入持久);`add` 对 `seq <= 0` 直接 return,已存在则不重复写盘(幂等);损坏存储串时 `deletedSeqs` 返回空,`add` 可重写为干净数组。
  - `removeAll` 只删指定 charId 的键,不影响其他 charId。
- 独立断言覆盖(全过):键名 3 条、decode 容错 12 条、encode 3 条、inserting 4 条、filtering 4 条、持久化/幂等/隔离/大 seq/损坏恢复/removeAll 12 条(共 38 条)。
- 说明:只读核对模拟器容器确认最终 prefs 为 `dl_chat_deleted_seqs_group="[1688]"`、`dl_chat_deleted_seqs_shenxinghui="[1649]"`,与实现/报告一致。

### 2. `isVisibleInChat` 统一防线与副作用范围 — **PASS(附观察项)**

- 实现:`ChatService.swift:197-205`,在原有 meet / mode_evt / `"—— 意识同步"` 判定之后追加 `if seq > 0, ChatDeleteStore.deletedSeqs(for: charId).contains(seq) { return false }`;隐藏表为空时与原语义逐行等价。
- 缓存读写(S15):
  - `CacheStore.loadChatMessages` 保留 `isVisibleInChat` 过滤;隐藏表中的正 seq 在 load 时被剔除,30 条窗口只对可见行生效。
  - `CacheStore.saveChatMessages` 同样过滤,即使调用方传入「未过滤的服务端快照」也不会把隐藏行写回缓存文件(独立断言验证了「先落盘再加入隐藏表」与「加入隐藏表后再保存」两条路径)。
- S17 群 digest / 未读 / 通知:
  - `SyncScheduler.fetchGroupChatDigest`(`SyncScheduler.swift:423-463`)中 `CacheStore.loadChatMessages`、`fetched = response.msgs.filter { isVisibleInChat }`、`mergedGroupMessages` 均经过 `isVisibleInChat` → 隐藏行不会进入合并缓存与 `buildDigest`;`groupDigestCache` 中的 `lastSeq` 回退到上一条可见消息。
  - 独立推演删除最新群消息 1688、本地已读 1688 后的口径:缓存/群 digest `lastSeq=1687`,红点 `max(0,1687-1688)=0`;`GroupUnreadPolicy.notificationDecision(lastSeq:1687, readSeq:1688, ...)` 在无旧键时 `.skip`、有旧键时 `.clear`(不误弹、且撤销旧通知);此后新可见消息 1689 到达时 `lastSeq=1689`、未读=1、通知=1,口径正确。
  - 群卡 `GroupChatCardModel` 的数据源也是 `CacheStore.loadChatMessages`;即使不改 `GroupChatCardModel`,真实缓存行 `char_id="group"` 已被 `isVisibleInChat` 过滤,群卡摘要/未读同样不会展示已删消息(只读核对真实缓存 `charIds=['group']`)。这是第 6 项红线判定的重要事实。
  - 通知私聊通道(`NotificationCoordinator.evaluate`)只消费 `/chars` 服务端 digest,不读消息缓存,不受隐藏表影响;私聊 digest(列表摘要)继续保留服务端预览(任务书禁改列表范围内,已披露)。
- 未读口径:私聊 `ChatReadStore.markRead` 只增不减、`unreadCount` 依据服务端 digest;群房 `runLoop` 的 `knownMax`/`applyInitial`/`applyPoll` `markRead` 均不含隐藏行(见第 3 项),删除消息不会把已读水位回退或制造未读。`isVisibleInChat` 对 `seq<=0` 乐观行不查隐藏表(断言验证 pending 行可见)。
- 观察/边界:
  1. `isVisibleInChat` 每次调用会做一次 `UserDefaults.string` + JSON 解码;缓存读写/轮询 30 条量级开销可忽略,但属于每行 O(1) 重复解码,后续若列表规模变大可考虑进程内缓存(当前非缺陷)。
  2. `isVisibleInChat` 以消息自身 `charId` 查隐藏表;旧缓存若存在 `char_id` 缺失(`""`)的行,不会命中 `"group"`/角色隐藏表(独立断言已复现此行为)。真实容器缓存行均带正确 `char_id`;VM 侧 `ChatDeleteStore.filtering` 显式兜底可覆盖房间/群卡展示,但 `SyncScheduler` 合并与回写仅依赖 `isVisibleInChat`,理论上旧空 charId 群行仍可能进入 digest(未见真实数据,属防御性边界,建议后续在允许改动 CacheStore 时统一用目标 charId 判定)。
  3. 删除最新群消息后 `SyncScheduler` 以可见缓存最大 seq 作为 `since` 每 15s 会重复拉回被隐藏的最新行(再被过滤),功能不复活、只是轻微重复请求;与群房 VM 使用原始 max 水位的口径不同,可与第 3 项观察一并留意。
  4. 通知计数理论边界:若 `notifiedSeq` 停留在被删隐藏行之前,`lastSeq - notifiedSeq` 可能把隐藏行计入 N;正常进群会 `clear` notified 键,实际概率极低。
- 结论:统一防线有效且未误伤私聊未读/通知与群红点,通过。

### 3. Ingestion 过滤完备性与水位口径 — **PASS**

- 群聊(`GroupChatView.swift`):
  - 缓存加载 `init`(`:417-430`):`CacheStore.loadChatMessages` 后再经 `ChatDeleteStore.filtering` 显式过滤,更新 `messages`/`renderedSeqs`,水位 `sinceSeq = cached.map(\.seq).max()`;由于 `CacheStore.load` 已剔除隐藏行,这里的 cached max 实际是可见 max,注释「原始缓存最大 seq」措辞略不精确,但随后 `loadInitial` 先于快档轮询执行并修正水位。
  - `applyInitial`(`:492-530`):`rawMessages` 过滤 `seq>0 && isVisibleInChat && !deleted.contains`;`freshLocal` 同步剔除隐藏 seq;`renderedSeqs=mergedServer`、`freshSeqs=freshLocal`;`sinceSeq = max(rawMessages 原始 max, mergedServer max)`(`:523-525`),包含被隐藏行,满足「sinceSeq 按原始最大 seq 推进避免重拉」。
  - `applyPoll`(`:573-605`):`response.msgs` 过滤隐藏;`renderedSeqs` 去重;隐藏-only 响应不产生 fresh;`sinceSeq` 按 `response.msgs` 原始 max 推进(`:601-603`),即使该 max 是被隐藏行也推进。
  - 重置/回退:`pollOnce` 的 `shouldReloadInitial` 回退分支会清缓存重拉 `loadInitial`;`reloadAfterReset` 见第 5 项。独立断言模拟了「删 1688 → 轮询只回 1688(隐藏) → 无 fresh、水位 1688」「新 1689 + 隐藏 1688 → 仅显示 1689、水位 1689」「重启后缓存无 1688」。
- 私聊(`ChatView.swift`):
  - 初始缓存 `ChatRoomViewModel.init`(`:606-617`):`filtering(cached, deletedSeqs(for: digest.charId))`,`renderedSeqs` 用可见行,`sinceSeq = cached.last?.seq`(同样为已过滤缓存 max;随后 `loadLatestHistory` 用 `cloudMaxSeq = max(fetched 原始 max, cloudVisible max)`(`:755-756`)并 `sinceSeq = max(sinceSeq, cloudMaxSeq)`(`:775`),将水位推到含隐藏行的原始最大 seq 后再进入轮询)。
  - 三个 ingestion 点:`loadLatestHistory`(`:752-785`,对应 ~747)、`loadEarlier`(`:811-828`,对应 ~805)、`applyPoll`(`:873-895`,对应 ~860)均过滤 `isVisibleInChat && !deleted.contains(seq)`;`freshSeqsThisSession` 合并时也排除隐藏(`:764-769`);`applyPoll` 水位 `max(sinceSeq, lastRaw)` 含隐藏原始 max(`:894`)。
  - 独立断言验证:私聊删 1649 后缓存 load/save 均只剩 1648;全量重拉过滤 1649;水位仍为原始 1649;重启/重进不复活。
- 结论:群 3 点 + 私聊 3 点 + 初始缓存全部覆盖,水位推进口径符合 DONE/任务要求;未发现遗漏 ingestion 路径。

### 4. UI 行为:contextMenu / 确认弹窗 / 触觉 / toast / 停播 / pending — **PASS(附观察项)**

- 菜单挂载范围:
  - 群`GroupMessageRow`:`userRow` 的 `userContent` 挂 `.contextMenu`(`GroupChatView.swift:1658`),`assistantRow` 的 `VStack { nameTag; assistantContent }` 挂 `.contextMenu`(`:1729`);`GroupMessageRow` 仅在非系统行渲染(`GroupSystemBand` 分支无菜单),时间胶囊由外层 `GroupChatView` 单独渲染,无菜单。文本/图片/语音均在 `userContent`/`assistantContent` 内,菜单内 `Button(role: .destructive)` + `Label("删除", systemImage: "trash")`(`:1632-1640`)。
  - 私聊`ChatMessageRow`:`systemRow` 无 `.contextMenu`;`userContent`(`ChatView.swift:1854`)与 `assistantContent`(`:1880`)挂菜单;文本/图片/语音路径均在 content 内;时间胶囊在 `ChatRoomView` 外层,无菜单。
- 确认弹窗:两端均为 `confirmationDialog("删除这条消息？", isPresented: Binding(...), titleVisibility: .visible, presenting: deleteTarget)` + destructive「删除」+ cancel「取消」+ message「仅从本地移除」(`GroupChatView.swift:979-993`、`ChatView.swift:1260-1274`);`deleteTarget` 置空回调正常。
- 删除动作:两端 `performDelete` 都先判断 `audio.currentSeq == message.seq` 则 `audio.stop()`,再 `vm.deleteMessage(seq:)`、`vm.showToast("已从本地移除")`、`deleteFeedback += 1`(`GroupChatView.swift:1364-1370`、`ChatView.swift:1644-1650`);`.sensoryFeedback(.success, trigger: deleteFeedback)` 已挂(`GroupChatView.swift:995`、`ChatView.swift:1276`)。`ChatAudioController.currentSeq/stop` 存在且 `stop()` 会取消进度任务/停止 player/清空 currentSeq(`ChatView.swift:2205-2285`)。
- VM 删除:群 `deleteMessage`(`:708-721`)/私聊 `deleteMessage`(`:1107-1124`)对 `seq <= 0` 仅内存 `messages.removeAll`,不写 `ChatDeleteStore`;`seq > 0` 写表 + 移除 messages/renderedSeqs/freshSeqs(私聊还清 errorBySeq/retryingSeqs/retryGuardPollID/staggerSeqs 与 freshSeqsThisSession,群清 freshSeqs)+ `CacheStore.saveChatMessages` 落盘。独立断言验证 pending 不入隐藏表、不持久。
- 执行方模拟器证据核对:只读查看 `/tmp/dl_s18_shots/` 仅保留 3 张(`02_group_menu.png`、`03_group_confirm.png`、`12_private_deleted_toast.png`),容器缓存与隐藏键与 DONE 记录一致;按审计约束未重做模拟器交互,UI 结论基于代码审查 + DONE 日志记录 + 证据文件存在性。
- 观察项:
  1. 群 assistant 的 contextMenu 挂在含 `nameTag` 的 VStack 上,长按显示名也会弹出删除菜单(仍属同一消息,非系统行/时间胶囊;若严格「只挂气泡」可改挂到 `assistantContent`)。
  2. 群房根视图同时存在「重置群聊？」与「删除这条消息？」两个 `.confirmationDialog`(`:971` 与 `:979`);删除弹窗在模拟器已实测,重置确认弹窗未在本次执行中实弹验证(S17 既有功能;`/new` 写端点红线)。建议终验 CHECKLIST 手动打开重置弹窗后取消,确认两个弹窗修饰符互不遮蔽。
  3. 语音/图片气泡的 contextMenu 本轮真数据只删了文本消息;图片/语音路径由代码走查 + 独立断言覆盖(结构上均在同一 content 容器内),建议终验有真实图片/语音行时补一次长按核验。

### 5. 群重置联动:`removeAll("group")` 成功路径 / 失败路径不误清 — **PASS(仅代码+纯逻辑,未实弹 `/new`)**

- `reloadAfterReset()`(`GroupChatView.swift:532-541`)首行 `ChatDeleteStore.removeAll(charId: Self.groupId)`(`:534`),随后清 `pendingImages`、清群缓存、`prependAnchor=nil`、`await loadInitial()`。
- 两条成功路径均汇入该方法:
  - 重置按钮确认弹窗 → `Task { await vm.resetChat() }`(`:971-975`)→ `GroupChatService.reset()` 成功 → `await reloadAfterReset()`(`:723-732`);`catch` 只 toast「重置失败」,不调用 `removeAll`。
  - 用户发送文本 `/new` → `performSend` 收到 `response.isNew == true` → 撤乐观行、清待发图 → `await reloadAfterReset()`(`:657-662`);发送抛错/`seq<=0` 失败分支不走该方法。
- 独立断言:`removeAll(charId:"group")` 后 group 隐藏表为空、1688 重新可见/可入缓存;其他 charId(如 shenxinghui)隐藏表不受影响。
- 说明:因 `/new` 属写端点,执行方与审计均未在模拟器实弹;结论为代码路径 + 纯函数断言覆盖。重置后旧历史按 S16 口径仍会从服务端 `pollInitial` 返回并重新显示(任务书要求清隐藏表),符合预期。

### 6. 私聊零回归:`ChatListView`/群卡/S17 代码 0 diff、markRead/未读口径 — **FAIL(红线 3 / 群卡被改)**

- **通过部分**:
  - `ChatView.swift` diff hunk 全部位于 `ChatRoomViewModel`/`ChatRoomView`/`ChatMessageRow`(`@@ -608` 起、`@@ -1174` 起、`@@ -1744` 起),`ChatListView`/`ChatListViewModel`/私聊 digest 行及 S17 群深链分支 **0 diff**;私聊 `ChatRoomViewModel` 仅加过滤/删除点,原有排序、去重、`markRead`、未读/通知语义未改。
  - 私聊 `markRead` 调用点(`:640/:784/:887/:1091`)未改;`ChatReadStore` 未改;私聊列表摘要仍来自服务端 `/chars` digest(按禁改范围保持原样,已披露);删除私聊消息不会降低已读水位或改变未读计数。
  - 禁改 6 文件 `MeetView.swift`/`ContentView.swift`/`HomeView.swift`/`NotificationCoordinator.swift`/`SyncScheduler.swift`/`CacheStore.swift` 及 pbxproj 均 0 diff。
- **违约部分(需返工)**:
  - 任务书红线 3 明确:`ChatView.swift` 仅允许改气泡行/`ChatRoomViewModel`/初始缓存加载,「**聊天列表/群卡/S17新增代码禁动**」;本次审计重点 6 明确要求「`ChatListView`/群卡/S17 代码 0 diff」。
  - 实际 `git diff -- ios/DreamLanding/Views/GroupChatView.swift` 在 `GroupChatCardModel` 处有 3 个修改 hunk + 9 行新增 helper(`GroupChatView.swift:2559-2590`):`reloadFromCache`/`refresh` 的三处 `CacheStore.loadChatMessages` 被替换为 `Self.visibleCachedMessages()`,并新增私有静态 helper 调用 `ChatDeleteStore.filtering`。`GroupChatCardModel` 是 S16/S17 群卡代码(读缓存 → `buildDigest` → `syncUnread`),属于「群卡/S17 新增代码」禁改范围,不是本次允许改动的 W2 房间 VM/气泡行。
  - 该改动对功能并非必要:`isVisibleInChat` 已统一在 `CacheStore.loadChatMessages` 内剔除隐藏行(真实缓存行 `char_id="group"`,只读容器已确认),群卡沿用原 `CacheStore.loadChatMessages` 即不会展示已删消息;额外 helper 仅对理论上的旧空 `char_id` 行有防御作用。因此回退 `GroupChatCardModel` 3 个 hunk + 删除 `visibleCachedMessages` 不会破坏删除不复活/群卡正确性。
  - 执行报告 `S18_DONE.md` 红线自查写「`ChatListView`/群卡 section/S17 深链代码 0 diff」(`:91`),但同文件交付物(`:24`)也承认「`GroupChatCardModel` 读缓存时过滤隐藏 seq」;实际 diff 证明群卡模型确有改动,自查表述与红线要求不一致。回退后需同步修正 `S18_DONE.md`、`findings_群聊.md §10`、`progress_群聊.md` 中「群卡过滤」表述,并重跑构建/断言。
- 结论:**FAIL**。此项违反红线「违者返工」,是本次唯一需返工项。

### 7. 独立构建 — **PASS**

- 标准命令(全新 DerivedData `/tmp/dl_s18_audit_dd`,未清干净目录,`OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` 单引号内合法参数):
  ```
  cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
    -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath /tmp/dl_s18_audit_dd CODE_SIGNING_ALLOWED=NO \
    OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  ```
- 结果:首次 exit **0**,`** BUILD SUCCEEDED **`,error 计数 **0**;同 DerivedData 第二次增量复跑亦 exit 0 / `** BUILD SUCCEEDED **`。日志确认 `ChatService.swift`、`ChatView.swift`、`GroupChatView.swift` 双架构编译,构建参数中 `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`。
- warning:原始日志 `warning:` 行 **36** 行,与 S16/S17 基线一致;全部来自既有 4 文件(`PickupCodeParser.swift` 6、`ShiftOCRParser.swift` 6、`SignalCollector.swift` 4、`SettingsView.swift` 2,含诊断上下文共 36 行),改动 3 文件 **0 warning**,无新增告警。
- 清理:审计构建目录/日志已删除并确认不存在。

### 8. 断言复跑(独立重写 ≥30 条,含删后 digest/未读推演) — **PASS**

- 方法:自写 `/tmp/dl_s18_audit_test/main.swift`,与仓库真实 `ChatService.swift`、`GroupChatService.swift`、`CacheStore.swift`、`StoryService.swift`、`MomentsService.swift`、`AppBranding.swift`、`DreamModels.swift` 用 `xcrun swiftc` 编译为独立可执行;`CFFIXED_USER_HOME=/tmp/dl_s18_audit_home` 隔离 UserDefaults/缓存。不采信执行方 45 条结论。
- 结果:**`S18_AUDIT_ASSERTIONS passed=75 failed=0`**,退出码 0。
- 覆盖(超过 30 条,含删后 digest/未读推演):
  - W1 键名 3、decode 容错 12、encode 3、inserting 4、filtering 4、add/幂等/隔离/大 seq/损坏恢复/removeAll 12(共 38 条)。
  - `isVisibleInChat`:正常/meet/mode_evt/意识同步回归、群与私聊 charId 隔离、pending 可见、同一 seq 跨角色不误伤、旧空 charId 边界(明确观测到 `isVisibleInChat` 不命中而显式 filtering 命中)。
  - 缓存统一防线:先落盘后加隐藏、先加隐藏后保存、`CacheStore.load/save` 均剔除隐藏、群 digest 回退到可见末条且预览不含已删文本、私聊缓存 1649 剔除、pending 不落盘。
  - 删后 unread/通知:`lastSeq=1687` + read=1688 → unread 0 / 无键 `.skip` / 有旧键 `.clear`;隐藏-only 轮询不推进 digest;新可见 1689 → digest 1689、unread 1、notify(1);`notifiedSeq=1688` 时 notify(1);重置 `removeAll` 后旧历史恢复可见可入缓存;编码回环后缓存消息仍受隐藏表判定。
- 清理:测试源码/可执行/隔离 home/modulecache 全部删除并确认不存在。

### 9. 红线:server/ 与禁改 6 文件零 diff / 无 deleteAttachment 或写端点新增 / 写端点零实弹 / 仓库无临时残留 — **PASS(第 6 项群卡违约另计)**

- `git diff --name-only HEAD -- server` = 空;`server/` 零改动。
- 禁改 6 文件 + pbxproj:`MeetView.swift`、`ContentView.swift`、`HomeView.swift`、`NotificationCoordinator.swift`、`SyncScheduler.swift`、`CacheStore.swift`、`project.pbxproj` 均 0 diff(逐文件 `git diff --stat` 为空)。
- diff 审核:`git diff -- ios` 新增行无 `deleteAttachment`、`sendMessage`、`uploadImage`、`reset(`、`setMode`、`retry(`、`POST`、`/api/` 等调用(仅注释出现「/new 成功后联动调用」);既有 `deleteAttachment` 6 处(私聊 3/群 3)原样未动,均为原有托盘撤回/孤儿清理路径。本地删除路径只写 `ChatDeleteStore` 与 `CacheStore`。
- 写端点零实弹:代码路径审查确认删除按钮只走 `vm.deleteMessage` 本地逻辑;执行方 `s18_dsh.log` 记录仅长按/确认/导航/只读 GET,无发送/上传/重置触发;审计未启动模拟器。无法从仓库还原全部网络历史,结论基于代码静态审查 + 日志记录。
- 仓库残留:`git status --porcelain=v1 -uall` 仅预期交付物(3 源码 + `findings_群聊.md`/`progress_群聊.md`/`task_plan_群聊.md` + 未跟踪 `docs/tasks/S18_TASK.md`/`S18_DONE.md`);无临时脚本/日志/截图进入仓库;`s18_dsh.log` 保留且被 `.gitignore` 忽略;`s18_audit.log` 为本次审计会话 harness 自身日志(非执行方残留,按约束未删)。
- 临时物核验:`/tmp/dl_dd_s18*`、`/tmp/dl_s18_test`、`/tmp/dl_s18_home`、`/tmp/dl_s18_modulecache`、`/tmp/dl_s18_build*.log` 均不存在;`/tmp/dl_s18_shots` 仅 3 张证据截图(`02_group_menu.png`/`03_group_confirm.png`/`12_private_deleted_toast.png`)。执行方文档/源码与容器只读状态相互吻合。

---

## 二、观察项(给终验 CHECKLIST 输入)

1. **[返工项/阻塞] 回退群卡改动**:按红线 3 恢复 `GroupChatView.swift` 中 `GroupChatCardModel`(`:2559-2590`)至 HEAD(去掉 `visibleCachedMessages` 与 3 处调用替换)。`isVisibleInChat` 统一防线已保证 `CacheStore.loadChatMessages` 剔除隐藏行,群卡摘要/红点仍正确;同时修正 `S18_DONE.md`、`findings_群聊.md §10`、`progress_群聊.md` 中「群卡展示层过滤」描述,再重跑构建与断言。
2. **两个 `confirmationDialog` 共存**: `GroupChatView` 根视图同时挂载重置/删除两个弹窗;删除弹窗已实测,建议终验时只打开重置确认弹窗(不点重置、不触发 `/new` 写端点)后取消,确认 S17 重置入口未被遮蔽。
3. **群 assistant 菜单范围**: 目前 contextMenu 同时覆盖显示名 `nameTag` 与气泡;如需严格「仅气泡」,将 `.contextMenu` 从 `VStack` 移挂到 `assistantContent`。
4. **语音/图片菜单真机核验**: 结构上已覆盖文本/图片/语音,但本轮真数据仅删文本;建议终验在有真实图片/语音行时补一次长按菜单/确认/停播(若删正在播放语音)验证。
5. **`isVisibleInChat` 兼容边界**: 旧缓存 `char_id==""` 行不命中隐藏表(依赖 VM 显式 filtering);`SyncScheduler` 合并/通知与新模型判定仅依赖 `isVisibleInChat`。当前真实缓存均带 `char_id`,非阻塞;后续若允许改 CacheStore 可按目标 charId 统一过滤。
6. **群删除最新后调度器重复拉取**: 群房关闭时 `SyncScheduler` 以可见缓存 max 为 `since`,每 15s 会拉回隐藏的最新行再过滤;不复活但可优化为读取隐藏表原始水位(需在允许改动的文件范围内设计)。
7. **私聊列表摘要**: 仍显示服务端 digest 中已删消息预览(任务书禁改列表,已披露);若产品终验要求列表同步隐藏,需另立任务书放开 `ChatListView`。
8. **隐藏表生命周期**: `ChatDeleteStore` 仅群 `/new`/重置成功清空;私聊隐藏表无清理入口且随 seq 累积;若未来后端清库/seq 重置,旧隐藏 seq 可能误伤新消息(另 `shouldReloadInitial` 回退路径未清隐藏表),建议后续评估重置/清库联动或版本化迁移。
9. **可重复测试固化**: 执行方 45 条与本次 75 条断言均在 `/tmp` 并已清理;可按 S17 审计观察项固化纯逻辑测试脚本/XCTest(注意本切片交付物无新源码约束)。
10. **留痕说明**: 本次未启动/操作模拟器,仅只读核对容器 prefs/缓存与 3 张既有截图;模拟器交互过程依赖 `s18_dsh.log` + `S18_DONE.md` 记录,UI 像素/触觉未独立复验。

---

## 三、PASS/FAIL 总表

| # | 审计项 | 结果 | 关键证据/备注 |
|---|--------|------|---------------|
| 1 | W1 `ChatDeleteStore`:范式/编解码容错/幂等/removeAll/charId 隔离 | **PASS** | `ChatService.swift:692-750`;W1 组 38 条独立断言;容器 prefs `[1688]`/`[1649]` |
| 2 | `isVisibleInChat` 统一防线及缓存/digest/未读/通知副作用推演 | **PASS** | `ChatService.swift:197-205`;CacheStore/SyncScheduler 均经其过滤;删最新 1688 后 digest 1687/unread 0/不误弹;新 1689 正常;观察项见二.5-6 |
| 3 | ingestion 过滤完备性(群 3 点 + 私聊 3 点/缓存)与水位口径 | **PASS** | `GroupChatView.swift:417-430,492-530,573-605`;`ChatView.swift:606-617,752-785,811-828,873-895`;原始 max 水位含隐藏行 |
| 4 | UI:contextMenu 范围/确认弹窗/触觉/toast/停播/pending 内存删除 | **PASS(附观察)** | `GroupChatView.swift:979-995,1364-1370,1632-1640,1658,1729`;`ChatView.swift:1260-1276,1644-1650,1854,1880`;真机仅文本实删;两弹窗共存待终验 |
| 5 | 群重置联动 `removeAll("group")`:确认路径/send `/new` 成功路径/失败不误清 | **PASS** | `GroupChatView.swift:532-541,657-662,723-732,971-975`;未实弹 `/new`,独立断言 removeAll 恢复可见且隔离 charId |
| 6 | **私聊零回归:`ChatListView`/群卡/S17 代码 0 diff;markRead/未读口径** | **FAIL** | **`GroupChatCardModel`(`GroupChatView.swift:2559-2590`)被改 3 处 + 新增 9 行 helper,违反红线 3「群卡/S17 新增代码禁动」与审计 0 diff 要求**;私聊列表/markRead/未读本身无回归;需回退该部分 |
| 7 | 独立构建:标准 flag / 0 error / warning 36 基线 / 改动 3 文件 0 warning | **PASS** | xcodebuild exit 0 两次(含增量),`BUILD SUCCEEDED`;error 0;warning 36 行仅既有 4 文件;改动 3 文件 0 warning |
| 8 | 独立断言复跑(重写 ≥30,含删后 digest/未读推演) | **PASS** | 真实源码独立 `swiftc`;75/75 passed,0 failed;覆盖 W1 边界/缓存/水位/reset/未读通知 |
| 9 | 红线:server/禁改 6 文件/pbxproj 0 diff;无 deleteAttachment/写端点新增;写端点零实弹;无临时残留 | **PASS** | `git diff` 逐项为空;diff 无写调用;仓库仅预期交付物;`s18_dsh.log` 保留、`/tmp/dl_s18_shots` 3 张;（红线中群卡部分见第 6 项） |

**最终结论:8 PASS / 1 FAIL(第 6 项),总评 `FAIL` — 需回退群卡 `GroupChatCardModel` 改动(并同步修正文档)后复审;其余功能、构建、断言与红线项均通过。**

审计过程未修改任何源码/需求/执行文档;未执行 `git add/commit`;未碰后端/服务;未启动/操作/写入模拟器;仅新增本报告 `docs/tasks/S18_AUDIT.md`;审计用 `/tmp` 构建、测试与隔离域产物已全部清理。
