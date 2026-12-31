# S16 完成报告:群聊房间页 UI(最大切片)

- 日期: 2026-12-31
- 基线: HEAD=467de60(开始前工作区仅有未跟踪的群聊三件套 + S16_TASK.md)
- 执行: DSH headless(本会话);未 git commit
- 结论: 「相亲相爱一家人」群聊房间页 + ChatListView 置顶群卡基础版全部交付;xcodebuild clean build **BUILD SUCCEEDED / 0 error**,warning 基线零新增;自测 52 断言全过;模拟器浅/深色渲染核验通过;零后端、私聊零回归、写端点零实弹。

## 交付物

1. **`ios/DreamLanding/Services/ChatService.swift`(+9/-3)**
   - `ChatMessageMeta` 新增 `system: Bool?`:CodingKeys 同步、`init(from:)` 用 `ChatDecode.bool` 解码(兼容 `true`/`1`/`false`)、`encode(to:)` 用 `encodeIfPresent` 回环、`init` 默认 nil(既有调用点源码兼容)。
   - `ChatMessage.isSystem` 改为 `role == "system" || kind == "system" || meta?.system == true`,覆盖 `/new` 重置行(`role:assistant + meta.system:true`)与群旁白行(`role:system + meta.system:true`);私聊链路 meta 无 `system` 键 → nil,判定与旧缓存完全不变。
2. **`ios/DreamLanding/Views/GroupChatView.swift`(新,2698 行,单文件含 VM/View/纯逻辑/群卡)**
   - **纯逻辑** `GroupChatDisplayLogic`:`typingDisplayNames`/`typingText`、`shouldShowTimePill`、`shouldReloadInitial`、`insertMention(replacing:)`(UTF-16 NSRange,供单测抽取)。
   - **`GroupChatRoomViewModel`**:`messages/typingNames/isInitialLoading/loadFailed/isSyncing/sendPending/isUploading/isResetting/pendingImages/toast/restoreDraft/freshSeqs/prependAnchor`;进房 `CacheStore.loadChatMessages("group")` 秒显 → `GroupChatService.pollInitial()` → `SyncScheduler.shared.runPeriodicJob(tier:.fast, module:.chatRoom("group"))` 增量 `pollIncremental` 顺带 `fetchTyping`;seq < 本地 max → 清群缓存 + `pollInitial` 重拉;发送乐观 UI/失败恢复草稿/发送中禁用;图片上传+待发托盘+撤回;/new 手动发送与重置按钮双通道;收发/拉取后 `CacheStore.saveChatMessages(..., charId:"group")`;`isolated deinit` 清理未发图孤儿。
   - **`GroupChatView`**:结构与 ChatRoomView 对齐(顶栏/消息滚动区/typing 胶囊/输入栏),气泡按 MeetView 口径渲染——角色左头像+显示名小标+马卡龙彩铅气泡(旁白玻璃卡)、小墨右侧奶油白气泡、系统灰字居中胶囊、>300s 时间胶囊、图片气泡+全屏查看(双指/双击/拖拽)、语音波形气泡(复用 `ChatAudioController`)、typing 胶囊(三点脉冲+「A、B 正在输入…」);底栏 @ 芯片栏(全体+五角色,点击把 `@名字 ` 插入 UITextView 光标处)、待发图托盘、自动增高输入框、图片按钮、发送按钮(空文本/发送中/上传中/重置中禁用);顶栏重置按钮 → `confirmationDialog("重置群聊？")` + 「历史将从新开始」→ `GroupChatService.reset()` → 清缓存 → `pollInitial`;背景走 `ChatBackgroundBackdropView(charId:"group")` 读 `bg_all['group']`,无图回退奶油+薄荷柔光画布,深浅色动态.
   - **`GroupChatCardSection`/`GroupChatCardModel`**:ChatListView 顶部固定群卡(六格拼贴头像:五角色+小墨,`AsyncImage`+角色色块回退;`GroupChatService.buildDigest` 末条预览+相对时间+typing 小字);15s 本地轮询随 `scenePhase` 启停,回列表 `onAppear` 重读缓存;未读红点/通知聚合未做(留 S17)。
3. **`ios/DreamLanding/Views/ChatView.swift`(+10/-0)**
   - 仅 `ChatListView` body 增加 `groupSection` 一行,并新增 `groupSection` 计算属性(`GroupChatCardSection` + 间距/背景);既有角色行、NavigationLink、ChatListViewModel/ChatRoomView/ChatRoomViewModel 一行未改。
4. **`ios/DreamLanding.xcodeproj/project.pbxproj`(+4 行)**
   - `GroupChatView.swift` 注册:fileRef `D5E2A1000000000000000011`、buildFile `D5E2A1000000000000000012`、Views group、主 App Sources build phase;未动 Widget target;`plutil -lint` OK。
5. **文档**:`docs/tasks/S16_DONE.md`(本文件)、`progress_群聊.md`、`findings_群聊.md`(§8)、`task_plan_群聊.md`。

## W1-W8 自检

- [x] **W1**:`meta.system` 解码/编码/默认值;`isSystem` 补 `meta.system == true`;私聊推演与断言通过(私聊 meta 无 system → nil;role/kind=system 仍命中;旧缓存兼容;encodeIfPresent 省略 nil 不污染缓存)。
- [x] **W2**:VM 全部状态与链路(缓存秒显→全量→快档增量→typing→seq 回退→发文本/图→重置→缓存回写)。
- [x] **W3**:房间页结构/顶栏/消息流/typing 胶囊/输入栏;角色马卡龙气泡+头像+显示名;小墨右侧奶油白;系统胶囊;时间胶囊;图片/语音气泡;群底图+浅奶油薄荷绿玻璃卡片;Mock/真实数据及深浅色渲染核验。
- [x] **W4**:@ 芯片栏(全体+五角色,横滑,光标处插入 UTF-16 逻辑);文本框/图片按钮/发送;空文本/发送中/上传中禁用;Dynamic Type 语义字体。
- [x] **W5**:重置按钮 + confirmationDialog 文案 + reset() + 清群缓存 + pollInitial 重拉;重置中按钮禁用/loading。
- [x] **W6**:ChatListView 顶部固定群卡 section,加载/失败/空态均兼容;不改既有角色行逻辑;NavigationLink → GroupChatView。
- [x] **W7**:xcodebuild clean build 0 error;warning 与 S15 基线一致零新增;纯函数/模型/缓存自测 52 断言全过;模拟器浅/深色渲染核验。
- [x] **W8**:三件套回写 + 本报告;临时产物全部清理;未 git commit。

## 构建与自测证据

### xcodebuild(W7)

```
cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/dl_dd_s16_final CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```

- 结果:**exit 0 / `** BUILD SUCCEEDED **` / 0 error**
- warning:**36 行**,与 S15 基线相同(仅 `PickupCodeParser.swift` / `ShiftOCRParser.swift` / `SignalCollector.swift` / `SettingsView.swift` 既有告警);改动/新增文件 `ChatService.swift` / `ChatView.swift` / `GroupChatView.swift` **0 warning**
- 日志:`/tmp/dl_s16_build_final.log`(交付前已清理)

### 逻辑自测(W7)

- 方法:从 `GroupChatView.swift` 抽取 `// MARK: - 群聊纯逻辑` 段,与真实 `ChatService.swift` / `GroupChatService.swift` / `CacheStore.swift` / `AppBranding.swift` / `DreamModels.swift` 等用 `swiftc` 编译独立可执行自测;`CFFIXED_USER_HOME=/tmp/dl_s16_home` 隔离缓存目录。
- 结果:**ALL 52 ASSERTIONS PASS**。
- 覆盖项:
  - W1:重置行 `meta.system:true` 解码/isSystem/buildDigest 原文截 20 无前缀;`meta.system:1` 兼容;`false` 非系统;旧 JSON 无 system → nil;encode 回环保留 system、nil 省略键;私聊 `mode:"chat"` 行非系统;`role/kind==system` 仍系统。
  - buildDigest:speaker 预览、旁白/system 截断、媒体占位、空白折叠、空消息、typingIds 透传。
  - 纯逻辑:typing 映射/去重/空过滤、1/2/3 人文案;时间胶囊首条及 300/301 边界;seq 回退多组边界;@ 插入(空串/中间光标/选区替换/emoji UTF-16/越界 clamp)。
  - 群缓存:5 类群行(用户/角色/speaker/系统重置/图片/语音)往返保留 speaker/system/dur;35 条→保留 seq 6...35 共 30 条;空保存清缓存。

### 模拟器渲染核验(额外自检)

- 设备:iPhone 18 Pro 模拟器(iOS 27.3);`xcrun simctl` install/launch/screenshot/appearance(宿主 `serve-sim` 因 node PATH 缺失不可用,交互点击未用于自动化)。
- 通过仅本机、测试后已还原的临时路由补丁(未入库)核验:
  - 真实只读群数据:房间加载真实群消息(测试时缓存 13 条),`bg_all['group']` 底图正常,角色马卡龙气泡+显示名、小墨奶油白气泡、系统胶囊正常;浅色/深色渲染正常。
  - 置顶群卡:列表顶部固定卡片正常,真实缓存摘要显示 `（黎深欲言又止…）` + 相对时间 + 六格真实头像;深浅色正常。
  - 合成视觉夹具:旁白玻璃卡、语音波形气泡(播放按钮/波形/时长)、typing 胶囊(不遮末条消息)、两行输入框自动增高+启用态发送按钮渲染正常。
- 修复的渲染问题:typing 胶囊与末条消息重叠(底部预留改到 ScrollView 锚点之前);语音按钮命中区域过宽(frame 移出 Button label 并限制 maxBubbleWidth);图片气泡上限调为 180×240 与私聊对齐。

## 红线自查

- **零后端改动**:`git diff -- server` 0 行;未修改 GA家园系统任何文件/数据,仅只读查看源码与 App 自身只读 GET。
- **私聊零回归**:`ChatRoomView` / `ChatRoomViewModel` / `MeetView` 零改动;`ChatView.swift` diff 仅 +10 行(新增群卡 section);W1 对私聊路径的不变式已逐条推演并断言(见上)。
- **写端点零实弹**:未调用 `/api/msg`、`/api/upload`、`/api/att_del`、`/new`、`/retry`;仅运行既有只读 GET(poll/typing/chars/config)。
- **不 git commit**:执行侧未暂存/未提交;工作区仅预期交付物 + 三件套 + S16_TASK + 本报告。
- **新文件注册**:仅新增 `GroupChatView.swift` 一个源文件,手工 4 行入 pbxproj,`plutil -lint` OK,主 App target only。
- **临时产物**:`/tmp/dl_s16_*`、`/tmp/dl_dd_s16*`、临时自测/截图/备份均已清理;仓库内无新增临时脚本/日志(`s16_dsh.log` 为调用方日志且被 `.gitignore` 忽略)。

## 留给后续切片

- **S17**:群卡未读红点/通知聚合尚未接入;群房间使用 `.chatRoom("group")` 快档 job,做通知聚合时注意 SyncScheduler `suppressedChatCharIds` 会包含 `"group"`;HomeView 菜单直达群聊入口未做。
- **S18**:群/私聊气泡长按删本地缓存未做;`buildDigest` 与 web 群卡分隔符差异(ASCII `:` vs 全角 `：`)沿用 S15 口径;语音只收不发(无录音)。
- 已知环境备注:宿主 `ios_sim_*` 点击工具依赖 `serve-sim` 与 node(本次 PATH 缺失),后续如需 UI 自动化需先修复宿主 PATH 或安装 AXe。
