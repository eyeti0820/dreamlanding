# S16 独立审计报告(群聊房间页 UI)

- 审计日期:2026-12-31
- 审计身份:独立审计员(未参与 S16 实现)
- 审计基准:`docs/tasks/S16_TASK.md`、仓库根 `findings_群聊.md`(§2 契约 + §8 新发现)、`docs/tasks/S16_DONE.md`(执行方自述,逐项实物核验,不轻信)
- 审计约束:仅写入本报告 `docs/tasks/S16_AUDIT.md`;未改任何源码/文档,未执行 `git add/commit`,未重启服务;模拟器视觉验收未重做(按任务书以执行方 S16_DONE 截图记录 + 代码审查替代)
- 实物核验方式:逐行代码走查 + `git diff`/`git status` + `plutil`/pbxproj 去重检查 + 独立 `swiftc` 单文件逻辑抽测(真实仓库源码编译执行) + 独立全新 DerivedData `xcodebuild`

---

## 一、结论总表

| # | 审计项 | 结果 |
|---|--------|------|
| 1 | W1:`ChatMessageMeta.system` 解码/编码/isSystem 三口径/旧缓存 nil/私聊回归 | **PASS** |
| 2 | `GroupChatView.swift`(2698 行):VM 生命周期/缓存先行/增量 poll+typing/seq 回退/发送与图片路径无测试后门 | **PASS** |
| 3 | UI 口径:角色马卡龙气泡+显示名 / 小墨右侧白奶油 / 系统灰胶囊 / >300s 时间胶囊 / 语音只收 / 图片全屏 | **PASS** |
| 4 | @ 芯片栏:五角色+全体、横滑、光标/焦点处插入(UTF-16 range) | **PASS** |
| 5 | 重置链:顶栏按钮→confirmationDialog→reset→清缓存→pollInitial(仅代码路径核验) | **PASS** |
| 6 | ChatListView 群卡:仅新增 section(2 hunks)、既有角色行零改动、六格头像+digest+NavigationLink | **PASS** |
| 7 | pbxproj:恰 4 行、ID 0011/0012 唯一无冲突、仅主 App target、`plutil -lint` OK | **PASS** |
| 8 | 独立重跑 xcodebuild:BUILD SUCCEEDED / 0 error / GroupChatView 参与编译 / warning 零新增 / DerivedData 已清 | **PASS** |
| 9 | 红线:server/ 零 diff、ContentView/NotificationCoordinator/ChatRoomView 零 diff、仓库无临时残留 | **PASS** |
| 10 | 逻辑抽测:独立 83 断言全过(@ UTF-16 / typing 名单 / buildDigest 含 meta.system 等) | **PASS** |

**最终结论:10/10 PASS,0 FAIL,建议验收通过。**

---

## 二、逐项审计证据

### 1. W1:`ChatMessageMeta.system` 与 `isSystem` — PASS

- 字段定义:`ios/DreamLanding/Services/ChatService.swift:72` 新增 `let system: Bool?`;`CodingKeys` 同步 `system`(`ChatService.swift:75`);成员初始化默认 `system: Bool? = nil` 并赋值(`:79-90`,参数在末尾,既有调用点源码兼容;实际调用点仅 `MeetView.swift:1989` 按标签传参,编译通过)。
- 解码:`ChatService.swift:113` 使用 `ChatDecode.bool(box, .system)`;`ChatDecode.bool`(`:399-403`)依次尝试 `Bool`(true/false)与 `Int`(1→true、0→false),其余返回 nil。
- 编码:`ChatService.swift:131` 使用 `try box.encodeIfPresent(system, forKey: .system)`;nil 省略键、false/true 均保留。
- 旧缓存兼容:缺失 `system` 键、`system:null`、`meta` 缺失/为 `null`、旧 JSON 字符串 meta 均不崩,解码为 nil;`isValidCachedMessage`/`loadChatMessages` 只校验既有字段,不受新字段影响。
- `isSystem` 三口径:`ChatService.swift:189` `role == "system" || kind == "system" || meta?.system == true`,覆盖 `/new` 行(`role:assistant + meta.system:true`)与 `role:system` 旁白行。
- 私聊回归推演:私聊消息行与私聊旧缓存均无 `system` 字段 → 解码 nil、编码不落键、`meta?.system == true` 为 false → 判定与原 `role/kind` 逻辑完全一致(本次独立断言验证:私聊 `mode:"chat"` 行 `isSystem == false`、`meta.system == nil`,回环无 `system` 键)。
- 独立断言(W1 组,全部 PASS):`true`/`1`/`false`/`0`/缺失/null/字符串值忽略;assistant+meta.system true 命中;role=system / kind=system / system=false / 私聊行;完整 `ChatMessage` 编码回环保留 system;旧缓存与 meta JSON 字符串兼容。
- 证据:`ChatService.swift:68-133,189`;独立自测输出 `PASSED=83 FAILED=0`(W1 组含 30+ 断言)。

### 2. `GroupChatView.swift`(2698 行)VM 生命周期 / seq 回退 / 发送图片路径 — PASS

- 文件行数:`wc -l` = **2698**,与 DONE/任务书一致。
- VM 定义与状态:`GroupChatView.swift:385-404`(`@MainActor final class GroupChatRoomViewModel: ObservableObject`,含 `messages/typingNames/isInitialLoading/loadFailed/isSyncing/sendPending/isUploading/isResetting/pendingImages/toast/restoreDraft/freshSeqs/prependAnchor`)。
- 缓存先行:`GroupChatView.swift:415-425` init 同步 `CacheStore.loadChatMessages(charId:"group")` 填充 `messages/renderedSeqs/sinceSeq`;视图 `@StateObject` 持有 VM(`:873`),首帧即可见缓存,随后 `loadInitial` 全量(`:447-477`)。
- Task 取消 / SyncScheduler 调度:视图 `.task(id: runToken) { await vm.runLoop() }`(`:906`),`runLoop`(`:427-439`)先 `loadInitial`,通过后 `SyncScheduler.shared.runPeriodicJob(tier: .fast, module: .chatRoom("group"))`(`:436`)快档 2.5s 轮询;页面消失由 `.task` 取消,`SyncScheduler.runPeriodicJob`(`Services/SyncScheduler.swift:59-111`)在取消回调/返回后幂等移除 job(不会遗留双轮询);重试按钮 `runToken += 1`(`:1210-1212`)重启任务。
- 增量 poll + typing:每次 `pollOnce`(`:518-546`)调 `GroupChatService.pollIncremental(since:)`(`:522`),成功 `applyPoll`(`:548-575`)后、失败 catch 分支均调 `refreshTyping()`(`:542/:544`),`refreshTyping`(`:577-589`)只认 `GroupChatService.fetchTyping()` 并映射显示名;`loadInitial` 结束也刷新 typing(`:476`);typing 失败保留上次显示(注释 `:587`),符合 findings §8。
- 缓存回写:`applyInitial` 保存(`:506`)、`applyPoll` 有新增时保存(`:569`)、发送成功保存(`:665`)、撤回图片后保存(`:763`);`CacheStore.saveChatMessages` 自带过滤 seq>0 / `isVisibleInChat` / 30 条窗口,乐观负 seq 行不会落盘(CacheStore.swift:100-160)。
- seq 回退:`pollOnce` 用 `GroupChatDisplayLogic.shouldReloadInitial(incomingSeqs:localMaxSeq: since)`(`:525-528`;纯逻辑 `GroupChatView.swift:50-54`)判定「回包出现 0 < seq < 本地 since」→ 清群缓存 `saveChatMessages([], "group")`(`:530`)、清空 messages/renderedSeqs/freshSeqs、`sinceSeq = 0`、`prependAnchor = nil`,再 `await loadInitial()` 全量重拉(`:531-537`),与任务书口径一致。
- 发送路径:`send(text:)`(`:593-618`)去空白、空文本且无待发图或 `sendPending/isResetting` 时直接返回,文本先落乐观负 seq 行;`performSend`(`:620-674`)只调用 `GroupChatService.sendMessage`(`:624`),处理 `/new` 的 `isNew` 分支(`:625-634`,撤乐观行→清缓存重拉)、服务端无 seq 失败(`:637-644`)、失败恢复草稿 `restoreDraft` 与 toast(`:668-673`)、成功绑定真实 seq 并保存(`:653-666`),无测试后门。
- 图片路径:`handlePicked`(`:693-750`)PhotosPicker→GIF 原样/JPEG 1920px 降采样→**仅** `GroupChatService.uploadImage`(`:730`)→最多 3 张待发托盘→`pollOnce()`(`:746`);`removePending`(`:752-769`)用户点撤回才调 `ChatService.deleteAttachment`;`isolated deinit`(`:780-783`)沿用私聊(ChatView.swift:954-973)孤儿图回收,仅当用户已上传且托盘非空时触发。`sendCurrentInput`(`:1532-1537`)清空输入后调 `vm.send`。图片按钮 PhotosPicker(`:1418-1444`),发送按钮禁用口径 `trimmedInput 空且无待发图 || sendPending || isUploading || isResetting`(`:1408-1413`)。
- 写端点无实弹残留/测试后门:全文件 grep `DEBUG/ProcessInfo/#if/URLSession//api/` 无命中;直接写端点调用只有 `GroupChatService.sendMessage`(`:624`)、`uploadImage`(`:730`)、`reset`(`:683`)与 `ChatService.deleteAttachment`(`:732,:757,:775`),全部由用户点击/选图/确认触发;进入房间与群卡自动流程只做只读 GET(poll / group typing / config)。未发现自动发送、假数据注入、测试路由补丁等残留。

### 3. UI 口径 — PASS(静态代码 + 独立纯逻辑断言;未重做模拟器视觉)

- 角色气泡(左,马卡龙色 + 头像 + 显示名小字):
  - 成员色映射 `GroupChatView.swift:274-305` 调 `MeetCast.tone(for:)`,色板见 `MeetView.swift:91-153`(夏以昼橙 `0xF5C79A`、沈星回紫 `0xD9C6EE`、黎深蓝 `0xBDD5EC`、祁煜粉 `0xF3C4D8`、秦彻红 `0xEEABA6`,与 web 群色系一致);未知 speaker 回退中性色 `:316-339`。
  - 行布局/头像/显示名:`GroupChatView.swift:1628-1665`(头像 `GroupAvatarTile` 左置、nameTag `caption2` 胶囊小字);气泡 `GroupCrayonBubble`(`:1699-1713`,`:1960-1985`)+ 彩铅纹理 `GroupCrayonSurface`(`:1875-1958`),助手旁白段 `MeetBubbleParser` 渲染为玻璃卡(`:1682-1698`)。
- 小墨气泡(右,白/奶油白):`GroupChatView.swift:1568-1580` 右对齐(头像在右),`userBubble` 浅色 `0xFFFDF6` / 深色 `0xF2EBDD` 暖奶油白 + 深墨固定字色 `userInk`(`:152-157`),文本气泡 `:1595-1622`。
- 系统行灰胶囊:`message.isSystem` 分支 `GroupChatView.swift:1067-1068` 路由到 `GroupSystemBand`(`:2110-2129`,居中、灰字 `inkSecondary`、玻璃胶囊);`/new` 重置行经 W1 命中。
- 时间胶囊 >300s:`GroupChatDisplayLogic.shouldShowTimePill`(`GroupChatView.swift:42-48`):首条 `ts>0` 显示;相邻差恰 300s 不显示、301s 显示(独立断言验证);渲染 `:1059-1065` 用 `ChatTime.messageTime`。
- 语音只收 + 播放复用 `ChatAudioController`:输入栏只有文本/图片/发送(`:1317-1530`),无录音入口或录音权限调用;语音行 `GroupVoiceBubble`(`:1989-2077`)含播放键/波形/时长,`toggleVoice`(`:1283-1295`)调用 `ChatAudioController.toggle(seq:url:fallbackDuration:)`(定义 `ChatView.swift:2112-2250`,纯播放/暂停/进度),`onDisappear` 停播(`:907-909`)。用户语音行亦可只读渲染(`:1586-1594`)。
- 图片全屏查看:图片气泡 `imageContent`(`:1722-1764`,缩略图 180×240 上限、AsyncImage + 占位、可点击,`已识图` 标记),点击生成 `GroupChatLightboxItem`→`.fullScreenCover`(`:921-923`)→`GroupChatImageLightboxView`(`:2592-2698`,黑底、关闭键、点背景关闭、双指缩放、双击缩放、放大后拖拽)。
- 背景与深浅色:`ChatBackgroundBackdropView(charId:"group", store: bgStore, dimsImage: true)`(`:893-895`) + `.task` 调 `bgStore.prepare(charId:"group")`(`:903-905`);`ChatBackgroundStore.prepare/render` 对任意 charId 通用,读 `/api/config` 的 `bgAll`(MeetService.swift:381-430),故读取 `bg_all['group']`;无图回退 `GroupCanvasBackground`(`:344-381`,奶油+薄荷柔光);配色 `GroupPalette`(`:76-203`)全部 `UIColor` trait 动态(浅/深色),底部/胶囊用 `.ultraThinMaterial` + 玻璃叠色。
- 说明:模拟器视觉验收按要求未重做;执行方 DONE 记录的截图文件未保留在仓库(`/tmp` 已清),因此本项以代码审查 + 构建通过 + 纯逻辑断言为依据,不做逐像素复验。

### 4. @ 芯片栏与光标/焦点插入 — PASS

- 芯片栏:`GroupChatView.swift:1317-1342`,横向 `ScrollView`,顺序为「全体」+ `GroupChatMember.all`(五角色:夏以昼/沈星回/黎深/祁煜/秦彻,定义 `:274-305`);芯片命中高度 ≥44pt(`:2337`),无障碍 id `group-mention-all`/`group-mention-<id>`(`:1324,:1332`)。
- 点击插入:`composer.insertMention("全体"/member.name)`(`:1326,:1334`)→ `GroupChatComposer.insertMention`(`:827-851`):聚焦时取 `textView.selectedRange`,未聚焦时在文本末尾插入并 `becomeFirstResponder()`(`:834-848`);整段写入 textView 并回设 `selectedRange` 到 token 之后、滚动可见。
- UTF-16 range 纯逻辑:`GroupChatDisplayLogic.insertMention`(`GroupChatView.swift:57-71`)用 `NSString` + `NSRange` 替换,location/length 双向 clamp,返回 `cursorUTF16 = location + ("@名字 " as NSString).length`;token 格式固定 `"@名字 "`(含尾随空格)。
- UITextView 桥接:`GroupMentionTextView`(`:2348-2436`),`selectedRange` 维护、输入法 markedText 期间不覆盖(`:2381`)、自动增高 36...104(`sizeThatFits` `:2396-2410`)、代理同步 composer/焦点(`:2419-2434`)。
- 独立断言(全部 PASS):空串插入(`@夏以昼 ` 光标 5)、中文中间光标、选区替换、全选替换、token 含尾随空格、emoji 前后与选区(UTF-16 代理对)插入/光标位、location/length 越界 clamp。

### 5. 重置链 — PASS(仅代码路径核验,未实弹)

- 顶栏按钮:`GroupChatView.swift:995-1016`,图标 `arrow.counterclockwise`(`:1004`),点击 `showResetConfirm = true`(`:996`),`isResetting` 时禁用(`:1014`)。
- 确认弹窗:`GroupChatView.swift:924-931` `.confirmationDialog("重置群聊？", ...)`,按钮「重置」(destructive)调用 `Task { await vm.resetChat() }`(`:925-927`),「取消」(`:928`),message `"历史将从新开始"`(`:930`)。
- 服务层与清缓存、重拉:`resetChat`(`:678-689`)→ `GroupChatService.reset()`(`:683`,GroupChatService.swift:60-62 → 用户侧发文本 `/new`,写端点仅用户确认触发)→ `reloadAfterReset()`(`:684`,`:509-514`)清 `pendingImages`、`CacheStore.saveChatMessages([], charId:"group")`(`:511`)、`prependAnchor = nil` → `loadInitial()`(`:513`)→ `GroupChatService.pollInitial()`(`:454`)→ `applyInitial` 回写缓存(`:506`)。
- 手动输入 `/new` 发送的兼容链:`performSend` 见 `response.isNew == true` 同样撤乐观行→`reloadAfterReset()`→toast(`:625-634`)。未执行任何真实 reset 调用(未实弹)。

### 6. ChatListView 群卡 — PASS

- `git diff -- ios/DreamLanding/Views/ChatView.swift`:仅 2 个 hunk(`@@ -264,6 +264,7 @@` 与 `@@ -329,6 +330,15 @@`),**+10 / -0**,无其它改动;新增第 267 行 `groupSection` 调用与第 333-341 行 `groupSection` 计算属性。既有角色行、`ChatDigestRow`、`listContent`、`NavigationLink`、ChatListViewModel、ChatRoomView/ChatRoomViewModel 全部零改动(后者位于文件后半,不在 diff 内)。
- 顶部固定 section:body `VStack { header; groupSection; content }`(`ChatView.swift:264-269`),位于 `content`(加载/失败/空/列表条件分支 `:386` 起)之外,故空列表、加载、失败态均兼容显示;唯一新增 groupSection 实现 `:334-341`。
- 群卡:`GroupChatCardSection`(`GroupChatView.swift:2486-2516`)使用 `NavigationLink { GroupChatView() } label: { GroupChatCardRow(...) }`(`:2491-2495`,对齐既有 `ChatView.swift:452-456` 的 NavigationLink 模式),`accessibilityIdentifier("group-chat-row")`(`:2497`),`.onAppear` 先读缓存(`:2499-2501`),`.task(id: scenePhase)` 仅在 active 时 15s 轮询(`:2502-2506`,模型 `:2441-2484` 只调 `fetchTyping` 只读 GET)。
- 六格头像:`GroupCollageAvatar`(`:2240-2290`)用 6 成员 `GroupChatMember.collage = all + [user]`(`:314`),2×3 网格 6 个 `GroupAvatarTile`(`:2261-2272`),`AsyncImage` 加载 `/media/avatars/*` 与 user.jpg,失败回退角色色块 + 名字末字(`:2195-2237`),`accessibilityHidden` 装饰。
- digest 预览 + typing:`GroupChatCardModel` 用 `CacheStore.loadChatMessages("group")` 调 `GroupChatService.buildDigest(messages:typingIds:)`(`:2452-2454`,`:2462-2469`);行内 typing 小字优先(`:2532-2541`),否则 digest 预览(`:2543-2547`),空缓存回退「和五个角色一起聊天」(`:2584-2587`);相对时间 `ChatTime.relativeListTime`(`:2554`)。
- 未读红点/通知聚合未做(符合任务书留 S17);群卡未改 ChatReadStore/NotificationCoordinator。

### 7. pbxproj — PASS

- 改动行数:`git diff --numstat` = `4 0 ios/DreamLanding.xcodeproj/project.pbxproj`,恰 4 行新增:
  - `project.pbxproj:53` PBXBuildFile `D5E2A1000000000000000012`(fileRef=`...0011`);
  - `:128` PBXFileReference `D5E2A1000000000000000011`(path=`DreamLanding/Views/GroupChatView.swift`);
  - `:267` Views group children 加入 fileRef;
  - `:418` 主 App Sources phase 加入 buildFile。
- ID 唯一无冲突:`...0011` / `...0012` 全文各仅出现在上述对应行(0011:53/128/267;0012:53/418),对象定义各 1 次;全文件对象定义行 124 个、去重后 124 个,重复 0。
- 仅主 App target:`:418` 位于 Sources phase `81B1A30AB23D52FFD0AD533C`(`:382-424`),该 phase 属 `PBXNativeTarget DreamLanding`(`:275-293` buildPhases);Widget target `DreamLandingWidgetExtension`(`:294-311`)的 Sources phase `3B4D51D2DD343E1EFCACF45F`(`:370-381`)未引用 GroupChatView.swift;未新增 target。
- `plutil -lint ios/DreamLanding.xcodeproj/project.pbxproj` → `OK`。

### 8. 独立重跑构建 — PASS

- 实际执行(仓库 `ios/` 目录,全新 DerivedData):
  ```
  xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding \
    -configuration Debug -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath /tmp/dl_dd_s16_audit CODE_SIGNING_ALLOWED=NO \
    OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  ```
- 结果:exit code **0**,日志尾部 `** BUILD SUCCEEDED **`,error 计数 **0**。
- GroupChatView.swift 参与编译:日志 `SwiftCompile normal x86_64 ... GroupChatView.swift (in target 'DreamLanding')`、arm64 同样参与;DerivedData 生成 `Objects-normal/x86_64/GroupChatView.o` 与 `arm64/GroupChatView.o`(ChatService.o 同样双架构存在)。
- warning:构建日志 `warning:` 行计数 **36**,与 S15 基线 36 一致;告警全部为既有 4 文件(PickupCodeParser 3 处、ShiftOCRParser 3 处、SignalCollector 2 处、SettingsView 1 处,×2 架构及诊断上下文行),**ChatService.swift / ChatView.swift / GroupChatView.swift 0 warning**,零新增。
- 清理:审计结束已删除 `/tmp/dl_dd_s16_audit`、独立自测目录 `/tmp/dl_s16_audit_test` 与构建日志,逐项确认不存在。

### 9. 红线 — PASS

- server/ 零 diff:`git diff --stat -- server` 为空,`git status --porcelain -uall -- server` 为空;未改服务/后端源码与配置。
- 私聊关键文件零 diff:`git diff --name-only` 只含 6 个文件(`findings_群聊.md`、`progress_群聊.md`、`task_plan_群聊.md`、`project.pbxproj`、`ChatService.swift`、`ChatView.swift`);`ContentView.swift`、`NotificationCoordinator.swift`、`ChatRoomView`/`ChatRoomViewModel`(在 ChatView.swift 内,但 diff 仅 ChatListView 2 hunks)均为零内容 diff;`git diff HEAD --stat -- ContentView.swift NotificationCoordinator.swift GaiaNavigation.swift` 为空。
- 仓库无临时残留:`git status --porcelain=v1 -uall` 仅预期交付物(6 个已改文档/源码/pbxproj + 未跟踪 `docs/tasks/S16_TASK.md`、`docs/tasks/S16_DONE.md`、`ios/DreamLanding/Views/GroupChatView.swift`);无新增临时脚本/夹具/截图。
- `s16_dsh.log` 保留未删(415,604 bytes,`.gitignore` `*.log` 忽略);`s16_audit.log` 为本次审计会话自身日志(审计开始后生成并随本会话增长,被 `*.log` 忽略,非执行方残留,按约束未删除)。
- 时钟信息备注:`ContentView.swift`/`NotificationCoordinator.swift`/`GaiaNavigation.swift` 与 `server/data/*.db*` 的 mtime 在 S16 时间窗内更新,但前三个文件与 HEAD 内容逐字节一致(`git diff HEAD` 为空),与 DONE「临时视觉路由补丁测试后已还原、仓库无痕」一致;无法从仓库独立还原网络调用历史,写端点零实弹仅能通过代码路径(无自动写/无后门)与 DONE 记录佐证。
- 执行方 `/tmp/dl_s16_*`、`/tmp/dl_dd_s16*` 未见残留。

### 10. 独立逻辑抽测 — PASS

- 方法:从 `GroupChatView.swift` 原样抽取 `// MARK: - 群聊纯逻辑` 段(第 9-72 行,仅加 `import Foundation`)到 `/tmp`,与仓库真实 `ChatService.swift`、`GroupChatService.swift`、`CacheStore.swift`、`AppBranding.swift`、`DreamModels.swift`、`StoryService.swift`、`MomentsService.swift` 用 `xcrun swiftc -O` 编译为独立可执行,`CFFIXED_USER_HOME=/tmp/dl_s16_audit_test/home` 隔离缓存运行。
- 结果:**PASSED=83, FAILED=0**(独立编写,不依赖执行方 52 断言脚本)。
- 覆盖:
  - **@ 插入 UTF-16 边界(11 断言)**:空串、中文中间光标、选区替换、全选、token 格式(含尾随空格)、emoji 前后/选区(UTF-16 代理对)、location/length 越界 clamp、光标位 = location + token UTF-16 长度。
  - **typing 名单转换(10 断言)**:id→显示名映射、去重保序、空/空白过滤、未知 id 透传、1/2/3 人文案(「A、B 等正在输入…」)、空→nil。
  - **buildDigest 含 meta.system(10 断言)**:assistant+`meta.system:true` 按系统原文截 20 字无前缀;`/new` 重置行原文;`meta.system:false`/缺失保留 `说话者:` 前缀;`role:system` 原文;user 带 `meta.system:true` 也按系统行;空消息与乱序取 max seq。
  - **W1 模型/缓存(30+ 断言)**:system true/false/1/0、nil、null、字符串忽略;role/kind/meta 三口径;私聊 `mode:"chat"` 行与旧缓存无 system 回归;encodeIfPresent 省略 nil/false 与 true 保留;完整消息回环;meta JSON 字符串兼容;群缓存 5 类行往返保留 speaker/system/dur/mediaPath、35→30 窗口(seq 6...35)、清空、私聊缓存往返不受影响。
  - **时间胶囊/seq 回退(13 断言)**:首条、ts=0、300/301 边界、缺前条;rollback 空/本地 0/小于/等于/大于/混合/非正值忽略。

---

## 三、观察项(给 S17/S18 的输入,均非阻塞)

1. **S17 群未读/通知聚合**:群卡未读红点、NotificationCoordinator 群聚合、ChatReadStore `charId="group"` 接线均未做(任务书明确留 S17)。注意 `SyncScheduler.suppressedChatCharIds`(`SyncScheduler.swift:154-163`)会因房间使用 `.chatRoom("group")` 把 `"group"` 纳入抑制集合;做群通知聚合时需单独处理群语义,避免影响私聊评估逻辑。
2. **S17 HomeView 直达群聊入口**:未做(任务书留 S17);群卡当前自带 15s `.task` 本地轮询(`GroupChatView.swift:2472-2506`),与 `ChatListView` 慢档 15s 轮询并存,后续可考虑并入 SyncScheduler 减少重复请求。
3. **S18 长按删本地缓存 / 语音录制**:均未做(按切片计划);群语音目前只读渲染+播放。`buildDigest` 分隔符仍为 ASCII `:`(web 全角 `：`)与 20 字截断,沿用 S15 口径。
4. **重置后 pollInitial 失败边界**:`reloadAfterReset`(`GroupChatView.swift:509-514`)先清缓存但未清内存 `messages`,若随后 `pollInitial` 失败,因 `messages` 非空 `loadFailed` 不会置真,界面会继续显示重置前历史且无失败提示(缓存已空)。属边界 UX,可留给 S17/18。
5. **发送带图时上传后 poll 失败的边界**:`performSend`(`:647-650`)把 `imageSeqs` 直接插入 `renderedSeqs` 并推进 `sinceSeq`;若 `handlePicked` 上传后的 `pollOnce()`(`:746`)网络失败而用户马上带该图发送,这张已上传图片行可能被后续增量 poll 跳过,直到全量重拉才出现。概率低,建议后续用「仅当 messages 已含该 seq 才标 rendered」或发送后显式补拉。
6. **`ChatMessageMeta.system` 字符串容错**:`ChatDecode.bool` 只认 Bool/Int,不认 `"true"`/`"1"` 字符串;后端当前写 Bool,若未来接口序列化变化需扩展。`ChatDecode.bool` 对 `system:false` 回写缓存会保留 `"system":false`(不污染旧缓存语义)。
7. **`isolated deinit` 自动 `att_del`**:`GroupChatRoomViewModel.deinit`(`:780-783`)沿用私聊行为,若页面销毁时仍有未发送待发图会异步调 `POST /att_del`;它是用户选图后的产品清理路径,不是测试后门,但后续自动化/实弹审计时需注意隔离网络,避免把这类后台清理误判为测试写调用。
8. **视觉验收留痕**:本次按任务书未重做模拟器视觉验收;DONE 所述截图/临时路由补丁未留存仓库,后续切片如要求可复验,建议把关键截图归档到非仓库临时目录或审计摘要中,避免只能依赖代码推断。
9. **`loadInitial` 有缓存时的失败静默**:有缓存且首拉失败时保留缓存且不弹 toast(`:468-472`,`hadCacheOnEntry` 分支);离线体验合理,但用户可能不知当前非最新。另 `hasLoadedOnce` 仅赋值未再使用(`:408,:428-430`),无害可清理。

---

## 四、最终结论

| 结论项 | 结果 |
|---|---|
| 10 个审计项 | **10 PASS / 0 FAIL** |
| 独立构建 | **BUILD SUCCEEDED(exit 0,0 error,36 warning 与 S15 基线一致,新增文件 0 warning)** |
| 独立逻辑抽测 | **83/83 断言 PASS** |
| 红线(零后端/私聊零回归/群卡仅新增 section/写端点无测试后门/无临时残留) | **全部遵守** |
| 总评 | **PASS — 建议验收通过** |

报告完毕。审计过程中未修改任何源码/需求文档,未执行 git add/commit,未重启服务;仅新增本报告 `docs/tasks/S16_AUDIT.md`。
