# S17 完成报告:群未读红点 + 通知聚合 + 主页入口

- 日期: 2026-12-31
- 基线: HEAD=698e195(S16_COMMIT,开始前工作区有 S17 实现改动 + S17_TASK.md;无后端/未跟踪代码文件)
- 执行: DSH 收尾工程师(本会话);未 git commit;未重做实现(仅删除临时 fixture、复验、模拟器真实数据验收、回写文档)
- 结论: W1-W8 收尾完成;六处源码改动落盘(383 行新增/10 行删除,不含文档);增量 xcodebuild **BUILD SUCCEEDED / 0 error**,warning 与 S16 基线一致(36 行,改动文件 0 warning);纯函数/模型/缓存自测 **61 断言全过**;模拟器真实群数据浅/深色验收与通知横幅核验通过;DreamLandingApp.swift 临时 fixture 已整文件还原;模拟器合成污染已清理(卸载重装 + 真实服务端重拉);零后端、私聊零回归、写端点零实弹。

## 目标

群聊「未读感知」三件套:①群卡红点+数字 ②系统通知聚合(群开着不弹、关着才聚合一条) ③主页 bento 卡直达入口。完成后:收到新群消息 → 主页/列表红点更新 → 点通知或卡片进群 → 红点清零。

## 交付物

1. **`ios/DreamLanding/Services/GroupChatService.swift`(+68/-0)**
   - 新增 `GroupUnreadDecision`(`skip / clear / updateBaseline(seq:count:) / notify(count:)`)与 `GroupUnreadPolicy`:红点 `unread=max(0,lastSeq-readSeq)`;通知 N=自上次通知以来群新消息数(无上次通知基线取当前未读);未读归零撤销并清键;群房间打开(`suppressed`)跳过投递但推进 notified 基线;同水位不重复通知。
   - 扩展 `GroupChatService.unreadCount(lastSeq:defaults:)`(首次 `seedIfNeeded` 基线=当前 lastSeq 防历史轰炸)与 `cachedUnreadCount(defaults:)`(从本地群缓存聚合,无缓存返回 0,不新增轮询)。
2. **`ios/DreamLanding/Services/NotificationCoordinator.swift`(+72/-0,仅追加)**
   - 新增群聚合独立通道 `ChatUnreadNotifier.evaluateGroup(_:suppressed:)`:title `相亲相爱一家人`、body `有 N 条新消息`、identifier `chat-unread-group`、threadIdentifier `chat-unread`、deep_link `dreamlanding://chat?char_id=group`;记 `dl_chat_notified_unread_group` / `dl_chat_notified_seq_group`(键结构对齐私聊);suppressed 时撤销旧通知并推进基线;未读归零清通知与键;权限门卫沿用 `NotificationGate`。
   - 私聊 `evaluate(digests:)` 与 `clear(charId:)` 零改动(diff 无删除行)。
3. **`ios/DreamLanding/Services/SyncScheduler.swift`(+98/-0)**
   - `runChatUnreadCheck` 私聊 digest 后追加群 digest:新增 `fetchGroupChatDigest(force:maxAge:)`(本地缓存最大 seq 作 since 走 `pollIncremental`,无缓存首次 `pollInitial`;单飞 + 1s TTL;仅前台;拉取后合并去重并按 30 条窗口;群房间激活(suppressed 含 `"group"`)时不覆盖缓存)与 `scheduleGroupUnreadEvaluation`(串行评估,多次更新只保留最新快照,评估时实时取 suppressed 集合);未新增定时器。
4. **`ios/DreamLanding/Views/GroupChatView.swift`(+65/-9)**
   - W1 群已读四点:进室 `seedIfNeeded + markRead(已知最大 seq) + ChatUnreadNotifier.clear("group")`;`applyInitial` 合并后 `markRead(lastSeq)`;`applyPoll` 新消息 `markRead(maxFresh)`;发送成功 `markRead(realSeq)`(均只增不减)。
   - 新增 `GroupPalette.badgeRed`(#FA5151)与 `GroupUnreadBadge`(11pt semibold / 白字 / ≥18pt 胶囊 / >99 显示 99+);群卡模型 `unread` + `syncUnread()`,`refresh()` 后重读最新缓存重算摘要和红点;群卡行有未读显示红点数字、无未读显示 chevron;无障碍文案含未读数。
5. **`ios/DreamLanding/Views/ChatView.swift`(+16/-1)**
   - 仅 `ChatListView`:新增 `handleChatDeepLinkIfNeeded` 对 `char_id=group` 消费深链并推群房间的支路(`navigationDestination` 按 `digest.charId == "group"` 选 `GroupChatView`);其余私聊列表/房间逻辑零改动。
6. **`ios/DreamLanding/Views/HomeView.swift`(+64/-0)**
   - `HomeRoute` 新增 `.groupChat` + `navigationDestination` → `GroupChatView()`;新增 bento 卡「相亲相爱一家人」(`GroupCollageAvatar` 48pt + 副题「和五个角色一起聊天」+ `bentoMint` 卡片 + 未读红点 + chevron),`NavigationLink(value:)` 直推房间;红点数据源 `GroupChatService.cachedUnreadCount()`,在 `onAppear` / `scenePhase == .active` / `route` 变化时刷新,不新增轮询。
7. **文档**: `docs/tasks/S17_DONE.md`(本文件)、`progress_群聊.md`、`findings_群聊.md`(§9)、`task_plan_群聊.md`。
8. **`ios/DreamLanding/DreamLandingApp.swift`**:已整文件 `git checkout --` 还原;diff 为 0 行,`import UserNotifications` 与 `S17VisualFixture` 均已消失。

## W1-W8 自检

- [x] **W1 群已读口径**:VM 四点齐备(进室 seed+markRead+clear、初始渲染、增量 poll、发送成功);`ChatReadStore` charId `"group"`;`ChatUnreadNotifier.clear("group")` 同步撤系统通知;仅增不减。
- [x] **W2 通知聚合**:独立 `evaluateGroup` 不改私聊 `evaluate`;title/body/identifier/deep_link 符合任务书;记 notified count/seq 键;首次不轰炸历史;同水位去重;未读归零撤销并清键。
- [x] **W3 触发接线**:`runChatUnreadCheck` 追加群 digest;单飞 + 1s TTL 对齐既有风格;无新增定时器;suppressed 时跳过通知且更新基线;仅群房间未打开时写入合并缓存。
- [x] **W4 群卡红点**:置顶群卡右上角红点+数字(红点样式对齐私聊行);首次 `seedIfNeeded`;未读归零隐藏红点恢复 chevron;房间回列表后红点清零。
- [x] **W5 主页入口**:HomeView bento 卡「相亲相爱一家人」+ `HomeRoute.groupChat` + 直推 `GroupChatView`;静态入口 + 可选红点(本地缓存只读,无缓存不显示,不新增轮询);浅/深色渲染正常。
- [x] **W6 构建自检 + 纯函数断言**:增量 xcodebuild 0 error(见下;任务书给的 flag 串经实跑为非法 driver 语法,已改用仓库既有标准 workaround flag 并如实记录);warning 与 S16 基线一致;重写轻量自测 61 断言全过。
- [x] **W7 模拟器真实数据视觉验收**:主页 bento 卡浅/深色、聊天列表群卡红点、群房间页共 4 张真实数据截图 + 通知横幅 1 张(实际群消息驱动,非合成消息);红点→进群→清零端到端验证;通知权限/横幅/清理验证通过;截图以 `xcrun simctl io` + 本地 OCR/AX 树/像素校验佐证,未并发上传图片。
- [x] **W8 回写**:写本报告 + 回写 progress/findings/task_plan;临时 fixture 还原;模拟器污染清理;`git status` 仅预期交付物;未 git commit。

## 构建与自测证据

### xcodebuild(W6)

1. 按收尾指令原样传入的 flag 串实跑:

```
OTHER_SWIFT_FLAGS='(XMXt9lAdg 5rKVsF3h2F2Iqf/D7C4v2Zp1P78o4p66rGAwLJ3Rm2694 = -DIWZUIB -suppress-warnings)'
```

- 结果:**exit 65 / BUILD FAILED**,Widget target SwiftDriver 报
  `error: Driver threw unknown argument: '-suppress-warnings)' without emitting errors.`
  (该字符串含 `(`、`=` 等非 Swift flag token,不是合法编译参数;未改动源码规避,也未用它冒充通过。)

2. 改用仓库 `progress_群聊.md` / `findings_群聊.md §6` 记录的标准 workaround 增量构建:

```
cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/dl_dd_s17_final CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
```

- 结果:**XCODEBUILD_EXIT=0 / `** BUILD SUCCEEDED **` / 0 error**
- warning:**36 行**,与 S16 基线相同,仅既有 `PickupCodeParser.swift`(6)/`ShiftOCRParser.swift`(6)/`SignalCollector.swift`(4)/`SettingsView.swift`(2)告警(日志按架构/汇总重复共 36 行);改动/新增文件 `GroupChatService.swift`/`NotificationCoordinator.swift`/`SyncScheduler.swift`/`ChatView.swift`/`GroupChatView.swift`/`HomeView.swift` **0 warning**
- 日志:`/tmp/dl_s17_build_final.log`(失败尝试)、`/tmp/dl_s17_build_standard.log`(成功构建),交付前已清理。

### 逻辑自测(W6)

- 前会话 45 断言脚本已随 `/tmp` 清理;本会话重写轻量独立自测 `/tmp/dl_s17_test/main.swift`,与真实 `ChatService.swift` / `GroupChatService.swift` / `CacheStore.swift` / `AppBranding.swift` / `DreamModels.swift` / `StoryService.swift` / `MomentsService.swift` 用 `swiftc` 编译,`CFFIXED_USER_HOME=/tmp/dl_s17_home` 隔离缓存/默认域。
- 结果:**61 passed, 0 failed**。
- 覆盖项:
  - 未读计数:`unreadCount(lastSeq:readSeq:)` 无基线=0 / 追平=0 / 差值 / 回退不为负 / 零水位。
  - `ChatReadStore`:`storageKey="dl_chat_read_seq_group"`;首次 seed=lastSeq、seed 不覆盖、`markRead` 只增不减、清零;`GroupChatService.unreadCount` 首次不轰炸、后续增量;lastSeq=0 不播种。
  - 聚合决策 N:首通知 N=当前未读;后续 N=自上次通知以来新消息;同水位/回退不重复通知;无 notifiedSeq 用未读;无 notifiedCount 且 seq 未前进不通知。
  - 抑制跳过:suppressed 输出 `updateBaseline(seq,count)`(无基线/已有基线/新水位均验证);suppressed 且已读追平仍 `clear`。
  - 清零:未读归零且有 notified 键 → `clear`;无键 → `skip`。
  - 群缓存红点:真实缓存 5 条首次 seed 不轰炸、追加 1 条 unread=1、`markRead` 后 0;空缓存 unread=0 且不播种。
  - 缓存/模型回归:35 条→保留 seq 6...35 共 30 条;语音 `dur/speaker`、系统行 `meta.system` 往返;`buildDigest` 空消息/user 空白折叠/assistant 截 20 字/系统行无前缀/图片/语音占位/最大 seq;typing 响应解码与空数组。
- 群通知 payload/private 路径静态核对:`evaluateGroup` 使用 `identifier(for: "group")="chat-unread-group"`、title/body 字面量与 deep_link 符合任务书;`NotificationCoordinator.swift` diff 仅追加 72 行无删除行,私聊 `evaluate`/`clear` 原样保留;构建已编译验证。

### 模拟器真实数据视觉验收(W7)

- 设备:iPhone 18 Pro 模拟器(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`),最终构建 `.app` 安装运行。
- **污染清理(先清理后验收)**:卸载旧 App(连 container prefs/cache 一并清除),删除 simulator 全局 `com.potato.dl2027` defaults 域,重新安装最终构建。验收后最终容器确认:**无**旧 fixture 合成值(`dl_chat_read_seq_group=9010`、`dl_chat_notified_unread_group=3`、`dl_chat_notified_seq_group=9013` 与 seq 9001-9013 合成缓存全部不存在),仅真实服务端重拉缓存 seq 1677-1688(12 条)与真实 `dl_chat_read_seq_group=1688`;通知待发/已投递已清理。
- 真实数据来源:App 正常只读 GET `/chat/api/poll?char_id=group&since=0&full=1`(验收当天实时群聊 seq 1677-1688;验收期间真实服务端又新增 2 条,故未读由 3 变 5,均为真实数据)。
- 证据截图(保留在 `/tmp/dl_s17_shots/`,非仓库文件;每张间隔 capture,未并发上传图片):
  1. `01_home_light.png` — 主页浅色 bento 新卡:六格拼贴头像+「相亲相爱一家人」+「和五个角色一起聊天」+薄荷绿卡片+红色未读胶囊;AX 树标签 `相亲相爱一家人，3 条未读`(`identifier=home-group-chat`,frame 16,673.33,370×74);OCR 无权限弹窗/通知横幅遮挡。
  2. `02_home_dark.png` — 主页深色同卡渲染正常,卡片区域平均色显著转深(浅色约 (210,226,216) vs 深色约 (65,78,70)),红点像素仍在。
  3. `03_chat_list_reddot_light.png` — 聊天列表顶部群卡:真实摘要「沈星回:倒头就睡确实是个好习惯，我也很擅长。不过」+ 真实未读红点(AX 树标签 `相亲相爱一家人群聊，5 条未读，…`,截图红点像素 ~2034);验收时真实服务端新增消息使未读从 3 推进到 5。
  4. `04_group_room_light.png` — 群房间页(点击群卡进入):真实群消息 seq 1677-1688 渲染、标题「相亲相爱一家人」、6 位成员、五角色 @ 芯片与输入栏;OCR 无系统弹窗/横幅。
  5. `05_notification_banner_light.png`(附加) — 群通知横幅:用真实群缓存/真实 GET digest 触发 `evaluateGroup`,前台横幅展示「相亲相爱一家人」/「有 3 条新消息」;SpringBoard 日志确认 `requestIdentifier: chat-unread-group` 横幅出现;测试后重启清空 notified 键并撤销 pending/delivered 通知。
- **红点清零端到端**:点击群卡进入房间后容器 `dl_chat_read_seq_group` 推进到真实 1688;终止后不带参数重启:Home 卡片 AX 标签恢复「相亲相爱一家人，和五个角色一起聊天」(无未读),聊天列表 `group-chat-row` 标签恢复「相亲相爱一家人群聊，沈星回:…」(无「条未读」);容器 notified 键最终清除,仅保留真实已读水位。
- **降级说明**:本会话未把截图送入上游图片处理(避免 422 复发),改用 `xcrun simctl io screenshot` + 本地 Vision OCR(`~/Library/Caches/dsh-ios/bin/ocr` / `ios_sim_find_text`) + AXe 无障碍树 + 红点像素采样核验;另用 `ios_sim_tap_element` 处理系统权限弹窗与深链确认弹窗。通知权限已允许(用于横幅验证),最终无遗留弹窗/横幅。
- 环境备忘:`simctl openurl` 自定义 scheme 会弹「在"DreamLanding"中打开？」系统 sheet,需点「打开」;宿主 node 位于 `~/.nvm/versions/node/v24.16.0/bin`(不在默认 PATH),AXe helper 已缓存于 `~/Library/Caches/dsh-ios/bin/axe/1.8.0`,本会话 `ios_sim_tap_element`/`ios_sim_ui_tree` 均可用。

## 红线自查

- **零后端改动**:`git diff -- server` = 0 行;未触碰 GA 家园系统文件/数据;仅 App 既有只读 GET(群 poll/typing 等)与本机验证,未调用任何写端点(`/api/msg`、`/api/upload`、`/api/att_del`、`/new` 等零实弹)。
- **私聊零回归**:`ContentView.swift` / `MeetView.swift` 0 diff;`NotificationCoordinator.swift` 仅 +72/-0(私聊 `evaluate(digests:)`/`clear(charId:)` 零改动);`ChatView.swift` 仅群卡区域与群深链路由(+16/-1),`ChatRoomView` / `ChatRoomViewModel` 零改动。
- **实现期红线复核**:`S17_TASK.md` / `findings_群聊.md` 要求零后端、写端点禁实弹、临时补丁还原;本收尾仅删 fixture,未改任何源码逻辑。
- **fixture 还原**:`git diff -- ios/DreamLanding/DreamLandingApp.swift` = 0 行;`import UserNotifications` 与 `S17VisualFixture` 已消失。
- **模拟器污染清理**:旧合成 UserDefaults(9010/3/9013)与合成群缓存(9001-9013)已通过卸载重装 + 真实服务端重拉清除;最终仅真实数据,无合成键/缓存;通知已清理。
- **不 git commit**:工作区仅预期交付物(6 个源码改动文件 + 三件套 + `S17_TASK.md` + 本报告);`DreamLandingApp.swift` 无 diff;`s17_dsh.log` 保留(被 `.gitignore` 忽略)。
- **临时产物清理**:`/tmp/dl_dd_s17_final`、`/tmp/dl_s17_test`、`/tmp/dl_s17_home`、`/tmp/dl_s17_modulecache`、`/tmp/dl_s17_build_final.log`、`/tmp/dl_s17_build_standard.log` 已删除;`/tmp/dl_s17_shots/01..05` 仅作为验收证据保留(非仓库文件);仓库内无新增临时脚本/日志。

## 观察项 / 留给后续切片

- 收尾时任务书给出的 `OTHER_SWIFT_FLAGS='(XMX... = -DIWZUIB -suppress-warnings)'` 字符串经实测不是合法 Swift driver 参数(exit 65),本次用仓库标准 workaround flag 构建通过;建议后续派单统一用 `findings_群聊.md §6` 模板。
- `ChatView.swift` 为承载 W2 群通知 deep_link 到群房间,在 `ChatListView` 的 `handleChatDeepLinkIfNeeded` 与 `navigationDestination` 增加了 `char_id=="group"` 分支(任务书 W4 交付物写「仅群卡 section」);未触碰 `ChatRoomView`/`ChatRoomViewModel`/私聊 digest 逻辑,留审计确认口径。
- 群通知 `N` 口径为「自上次通知以来新消息数」:首次无 notifiedSeq 时取当前未读数,之后按 `lastSeq - notifiedSeq`;suppressed 时更新 notified 基线避免离室补弹;已按任务书字面落地并断言覆盖。
- **S18 待做**:群/私聊气泡长按删本地缓存;语音只收不发;`buildDigest` ASCII `:` 与 web 全角 `：` 差异沿用 S15 口径。
- 验证环境备注:宿主默认 PATH 无 node(`~/.nvm/versions/node/v24.16.0/bin` 有),`serve-sim` 流式交互仍可能受 PATH 影响;AXe helper 已在缓存,`ios_sim_tap_element`/`ios_sim_ui_tree`/`ios_sim_find_text` 可直接用;`xcrun simctl spawn defaults` 写的是设备全局域而非 App 容器域,清理 App 内 UserDefaults 需卸载重装或走 App 自身/`simctl launch` 参数域。
