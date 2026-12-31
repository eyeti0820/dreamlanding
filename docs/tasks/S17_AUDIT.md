# S17 独立审计报告(群未读红点 + 通知聚合 + 主页入口)

- 审计日期: 2026-12-31
- 审计身份: 独立审计员(未参与 S17 实现)
- 审计基准: `docs/tasks/S17_TASK.md`、仓库根 `findings_群聊.md`(§2 契约 + §8 + §9)、`docs/tasks/S17_DONE.md`(执行方自述,逐项实物核验,不轻信)
- 审计约束: 仅写入本报告 `docs/tasks/S17_AUDIT.md`;未改任何源码/文档;未执行 `git add/commit`;未碰后端/服务;模拟器视觉验收按任务要求不重做,以 S17_DONE 截图记录 + 代码审查替代并注明
- 实物核验方式: 逐项代码走查 + `git diff`/`git status` + 独立全新 DerivedData `xcodebuild`(含文末 flag 异常复核) + 独立 `swiftc` 自测(编译真实仓库源码执行) + 两个会话日志/截图存在性/拼接痕迹核验
- 源码改动总览(`git diff --numstat`): 6 个 Swift 文件 **+383 / -10**,无新增源码文件、无 pbxproj 改动;`DreamLandingApp.swift` diff = 0;文档改动/新增符合 W8

---

## 一、逐项审计证据

### 1. W1 群已读:GroupChatView markRead 四处时机 / ChatReadStore charId=group / 首次 seed — **PASS**

- `ChatReadStore` 以 `charId` 拼接键:`ChatService.swift:649-653` `keyPrefix + charId`;`GroupChatService.groupId = "group"`(`GroupChatService.swift:10`)→ 存储键 `dl_chat_read_seq_group`。
- 进室口径对齐私聊:`GroupChatView.swift:428-438` 在首次 `hasLoadedOnce` 时取 `knownMax = max(sinceSeq, 缓存 messages 最大 seq)`,有水位则 `seedIfNeeded(charId:"group", lastSeq:knownMax)` + `markRead(seq:knownMax)`,随后无条件 `ChatUnreadNotifier.clear(charId:"group")`。私聊对照 `ChatView.swift:631-637`(任务书 620 口径)同样是进室 `markRead + clear`。
- 初始渲染口径:`GroupChatView.swift:487-518` 在 `applyInitial` 合并云端/本地行后,`mergedServer.last?.seq` 非空则 `markRead(charId:"group", seq:lastVisible)`(`:515-517`),对应私聊 `ChatView.swift:772-774`(任务书 758 口径)。
- 增量渲染口径:`GroupChatView.swift:559-589` 在 `applyPoll` 仅对真正新增的 `fresh` 行保存缓存并以 `fresh.map(\.seq).max()` 调 `markRead`(`:581-583`),对应私聊 `ChatView.swift:860-873`(任务书 857 口径)。
- 实时发送口径:`GroupChatView.swift:678-680` 发送成功拿到 `realSeq` 后 `ChatReadStore.markRead(groupId, seq:realSeq)`,对应私聊 `ChatView.swift:1075-1076`(任务书 1061 口径);`markRead` 本身只增不减(`ChatService.swift:671-677`)。
- 首次 seed 防历史轰炸:进室用缓存 knownMax seed;无缓存时 `applyInitial` 直接 `markRead` 到服务端末条;服务层 `GroupChatService.unreadCount(lastSeq:defaults:)`(`GroupChatService.swift:178-182`)与 `evaluateGroup`(`NotificationCoordinator.swift:197`)也先 `seedIfNeeded(current lastSeq)`;`ChatReadStore.unreadCount` 无已读基线返回 0(`ChatService.swift:680-683`)。
- 独立自测覆盖(真实 `ChatReadStore` / `GroupChatService.swift` 编译执行):存储键、首次 seed=lastSeq、seed 不覆盖、markRead 递增不递减、负值 clamp、无缓存不播种、清零后为 0;全过。

### 2. W2 通知聚合:evaluateGroup 独立通道 / 私聊 evaluate/clear 零改动 — **PASS**

- `git diff --numstat -- ios/DreamLanding/Services/NotificationCoordinator.swift` = **72 / 0**,`git diff -U0` 仅有 `@@ -179,0 +180,72 @@` 纯新增 hunk,无任何删除/修改行;既有 `clear(charId:)`(`:110-115`)与 `evaluate(_:suppressedCharIds:)`(`:120-179`)原样保留。
- 群独立入口:`NotificationCoordinator.swift:183` `groupTitle = "相亲相爱一家人"`;`:191-251` `static func evaluateGroup(_ digest: GroupChatDigest, suppressed: Bool) async`。
- 文案/通道/深链:
  - title `相亲相爱一家人`(`:183, :231`);
  - body `有 \(count) 条新消息`(`:232`,任务书口径);
  - identifier 复用既有前缀 `chat-unread-`(`:90-97`),以 `charId="group"` 传入(`:193, :211`)→ `chat-unread-group`,与私聊 identifier 独立;
  - `threadIdentifier = threadIdentifier`(`:234`),实际为 `chat-unread`(与私聊同 thread;任务书未要求独立 thread,仅要求 identifier 独立);
  - `userInfo["deep_link"] = "dreamlanding://chat?char_id=\(encodedCharId)"`(`:235-241`),对 group 即 `dreamlanding://chat?char_id=group`,并同时写 `char_id`。
- notified 键结构:`notifiedCountKey(for: "group")` / `notifiedSeqKey(for: "group")`(`:199-200`,前缀 `:91-92`)→ `dl_chat_notified_unread_group` / `dl_chat_notified_seq_group`;投递成功写 count 与 `digest.lastSeq`(`:244-246`);投递失败不写(`:247-249`),下次重试。
- 决策/清零/抑制:`:197` 先 seed 当前水位;`:204-210` 调 `GroupUnreadPolicy.notificationDecision`;`.clear`(`:216-220`)撤销 pending/delivered 并清两键;`.updateBaseline`(`:221-226`)抑制时不投递、撤旧通知并推进基线与计数;`.notify` 走 `NotificationGate.ensureAuthorization()` 与取消检查(`:227-249`)。
- 首见不轰炸历史:`evaluateGroup` 先 `seedIfNeeded(charId:"group", lastSeq:digest.lastSeq)` → `unread=0` → `.skip`(无旧键)或 `.clear`(有旧键),不会对历史消息发通知。
- 独立自测覆盖 policy 的首次 N、后续 N=`lastSeq-notifiedSeq`、同水位/回退 skip、clear 优先于 suppressed、suppressed updateBaseline 等;见第 6 节。

### 3. W3 接线:runChatUnreadCheck 追加群 digest / 私有缓存语义 / 群开着抑制 — **PASS**

- `git diff --numstat -- SyncScheduler.swift` = **98 / 0**,纯新增;既有 `fetchChatDigests(force:maxAge:)`(`SyncScheduler.swift:371-398`)与 `scheduleUnreadEvaluation`(`:401-418`)逐行未改,原有单飞/TTL/缓存语义保持不变。
- 追加顺序:`runChatUnreadCheck`(`:350-357`)先 `_ = await fetchChatDigests(force: true)`(私聊原逻辑),再 `guard !Task.isCancelled`,随后 `fetchGroupChatDigest(force: true)` 并 `scheduleGroupUnreadEvaluation`。未新增定时器,只复用既有 15s 内部 job(`:55-58`)。
- 群只读增量:`fetchGroupChatDigest`(`:423-464`)以本地群缓存最大 seq 为 since(`:434-435`),`since>0` 走 `GroupChatService.pollIncremental(since:)`,否则首次 `pollInitial()`(`:439-443`);仅 `isForeground`(`:424, :433`);单飞 `groupDigestTask`(`:428-430, :460-462`) + `groupDigestCache` 1s TTL(`:34-35, :425-427`);拉回结果与二次读取的最新缓存按 seq 合并去重并 `suffix(CacheStore.chatWindowLimit)`(`:450-451, :466-475`)。
- 群房激活不覆盖缓存:`fetched` 非空且 `!suppressedChatCharIds.contains("group")` 才写缓存(`:452-454`);群房由自身 VM 维护缓存。
- 群开着不弹通知:`GroupChatView.swift:444` 用 `runPeriodicJob(tier:.fast, module:.chatRoom(Self.groupId))`;`SyncScheduler.suppressedChatCharIds`(`:161-172`)会把 `.chatRoom("group")` 的 `"group"` 纳入集合;群评估任务在评估当下实时读取该集合(`:488`),传给 `evaluateGroup`。`GroupUnreadPolicy` 在 unread>0 + suppressed 时返回 `.updateBaseline(seq:lastSeq, count:unread)`(`GroupChatService.swift:159-160`),`evaluateGroup` 不投递、撤销旧通知并推进基线(`NotificationCoordinator.swift:221-226`);即**跳过通知但更新基线**。
- 串行/最新快照:`scheduleGroupUnreadEvaluation`(`:478-496`)用 `pendingGroupDigest` + `groupEvaluationTask` + token 单飞,循环取最新快照;切后台在 `stopForegroundPolling` 取消并清空(`:238-241`),在 `cancelModuleTasks` 取消群 digest task/cache(`:249-251`)。
- 说明:群房 `runPeriodicJob` 要等 `loadInitial` 成功后注册(`GroupChatView.swift:440-446`),在进入房间后的首拉网络窗口内 `suppressedChatCharIds` 暂不含 `"group"`;此为与私聊 ChatRoomView 相同的既有窗口,见观察项,非本次实现新增缺陷。

### 4. W4 群卡红点:buildDigest → unread 显示链路 / 阈值与满格 — **PASS**

- 数据链:`GroupChatService.buildDigest(messages:typingIds:)`(`GroupChatService.swift:67-85`)取 max seq / preview / lastTs;`GroupChatCardModel.reloadFromCache`(`GroupChatView.swift:2485-2489`)从真实 `CacheStore.loadChatMessages("group")` 重建 digest 并 `syncUnread`;`refresh`(`:2491-2507`)在 typing 拉取后再次读取最新缓存重建 digest 与 unread;`syncUnread`(`:2509-2512`)调 `GroupChatService.unreadCount(lastSeq:)` → `ChatReadStore` 计算 `max(0,lastSeq-readSeq)` 并首次 seed。
- 展示链:`GroupChatCardSection`(`:2528-2549`)把 `model.unread` 传给 `GroupChatCardRow`(`:2536`);行内 `:2608-2616` 在 `unread > 0` 显示 `GroupUnreadBadge`、否则显示 chevron;`GroupUnreadBadge`(`:2456-2470`)使用 `GroupPalette.badgeRed`(`:194` = `#FA5151`),11pt semibold、白字、`padding(.horizontal,5)`、`minWidth/minHeight 18`、Capsule。
- 与私聊行对齐:`ChatView.swift:495-541` 的 `ChatDigestRow` 同样 11pt semibold / 白字 / ≥18 胶囊 / `#FA5151`(`:523-531`),阈值同为 `unread > 99 ? "99+" : "\(unread)"`(`:524` 对照 `GroupChatView.swift:2460`),即 0 隐藏、1...99 原数、≥100 显示 `99+`。
- 无障碍:群卡整体 `accessibilityText` 含「N 条未读」(`:2551-2563`),行内 badge 设 `accessibilityHidden(true)`(`:2609-2611`)避免重复朗读;主页卡同样由父级 label 含未读数(`HomeView.swift:596-600`)。
- 刷新频率:保留 S16 的 15s `runPolling`(`:2514-2525`)与 `scenePhase` active 驱动(`:2544-2548`),未新增定时器。

### 5. W5 主页入口:HomeView bento 卡 + HomeRoute + 直推 GroupChatView + 深浅色 — **PASS**

- 路由:`HomeView.swift:20-24` 新增 `HomeRoute.groupChat`;`:103-112` `navigationDestination(for: HomeRoute.self)` 新增 `case .groupChat: GroupChatView()` 直推房间页。
- 入口卡:`HomeView.swift:87` 将 `groupChatBentoCard` 放在首页卡片流;`:555-594` 以 `NavigationLink(value: HomeRoute.groupChat)` 包裹 `GroupCollageAvatar(size:48)` + 标题「相亲相爱一家人」+ 副题「和五个角色一起聊天」+ 可选红点 `GroupUnreadBadge` + chevron,`homeCard(color: DreamTheme.bentoMint, cornerRadius: 24)`;对上 `accessibilityIdentifier("home-group-chat")` 与未读 label。
- 红点数据源与刷新:`:35, :603-605` `groupUnread = GroupChatService.cachedUnreadCount()`(只读本地缓存、无缓存返回 0、不额外轮询);`:114-118` 仅在 `onAppear`、`scenePhase == .active`、`route` 变化时刷新,符合「不为此加轮询」。
- 深浅色适配代码存在:`DreamTheme.swift:104-108` `bentoMint` 与 `:116-120` `bentoInkText` 均为 `UIColor { traits in traits.userInterfaceStyle == .dark ? ... : ... }` 动态色;`homeCard` 造型 `DreamTheme.swift:458-460`;badge 为固定 `#FA5151`/白字,与私聊一致。S17_DONE 记录浅/深色截图存在(`/tmp/dl_s17_shots/01_home_light.png`、`02_home_dark.png`),本轮按要求未重做视觉验收。

### 6. GroupUnreadPolicy 纯函数:边界 / skip / 清零 / updateBaseline — **PASS**

- 定义:`GroupChatService.swift:126-132` `GroupUnreadDecision`;`:134-174` `GroupUnreadPolicy`。
- 红点:`unreadCount`(`:136-139`)`readSeq == nil → 0`,否则 `max(0, lastSeq - readSeq)`;负值/read 超前均 clamp 到 0。
- 决策顺序(`:146-172`):① `lastSeq <= 0 → skip`;② `unread <= 0` 时存在 notifiedCount/notifiedSeq 任一键 → `clear`,否则 `skip`(优先于 suppressed);③ `suppressed` 且 unread>0 → `updateBaseline(seq:lastSeq, count:unread)`;④ 存在 notifiedSeq 且 `lastSeq <= notifiedSeq` → `skip`(同水位/回退不重复);⑤ N:有 notifiedSeq 取 `lastSeq-notifiedSeq`,无则取 `unread`;`count <=0 → skip`。
- 服务层封装:`:178-182` `unreadCount` 先 `seedIfNeeded` 再求差(`lastSeq<=0` 直接 0 且不写基线);`:185-189` `cachedUnreadCount` 取本地缓存 max seq 后复用。
- 独立自测(见第 8 节)覆盖:unread 边界、notificationDecision 全分支(含 `lastSeq<=0`、nil 基线、未读归零清键、仅 count/seq 键、抑制 updateBaseline 与同水位优先级、N=unread / delta、清零)、真实 ChatReadStore 语义、服务层首见/追加/归零/回退、真实 CacheStore 空/首见/新增/清零/35→30 窗口、buildDigest 链路;全部通过(共 76 断言)。

### 7. 构建:独立重跑 xcodebuild / warning 基线 / 清理 — **PASS(附 flag 指令缺陷注记)**

- **收尾/审计指令给出的 `OTHER_SWIFT_FLAGS` 字面串原样执行 → exit 65 / BUILD FAILED**:
  - 命令(全新 DerivedData `/tmp/dl_dd_s17_audit_bad`):`xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s17_audit_bad CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='(XMXt9lAdg 5rKVsF3h2F2Iqf/D7C4v2Zp1P78o4p66rGAwLJ3Rm2694 = -DIWZUIB -suppress-warnings)' build`
  - 实际结果:exit 65;SwiftDriver 在 `DreamLandingWidgetExtension`(arm64 / x86_64)均报 `error: Driver threw unknown argument: '-suppress-warnings)' without emitting errors.`;该串含 `(`、`=` 及其他非法 driver token,不是合法 Swift 编译参数。S17_DONE 已如实记录此异常,非隐瞒。
- **改用仓库既有标准 workaround flag 独立复验(全新 DerivedData `/tmp/dl_dd_s17_audit`)**:
  ```
  /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
    -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath /tmp/dl_dd_s17_audit CODE_SIGNING_ALLOWED=NO \
    OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  ```
  - 结果:exit **0**,日志尾部 `** BUILD SUCCEEDED **`,error 计数 **0**;随后同 DerivedData 再跑一次增量 build 亦 exit 0 / BUILD SUCCEEDED。
  - 编译覆盖:日志中 `SwiftCompile normal x86_64/arm64` 均包含本次 6 个改动文件(`GroupChatService.swift`、`GroupChatView.swift`、`ChatView.swift`、`HomeView.swift`、`SyncScheduler.swift`、`NotificationCoordinator.swift`)。
  - warning:原始日志 `warning:` 行 **36** 行 = 18 条源码告警(仅 S16 既有 4 文件,每文件双架构:PickupCodeParser 3×2、ShiftOCRParser 3×2、SignalCollector 2×2、SettingsView 1×2)+ 18 行诊断上下文;与 `S16_AUDIT.md:115` 记录的 36 行基线一致;6 个改动文件 **0 warning**。
- 清理:审计生成的 `/tmp/dl_dd_s17_audit*`、`/tmp/dl_s17_audit_*` 构建/自测/缓存/日志均已删除并逐项确认不存在;仅保留执行方 `/tmp/dl_s17_shots/` 证据(仓库外)。
- 结论说明:构建实质指标(0 error、36 行既有 warning、改动文件 0 warning、可增量构建)达标;但「原样使用收尾/审计指令给出的 flag 串」不可执行,后续派单应统一使用 `findings_群聊.md §6` 标准模板,且 `-suppress-warnings` 会掩盖 warning 基线比对,不应使用。

### 8. 断言复跑 / 模拟器视觉验收替代 — **PASS**

- **独立断言(前会话 61 断言不采信,重写新测试)**:
  - 方法:新建 `/tmp/dl_s17_audit_test/main.swift`,与真实仓库源码 `ChatService.swift`、`GroupChatService.swift`、`CacheStore.swift`、`AppBranding.swift`、`DreamModels.swift`、`StoryService.swift`、`MomentsService.swift` 用 `swiftc` 编译为 macOS 独立可执行;运行时 `CFFIXED_USER_HOME=/tmp/dl_s17_audit_home` 隔离 CacheStore/UserDefaults。
  - 结果:**`AUDIT_SELFTEST passed=76 failed=0`**,退出码 0。
  - 覆盖:GroupUnreadPolicy/unread 边界、notificationDecision 全分支(首次 N、delta N、同水位/回退、clear 优先、抑制 updateBaseline、仅 count/seq 状态、nil 基线等)、ChatReadStore 键/seed/markRead/只增不减/负值/清零、GroupChatService.unreadCount 首见与追加及回退、cachedUnreadCount 空缓存不播种、真实 `CacheStore` 5 条首见=0、新增 1/2 条=1/2、markRead 后 0、35→30 窗口(seq 6...35)、窗口外新消息 unread=1、buildDigest 空消息/乱序取 max/角色预览/系统行/lastTs。测试目录与缓存均在审计后清理。
- **模拟器视觉验收不重做**:按审计要求未启动/操作模拟器复核视觉;S17_DONE 记录 5 张证据且本轮核验文件实际存在:`/tmp/dl_s17_shots/01_home_light.png`、`02_home_dark.png`、`03_chat_list_reddot_light.png`、`04_group_room_light.png`、`05_notification_banner_light.png`(mtime 12:53–12:59,非仓库文件)。代码审查覆盖了卡片/红点/深色动态色/导航/无障碍实现;因此本项对视觉像素、真实设备通知横幅与最终模拟器容器清理结论**未独立复验**,以执行方记录 + 代码审查替代(此为审计降级项,不阻塞代码验收)。

### 9. 红线:零后端/指定文件零 diff/私聊回归/写端点/无临时残留/拼接痕迹 — **PASS**

- **零后端**:`git diff -- server` = 0 行,`git status --porcelain -uall -- server` 无改动;`server/data/*` 等 ignored 运行文件未触碰。
- **红线文件零 diff**:`ContentView.swift`、`MeetView.swift`、`DreamLandingApp.swift` 均 0 diff(`git diff --name-only` 不含它们);`ChatView.swift` 内 `ChatRoomView`/`ChatRoomViewModel` 零改动——diff 仅 2 个 hunk 位于 `ChatListView`(`:286-292` 路由条件、`:312-324` 深链分支),`ChatRoomView` 起点在 HEAD 1151 行 / 当前 1166 行,均在 diff 之外。`DreamLandingApp.swift` 的 `import UserNotifications` 与 `S17VisualFixture` 已随整文件还原消失,diff=0。
- **私聊通知回归推演**:
  - `NotificationCoordinator.swift` 对既有私聊 `evaluate`/`clear` 零改动(+72/-0);
  - `SyncScheduler.swift` 仅追加(+98/-0),私聊 `fetchChatDigests`/`scheduleUnreadEvaluation` 代码与调用顺序保留;`runChatUnreadCheck` 仍先完成私聊 `fetchChatDigests(force:true)` 再追加群链路;
  - 群使用独立 UserDefaults 键(`dl_chat_read_seq_group` 等)、独立 identifier `chat-unread-group`、独立 `GroupChatService.unreadCount`/`GroupUnreadPolicy` 通道;群 `evaluateGroup` 独立函数,不混入私聊 digest 数组;
  - `ChatListView` 深链分支只在 `request.charId == "group"` 走群,私聊 digest/`ChatRoomView` 路径原样;非 group 私聊 digest 无 group 键时行为不变。
- **写端点零实弹**:S17 新增代码只调用只读 `GroupChatService.pollInitial/pollIncremental/fetchTyping` 与缓存/通知;diff 未新增任何 `sendMessage`/`uploadImage`/`reset`/`POST` 调用;仓库无新增测试脚本/测试后门(临时测试与截图补丁均不在仓库)。现有 `GroupChatView` 的 send/upload/reset 仍仅由用户点击触发(S16 既有路径)。限制:无法从仓库独立还原运行期网络历史,结论基于代码路径与 DONE 记录。
- **仓库无临时残留**:`git status --porcelain=v1 -uall` 仅预期交付物:6 个源码文件 + `findings_群聊.md`/`progress_群聊.md`/`task_plan_群聊.md` + 未跟踪 `docs/tasks/S17_TASK.md`、`docs/tasks/S17_DONE.md`(以及本次审计新增的 `docs/tasks/S17_AUDIT.md`);无 pbxproj diff、无 fixture、无临时 Swift/脚本/截图进入仓库。`s17_dsh.log`、`s17b_dsh.log` 按要求保留;`s17_audit.log` 为本次审计会话自身 harness 日志(`*.log` 已 ignore,非执行方残留,按只写报告约束未删)。
- **两会话拼接痕迹核验**:`ios/` 源码全量 grep `S17VisualFixture|S17SyntheticUnread|S17NotificationFixture|IWZUIB|XMXt9|9010|9001|9013` **零命中**;无重复符号/引用死代码(`GroupUnreadPolicy`/`evaluateGroup`/`fetchGroupChatDigest`/`GroupUnreadBadge`/`HomeRoute.groupChat` 均恰一处定义并按预期被引用);`DreamLandingApp.swift` 已完整还原;`docs/tasks/S17_DONE.md`、`findings_群聊.md §9`、`progress_群聊.md`、`task_plan_群聊.md` 对实现的描述与当前源码一致;fixture 删除后无半截代码残留。
- 已知范围偏差(非红线违反、已披露):任务书 W4 交付物写 `ChatView.swift`「仅群卡 section」,实际 `ChatListView` 额外新增了 `char_id=="group"` 深链分支(`ChatView.swift:286-292, 312-324`)以兑现 W2 群通知 deep_link 直推群房间;未触碰 `ChatRoomView`/私聊逻辑,DONE 已列为观察项。

---

## 二、观察项(给 S18 输入,均非阻塞)

1. **构建 flag 模板缺陷**:收尾/审计指令给出的 `OTHER_SWIFT_FLAGS='(XMX... = -DIWZUIB -suppress-warnings)'` 不是合法 Swift driver 参数(原样 exit 65),且 `-suppress-warnings` 与「warning 36 行基线比对」互相冲突。S18 派单统一采用 `findings_群聊.md §6` 的 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` 模板,并保留 warning 日志。
2. **群房抑制的初始加载窗口**:`GroupChatView` 在 `loadInitial` 成功后才注册 `.chatRoom("group")`(`GroupChatView.swift:440-446`),此前若 15s 内部 unreadCheck 恰好触发,可能因 `suppressedChatCharIds` 尚不含 `"group"` 而弹群通知(与私聊 ChatRoomView 同构)。概率低;S18 可考虑进房即先登记抑制/在 `runLoop` 入口预注册或扩展 suppression 判定。
3. **ChatView 深链支路范围**:为让群通知 deep_link 可用,`ChatListView` 新增 group 分支(超出 W4「仅群卡 section」字面范围);建议后续任务书将「通知 deep_link 路由」显式列交付物,或把群深链路由收敛到独立路由文件,减少审计口径歧义。
4. **通知 thread 复用**:群通知 `threadIdentifier` 复用 `chat-unread`(与私聊同 thread),仅 identifier 独立;若 S18 希望通知中心按群/私聊分组或单独清理,可评估改为独立 thread(如 `chat-unread-group`),需同步文档与断言。
5. **重复轮询优化**:群房打开时房间 2.5s poll 与调度器 15s 群 digest 同时存活(群缓存写入被抑制,但仍发 GET);群卡 15s 轮询 typing 也与调度器 15s 群 digest 并行。无新增定时器、无功能错误;后续可评估群房打开时跳过群 digest fetch(但需保留 suppressed 时基线推进语义)以减少请求。
6. **`lastSeq <= 0` 时的旧键清理**:`notificationDecision` 首行 `guard lastSeq > 0 else { return .skip }`,理论上若 lastSeq 回 0 且遗留 notified 键不会触发 clear;正常群 seq 单调(含 `/new` 追加系统行)不会出现,S18 若引入清空/重置本地水位路径需补显式清键。
7. **验证留痕**:前会话 61 断言脚本未保留;本轮 76 断言为临时 `/tmp` 脚本(已清理)。建议 S18 将纯逻辑断言固化为仓库内可重复运行的测试脚本或 XCTest,避免每轮重写与审计不可复核。
8. **视觉证据与容器清理**:本轮按要求未重做模拟器视觉验收,`/tmp/dl_s17_shots/` 5 张截图存在但未独立做像素/AX/容器复验;DONE 记录的红点清零 (进房/重启) 与通知清理依赖执行方日志。S18 若继续验收,建议在 DONE 中固化截图文件清单 + 容器关键 prefs 值记录。
9. **S18 待办确认**:长按删本地缓存、群语音只收不发等未在 S17 实现(符合切片计划);`buildDigest` ASCII `:` 与 20 字截断沿用 S15 口径;`GroupChatCardModel.refresh` 依赖调度器/房间更新缓存,若离线仅显示缓存红点属预期。

---

## 三、PASS/FAIL 总表

| # | 审计项 | 结果 | 关键证据/备注 |
|---|--------|------|---------------|
| 1 | W1 群已读:GroupChatView 四点 markRead + clear / ChatReadStore group / 首次 seed | **PASS** | `GroupChatView.swift:428-438, 515-517, 581-583, 678-680`;私聊对照 `ChatView.swift:635-636, 773, 872, 1076`;`ChatReadStore` `ChatService.swift:649-683`;独立断言通过 |
| 2 | W2 通知聚合:evaluateGroup 独立 / identifier / deep_link / 私聊 evaluate/clear 零改动 | **PASS** | `NotificationCoordinator.swift:183-251`;diff +72/-0 仅追加;title/body/id `chat-unread-group`/deep_link `dreamlanding://chat?char_id=group`;thread 复用 `chat-unread`;notified 键为 `dl_chat_notified_{unread,seq}_group` |
| 3 | W3 接线:runChatUnreadCheck 追加群 digest / 既有缓存语义 / 群开着抑制 | **PASS** | `SyncScheduler.swift:350-357, 423-496`;diff +98/-0;群房 `.chatRoom("group")` `GroupChatView.swift:444`;suppressed 实时读取 `SyncScheduler.swift:488`;无新定时器;初始加载窗口见观察项 2 |
| 4 | W4 群卡红点:buildDigest→unread 链路 / 阈值 / 满格 | **PASS** | `GroupChatService.swift:67-85, 134-189`;`GroupChatView.swift:2456-2512, 2528-2548, 2602-2616`;与 `ChatView.swift:495-541` 同款 `#FA5151`/11pt/≥18/`>99→99+` |
| 5 | W5 主页入口:HomeView bento 卡 + HomeRoute + navigationDestination 直推 + 深浅色 | **PASS** | `HomeView.swift:20-24, 87, 103-112, 555-605`;动态色 `DreamTheme.swift:104-120`;无新增轮询;浅/深截图记录存在(未重做视觉) |
| 6 | GroupUnreadPolicy 纯函数:边界 / skip / 清零 / updateBaseline | **PASS** | `GroupChatService.swift:126-190`;独立 76 断言覆盖,边界与决策顺序实测通过 |
| 7 | 构建:独立重跑 xcodebuild / 0 error / warning 36 基线 / 清理 | **PASS(附注记)** | 收尾/审计指令 flag 字面原样 **exit 65**(非法 token,已复现);标准 `$(inherited) -disable-sandbox` 全新 DerivedData + 增量 build 均 **BUILD SUCCEEDED / 0 error**;warning 36 行仅既有四文件、改动 6 文件 0 warning;审计构建/日志已清 |
| 8 | 断言复跑 / 视觉验收替代 | **PASS** | 独立编译真实源码自测 **76 passed / 0 failed**;视觉未重做,按 S17_DONE 5 张截图记录(文件已存在)+ 代码审查替代并注明 |
| 9 | 红线:server/ 等零 diff / 私聊回归 / 写端点 / 无临时残留 / 拼接痕迹 | **PASS** | `server/`、`ContentView.swift`、`MeetView.swift`、`DreamLandingApp.swift` 0 diff;`ChatRoomView` 位于 diff 外;NotificationCoordinator 纯新增;S17 无写端点新增;仓库仅预期交付物;两会话 fixture/残留核验干净 |

**最终结论:9/9 PASS,0 FAIL(第 7 项附「收尾/审计指令 flag 串非法」注记;建议验收通过)。**

审计过程未修改任何源码、需求/执行文档;未执行 `git add/commit`;未碰后端/服务;仅新增本报告 `docs/tasks/S17_AUDIT.md`;审计用 `/tmp` 构建与自测产物已全部清理。
