# S18 完成报告:长按删除消息(群聊 + 私聊，仅本地隐藏)

- 日期: 2026-12-31
- 基线: HEAD=04ee356(S17_COMMIT，工作区起始仅有 S18 任务书 + progress_群聊.md 派单记录);无后端/临时代码
- 执行: DSH 执行工程师(本会话);未 git commit
- 结论: W1-W6 全部完成(S18B 返工回退群卡改动后最终源码净改动 3 文件 **+231/-14**:ChatService.swift +66/-1、GroupChatView.swift +80/-6、ChatView.swift +85/-7，不含文档);标准 flag `clean build` **BUILD SUCCEEDED / 0 error**、warning 保持 36 行基线且改动 3 文件 0 warning;纯函数+隐藏过滤断言 **45 passed / 0 failed**(S18B 复核 31/31);模拟器 iPhone 18 Pro 真数据验收:群/私聊各长按删除 1 条真实消息 → 轮询 20s + 重新拉取 + 杀进程重启均不复活;S18B 回退群卡改动后复核:删群最新真实 seq 1687 → 返回聊天列表群卡预览回退到 seq 1686;浅色截图逐张上传核验;零后端、禁碰 deleteAttachment、写端点零实弹、聊天列表/群卡 0 改动。

## 目标

群聊房间与私聊房间的长按气泡(文本/图片/语音)菜单 → 确认弹窗 → 从本地移除消息;纯本地隐藏(服务器不动)，重新拉取轮询与重启 App 后不得复活;群重置成功联动清空隐藏表。

## 交付物

1. **`ios/DreamLanding/Services/ChatService.swift`(W1，+66/-1)**
   - 新增 `ChatDeleteStore`(紧贴 `ChatReadStore` 范式):键 `dl_chat_deleted_seqs_<charId>`(私聊角色 id 或 `"group"`)，值为 JSON 升序 seq 数组。API:`deletedSeqs(for:) -> Set<Int>` / `add(charId:seq:)`(幂等，忽略 seq<=0) / `removeAll(charId:)`(重置联动)。
   - 纯函数:`decodeSeqs(_:)`(空/损坏/非整型容错为空，过滤非正值)、`encodeSeqs(_:)`(升序去重)、`inserting(seq:into:)`、`filtering(_:deletedSeqs:)`(保留 seq<=0 乐观 pending 行)。
   - `ChatMessage.isVisibleInChat` 增加隐藏表剔除(seq>0 且命中本 charId 隐藏表 → false)：作为统一防线，使 `CacheStore.load/saveChatMessages` 与 S17 `SyncScheduler` 群 digest 合并也不会把已隐藏行重新落盘（未改 CacheStore/SyncScheduler 文件）。
2. **`ios/DreamLanding/Views/GroupChatView.swift`(W2，+80/-6;S18B 回退群卡改动后)**
   - ingestion 三处 + 缓存加载全过滤:`init` 缓存秒显、`applyInitial`、`applyPoll`(同时剔除 `renderedSeqs`/`freshSeqs` 中的隐藏 seq)；`sinceSeq` 按服务端原始最大 seq 推进(含被隐藏行)，避免 2.5s 轮询反复重拉已隐藏的最新消息。
   - `GroupChatRoomViewModel.deleteMessage(seq:)`:seq>0 写隐藏表 + 移除消息/renderedSeqs/freshSeqs + 落盘缓存;seq<=0 乐观 pending 行仅内存移除、不入持久。
   - 气泡行 `GroupMessageRow` 的文本/图片/语音内容挂 `.contextMenu`(原生系统菜单，`Button(role: .destructive)` + `Label("删除", systemImage: "trash")`，系统红色)；系统行/时间胶囊不挂菜单。
   - 群房根视图新增 `confirmationDialog`「删除这条消息？」+ message「仅从本地移除」+ 破坏性「删除」/取消；确认后 `.sensoryFeedback(.success)` 触觉反馈(长按菜单本身另由系统提供触觉)+ 顶部 toast「已从本地移除」；若删除正在播放的语音则先停播。
   - 群重置联动:`reloadAfterReset()`(重置按钮确认路径与 `/new` 发送成功路径共用)先 `ChatDeleteStore.removeAll("group")` 再清缓存重拉。
   - 置顶群卡 `GroupChatCardModel` **0 diff**(S18B 已回退 `visibleCachedMessages` helper 与 3 处调用替换)：其数据源 `CacheStore.loadChatMessages(charId:"group")` 经 `isVisibleInChat` 统一防线自动剔除隐藏 seq，群卡摘要/时间/红点仍回退到上一条可见消息。
3. **`ios/DreamLanding/Views/ChatView.swift`(W3，+85/-7)**
   - 仅改 `ChatRoomViewModel`、`ChatRoomView` 气泡行/确认弹窗、`ChatMessageRow`(聊天列表 `ChatListView`/群卡/S17 代码 0 改动)。
   - 初始缓存加载过滤隐藏 seq(水位保留原始缓存最大 seq)；`loadLatestHistory`(~747)、`loadEarlier`(~805)、`applyPoll`(~860)过滤；`deleteMessage(seq:)` 写隐藏表 + 移除消息/renderedSeqs/freshSeqsThisSession/errorBySeq/重试/stagger 状态 + 落盘缓存。
   - 气泡行(文本/图片/语音，非系统行)同款 destructive contextMenu + 确认弹窗 + `.sensoryFeedback(.success)` + toast「已从本地移除」+ 停播被删语音。
4. **文档**:本报告 + `findings_群聊.md` §10 + `progress_群聊.md` + `task_plan_群聊.md`。无新源码文件，`project.pbxproj` 未动。

## W1-W6 自检

- [x] **W1 ChatDeleteStore**:范式对齐 `ChatReadStore`(keyPrefix + UserDefaults + 纯函数)，键 `dl_chat_deleted_seqs_<charId>`，存 JSON 数组；API 齐备且 `add` 幂等；空/重复/乱序/大 seq(2e9、9e12)/损坏 JSON 容错断言通过。
- [x] **W2 群聊**:缓存加载 + `applyInitial` + `applyPoll` 全过滤(renderedSeqs/freshSeqs 同步剔除)；文本/图片/语音气泡行 contextMenu「删除」红字+系统触觉+确认后 success 触觉 → confirmationDialog「删除这条消息？/仅从本地移除」→ 移除+持久；pending(seq<=0)仅内存移除不入持久；重置确认路径 `reloadAfterReset()` 同步 `removeAll("group")`；群卡 0 diff，经 `CacheStore.loadChatMessages`/`isVisibleInChat` 自动过滤。
- [x] **W3 私聊**:同款气泡 contextMenu + 确认弹窗 + 触觉 + 持久；`init` 初始缓存加载过滤 + ~747/~805/~860 三个 ingestion 点过滤；charId 使用私聊角色 id(`shenxinghui` 实测)；聊天列表/群卡/S17 新增代码 0 改动。
- [x] **W4 断言**:纯函数边界 + 隐藏过滤合成测试(删→强制重拉→不复活，内存级模拟初始/增量/缓存/重启/重置)；**45/45 通过**。
- [x] **W5 构建 + 模拟器**:标准 flag clean build 0 error(改动 3 文件 0 warning，36 行既有基线)；真数据验收:群删真实 seq 1688、私聊删真实 seq 1649 → 房内 20s 轮询、退出重进全量拉取、杀进程重启均不复活；浅色截图 3 张逐张上传。
- [x] **W6 回写**:本报告 + 三件套；临时构建/脚本/缓存/多余截图已清理(仅保留 3 张验收截图与 `s18_dsh.log`)；`git status` 仅预期交付物。

## 构建与自测证据

### xcodebuild(W5)

```
cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/dl_dd_s18_final CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```

- 结果:**XCODEBUILD_EXIT=0 / `** BUILD SUCCEEDED **` / 0 error**
- warning:**36 行**，与 S16/S17 基线一致，仅既有 `PickupCodeParser.swift`(6)/`ShiftOCRParser.swift`(6)/`SignalCollector.swift`(4)/`SettingsView.swift`(2)告警(按架构/汇总重复合计 36 行)；改动文件 `ChatService.swift`/`GroupChatView.swift`/`ChatView.swift` **0 warning**。
- 日志:`/tmp/dl_s18_build_final.log`(交付前已清理)。

### 纯函数/隐藏过滤断言(W4)

- `/tmp/dl_s18_test/main.swift` 与真实 `ChatService.swift`/`GroupChatService.swift`/`CacheStore.swift`/`AppBranding.swift`/`DreamModels.swift`/`StoryService.swift`/`MomentsService.swift` 用 `swiftc` 编译为独立可执行，`CFFIXED_USER_HOME=/tmp/dl_s18_home` 隔离 UserDefaults/缓存。
- 结果:**`S18_SELFTEST passed=45 failed=0`**。
- 覆盖:
  - ChatDeleteStore 键名(`dl_chat_deleted_seqs_group` / `_xiazhou`)、decode nil/空/损坏/非整型/重复/负值、encode 升序去重、inserting 幂等与忽略非正、filtering 保留 seq<=0 pending、add 幂等与乱序、大 seq(2e9 / 9e12)、charId 隔离、removeAll 清空、损坏串容错。
  - 私聊链:删 3 → 缓存/全量重拉/增量均不复活；新消息 6 正常；删最新 6 → 重启缓存+pollInitial 仍隐藏；隐藏表 `{3,6}` 持久化。
  - 群聊链(含系统/图片/语音行):删图片 13+语音 14 → 即使调用方把未过滤服务端快照交给缓存也不落盘(`isVisibleInChat` 剔除)；群卡 0 diff，`CacheStore.loadChatMessages` 经 `isVisibleInChat` 自动过滤；重拉不复活；新消息 15 正常；`removeAll` 重置后旧历史恢复可见；其他角色同 seq 不受影响。
- 自测目录/隔离域/缓存交付前已清理。

## 模拟器真实数据验收(W5)

- 设备:iPhone 18 Pro 模拟器(iOS 27.3，UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`)，浅色外观，安装最终构建 `DreamLanding.app`。
- 起始容器:仅 S17 真实状态(`dl_chat_read_seq_group=1688`、群缓存 seq 1677-1688)，无合成键/无隐藏键。
- **群聊删真实 seq 1688**(沈星回「倒头就睡确实是个好习惯…」)：
  - 长按气泡 → 系统 contextMenu 出现红色垃圾桶「删除」 → 点按 → 确认弹窗「删除这条消息？/仅从本地移除」→ 点「删除」；toast「已从本地移除」，容器写入 `dl_chat_deleted_seqs_group="[1688]"`，群缓存 12→11 条(seq 1677-1687，1688 立即消失)。
  - 房内继续轮询 20s(2.5s 快档 + SyncScheduler 15s)后缓存仍 11 条、OCR 无「倒头就睡确实是个好习惯」、末条为 seq 1687；杀进程重启后进入群房仍无 1688；聊天列表群卡预览为「夏以昼:来了，我在呢…」(seq 1687)，非已删的 seq 1688。
- **私聊删真实 seq 1649**(沈星回「嗯…… 我知道了。 你也是，快休息吧。」)：
  - 同款长按菜单/确认弹窗/删除；容器写入 `dl_chat_deleted_seqs_shenxinghui="[1649]"`，缓存 30→29 条(末条 1648)；toast「已从本地移除」。
  - 房内轮询 20s 后缓存仍 29 条、OCR 无「我知道了」；退出列表再进入触发全量 `fetchHistory` 后缓存仍 29 条；杀进程重启后进入私聊仍无 1649(OCR 查询 0 命中，末条气泡「睡！觉！」在屏)。
- 重启后容器最终状态:`dl_chat_deleted_seqs_group="[1688]"`、`dl_chat_deleted_seqs_shenxinghui="[1649]"`；`chat_group.json` 11 条(1677-1687)、`chat_shenxinghui.json` 29 条(无 1649)。
- **浅色截图(3 张，保留 `/tmp/dl_s18_shots/`，非仓库；逐张上传，未并发)**:
  1. `02_group_menu.png` — 群房真数据长按气泡：系统 contextMenu 红色垃圾桶「删除」。
  2. `03_group_confirm.png` — 群聊确认弹窗：「删除这条消息？」/「仅从本地移除」/ 红色「删除」。
  3. `12_private_deleted_toast.png` — 私聊删除真实 seq 1649 后：末条消失 + 顶部 toast「已从本地移除」。
- 降级/说明:
  - 群重置联动 `removeAll("group")` 仅由代码走查 + 纯函数断言覆盖；模拟器未实弹 `/new`(写端点红线，发送/重置按钮禁按)。
  - 私聊聊天列表摘要仍来自服务端 digest(会保留已删 seq 1649 的预览)：`ChatListView` 属任务书禁改区域，本地删除按范围只作用于房间与 ingestion/缓存；群置顶卡 `GroupChatCardModel` **0 diff**(S18B 回退)，数据源 `CacheStore.loadChatMessages` 经 `isVisibleInChat` 统一防线自动剔除已删消息，S18B 模拟器实测删除群最新消息 1687 后返回列表，群卡预览回退到上一条 1686。
  - iOS 27.3 的 `confirmationDialog` 实机呈现为锚定气泡样式，系统只显示破坏性「删除」按钮，取消由点按外部/下滑完成；代码中保留 `Button("取消", role: .cancel)`，属系统呈现策略。

## 红线自查

- **零后端**:`git diff -- server` 0 行；未触碰 GA 家园系统文件/数据；验收仅 App 既有只读 GET(群 poll/typing、私聊 history/chars 等)。
- **禁调真删端点**:diff 未新增任何 `ChatService.deleteAttachment`/`GroupChatService` 删除调用；既有 `removePending`/托盘撤回逻辑原样未动。
- **写端点零实弹**:未调用 `/api/msg`、`/api/upload`、`/api/att_del`、`/new`；发送按钮未按；模拟器操作仅长按/确认删除(纯本地)、导航与系统弹窗。
- **私聊零回归 / 禁改文件**:`ChatListView`/群卡 section/S17 深链代码 0 diff，`GroupChatCardModel`（含 `reloadFromCache`/`refresh`/原 `visibleCachedMessages`）经 S18B 回退后 0 diff；`MeetView.swift`/`ContentView.swift`/`HomeView.swift`/`NotificationCoordinator.swift`/`SyncScheduler.swift`/`CacheStore.swift` 0 diff；`project.pbxproj` 0 diff；无新源码文件。`ChatService.swift` 除新增 `ChatDeleteStore` 外仅给 `isVisibleInChat` 追加隐藏 seq 判定(隐藏表为空时行为与原语义完全一致)。
- **不 git commit**:工作区仅 3 个源码文件 + 三件套 + `docs/tasks/S18_TASK.md` + 本报告。
- **临时物清理**:`/tmp/dl_dd_s18`、`/tmp/dl_dd_s18_final`、`/tmp/dl_s18_test`、`/tmp/dl_s18_home`、`/tmp/dl_s18_modulecache`、`/tmp/dl_s18_build*.log` 已删除；S18B 返工临时物 `/tmp/dl_dd_s18b`、`/tmp/dl_s18b_test`、`/tmp/dl_s18b_home`、`/tmp/dl_s18b_modulecache`、`/tmp/dl_s18b_build*.log` 已删除；`/tmp/dl_s18_shots/` 保留 S18 原 3 张证据，`/tmp/dl_s18b_shots/` 保留 S18B 返工 4 张截图(均非仓库)；仓库内无新增临时脚本/日志(`s18_dsh.log`/`s18b_dsh.log` 保留且被 `.gitignore` 忽略)。

## S18B 返工记录(2026-12-31，独立审计 FAIL 第 6 项)

- **审计阻塞项**:`docs/tasks/S18_AUDIT.md` 判定 `GroupChatCardModel`(`GroupChatView.swift` 原 3 处调用 + 新增 `visibleCachedMessages` helper)违反任务书红线 3「聊天列表/群卡/S17 新增代码禁动」；审计认为该改动非必需，要求回退并同步文档。
- **数据链核验**:`GroupChatCardSection` → `GroupChatCardModel.reloadFromCache()`/`refresh()` → `CacheStore.loadChatMessages(charId: GroupChatService.groupId)`；`CacheStore.loadChatMessages` 过滤 `$0.isVisibleInChat`；`ChatMessage.isVisibleInChat` 追加 `seq > 0 && ChatDeleteStore.deletedSeqs(for: charId).contains(seq) → false`。真实群缓存行 `char_id="group"`，故回退后群卡仍自动剔除隐藏行，不会展示已删消息。
- **回退范围**:手工精确回退 `GroupChatView.swift` 中 `GroupChatCardModel` 的 3 处 `Self.visibleCachedMessages()` 为 `CacheStore.loadChatMessages(charId: GroupChatService.groupId)`，删除 `visibleCachedMessages` helper 及其注释；该区域与 HEAD 逐行一致，W2 其他合法改动未动。最终 `GroupChatView.swift` diff 为 **+80/-6**(原 +92/-9)，三源码合计 **+231/-14**。
- **构建**:标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`，`/tmp/dl_dd_s18b` 构建 exit 0 / `** BUILD SUCCEEDED **` / **0 error**；warning **36 行**与基线一致，改动 3 文件 **0 warning**；同 DerivedData 增量复跑 exit 0 / 0 warning。
- **断言**:独立 `swiftc` 编译真实仓库源码(`ChatService`/`GroupChatService`/`CacheStore` 等)在隔离 `CFFIXED_USER_HOME` 运行 **31/31 passed / 0 failed**；覆盖 `ChatDeleteStore` 纯函数/持久化边界、真实群缓存 `CacheStore.loadChatMessages` 过滤、群卡 `buildDigest` 推演(隐藏 1688 → lastSeq 1687 / 预览 `夏以昼:来了，我在呢`；再隐藏 1687 → lastSeq 1686 / 预览 `小墨:我那么大个哥呢？好好吃饭没？@夏以昼`)、未过滤快照保存/重启不复活、私聊同 seq 不受影响、pending 可见、`removeAll` 恢复。
- **模拟器真数据复核**(iPhone 18 Pro iOS 27.3，浅色；安装 S18B 构建并保留真实容器数据):
  - 前态:隐藏表 `[1688]`、群缓存 11 条(1677-1687)、聊天列表群卡预览 OCR 为 `夏以昼：来了，我在呢。我也吃过了…`(seq 1687)。
  - 进群长按最新真实消息 seq 1687(夏以昼)→ 系统 contextMenu 红色垃圾桶「删除」→ 确认弹窗「删除这条消息？/仅从本地移除」→ 删除；隐藏表变为 `[1687,1688]`，群缓存 10 条(1677-1686)，房内继续轮询 18s 后仍不复活。
  - 返回聊天列表:群卡预览回退为 `小墨:我那么大个哥呢？好好吃饭没？@夏以昼`(AX 完整标签 `...小墨:我那么大个哥呢？好好吃饭没？@夏以昼`，即 seq 1686)；群卡 16s 刷新后仍为 1686。
  - 截图 4 张保留 `/tmp/dl_s18b_shots/`(逐张上传未并发):`rework_01_group_menu_1687.png`、`rework_02_group_confirm_1687.png`、`rework_03_group_deleted_1687.png`、`rework_04_chatlist_card_rollback.png`。
- **红线复核**:`server/` 0 diff；写端点零实弹(仅长按/确认/返回等本地操作与既有只读拉取)；未改 `docs/tasks/S18_AUDIT.md`；未 git commit。

## 观察项 / 留给后续

- 隐藏表按 charId 无限追加(不裁剪)，避免旧隐藏 seq 因裁剪复活；正常使用规模很小，若未来担心 UserDefaults 体积可在服务端重置/清库时整体 `removeAll`。
- iOS 27 `confirmationDialog` 锚定气泡样式不展示 cancel 按钮(系统行为)；若后续要强制显式「取消」按钮，可评估改用 `.alert`，但会改动系统交互语言，本切片保持原生 `confirmationDialog`。
- 私聊聊天列表摘要仍显示服务端 digest(禁改)；若未来允许改列表，可用 `ChatDeleteStore` 回退预览到上一条可见消息。
- 语音/图片气泡的 contextMenu 与文本共用同一 row 容器逻辑，本轮真数据仅文本消息可删(真实历史当时无语音/图片行)，图片/语音路径由代码走查 + 断言覆盖。
