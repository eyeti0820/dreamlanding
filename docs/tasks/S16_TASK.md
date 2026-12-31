# S16 任务书:群聊房间页 UI(最大切片)

> 你是本仓库的执行工程师,前端设计用 **impeccable skill**。动手前先通读本文件+仓库根三件套(task_plan_群聊/findings_群聊/progress_群聊)+docs/tasks/S15_TASK.md、S15_AUDIT.md(观察项)、S15_DONE.md(关键口径)。

## 0. 目标
交付「相亲相爱一家人」群聊房间页(GroupChatView)+ ChatListView 置顶群卡(基础版,未读红点/通知聚合留 S17)。完成后 App 内可完整走通:进群→看历史→发文本/图→收角色回复(多角色气泡+speaker名)→typing 指示→@芯片→重置(确认弹窗)。

## 1. 红线(违者返工)
1. **零后端改动**(不碰 GA家园系统/8795 服务)
2. **私聊零回归**:ChatRoomView/ChatRoomViewModel 不许动;ChatListView 只许「新增置顶群卡 section」,既有角色行逻辑一行不改
3. **isSystem 口径修正**放本片做(见 W1),修正后须回归推演私聊路径(meta.system 私聊后端不置位→无影响,写进自检)
4. 写端点(/api/msg /api/upload /group/new)**禁实弹**;GET /chat/api/group/typing 只读探针允许
5. 不 git commit(总控统一提交);临时产物只进 /tmp 并收尾清理
6. 新 Swift 文件必须手工注册进 pbxproj(参考 S15 的 D5E2A1...000F/0010 四行模式,新 ID 用 D5E2A1000000000000000011/12 顺延,plutil -lint 验证)

## 2. 契约与口径速查(全文见 findings_群聊.md §2)
- 数据层全部用 S15 的 GroupChatService(pollInitial/pollIncremental/fetchTyping/sendMessage/uploadImage/reset/buildDigest/speakerName),不要重造网络层
- 群消息行:role=assistant 时 `meta.speaker`=角色 id(xiazhou/qinche/lishen/shenxinghui/qiyu),`speakerName(for:)` 出显示名;user=小墨;**/new 重置行=role:assistant+meta.system:true**
- 增量轮询:since=本地 maxSeq;若 poll 返回 seq < 本地 maxSeq(重置后回退)→ 触发 pollInitial 全量重拉+清本地缓存
- typing:GET /api/group/typing → `{typing:[id]}`,只认这个端点;转显示名拼「A、B 正在输入…」
- 群缓存:CacheStore.loadChatMessages/saveChatMessages(charId:"group")(S15 实测放行+trim30)
- 群底图:后端 bg_all['group'](媒体走 /chat/media/…,拼法参考 ChatBackgroundStore 现有私聊底图逻辑,charId 传 "group")
- 语音:角色语音气泡只收不发(对齐私聊现状),播放复用 ChatAudioController;图片收发复用 ChatRoomView 的 PendingImage/PhotosPicker/全屏查看(2240 行起)模式,但**代码复制进新文件或提炼,不改 ChatView.swift 本体**

## 3. 工作项
- **W1 isSystem 修正**:ChatMessage 的系统行判定补 `meta.system == true`(/new 重置行),改 ChatService.swift;自检含私聊推演
- **W2 GroupChatRoomViewModel**(@MainActor ObservableObject,新文件):messages/typingNames/isInitialLoading/sendPending 状态;进房=loadChatMessages("group") 先渲染缓存再 pollInitial;开房期间用 SyncScheduler 快档驱动增量 poll(参考 ChatRoomViewModel 535-1121 的调度/PrependAnchor 平滑滚动/Task 取消模式);poll 顺带 fetchTyping;收发后 saveChatMessages("group");seq 回退→全量重拉
- **W3 GroupChatView 房间页**(新文件 Views/GroupChatView.swift):
  - 结构对齐 ChatRoomView(顶栏/消息滚动区/typing 胶囊/输入栏),渲染口径对齐 MeetView 气泡(MeetCharacterTone 五角色马卡龙色,2703-2986 组件气质)
  - 角色气泡:左,角色头像+「显示名」小字,气泡用该角色马卡龙浅色;**小墨气泡:右侧白/奶油白**;系统行:灰字居中胶囊(含 /new 重置行,经 W1 识别)
  - 时间胶囊:>300s 间隔才显示(对齐 web groupRender 口径,findings §2)
  - 图片气泡:缩略图圆角+点开全屏(复用模式);语音气泡:波形/时长+点击播放(复用 ChatAudioController 模式)
  - 背景:群底图 bg_all['group']+浅奶油薄荷绿基调磨玻璃卡片感(苹果原生卡片审美,深浅色动态,对齐仓库现有配色做法)
- **W4 输入栏**:@芯片栏(五角色显示名+「全体」,横滑 chips,点击把「@名字 」插入输入框光标处)+文本框+图片按钮(PhotosPicker)+发送;发送中/空文本禁用(对齐 ChatRoomView 口径)
- **W5 重置**:顶栏 toolbar 按钮(arrow.counterclockwise 图标)→ confirmationDialog「重置群聊?历史将从新开始」→ GroupChatService.reset() → 清群缓存 → pollInitial 重拉
- **W6 ChatListView 置顶群卡(基础版)**:列表顶部固定 section(在既有角色列表之外、空列表/加载态兼容):六格拼贴头像(五角色+小墨,复用现有头像加载逻辑,失败回退色块)+GroupChatDigest 预览(缓存消息 buildDigest:末条预览+时间)+typing 态小字;NavigationLink → GroupChatView(跟随 442 行既有 NavigationLink 模式);未读红点/通知聚合=留 S17,不做
- **W7 构建自检**:xcodebuild 全量(模板=progress_群聊.md 审计段)0 error;warning 集合与 S15 基线比对零新增;逻辑自测(纯函数用 swift 单文件跑,对齐 S15 自测法:seq 回退/typing 名单转换/preview 截断/@插入格式)
- **W8 回写**:progress_群聊.md 记执行日志;findings_群聊.md 追加新发现(尤其 UI 口径坑);完成自述写 docs/tasks/S16_DONE.md;git status 干净(只有预期交付物+三件套+本任务书)

## 4. 交付物清单
- 改:ios/DreamLanding/Services/ChatService.swift(W1)
- 改:ios/DreamLanding/Views/ChatView.swift(**只许动 ChatListView 新增群卡 section**,其余结构禁改)
- 新:ios/DreamLanding/Views/GroupChatView.swift(房间页+VM;或拆 GroupChatViewModel.swift 均可,pbxproj 同步注册)
- 改:ios/DreamLanding.xcodeproj/project.pbxproj
- 改:docs/tasks/S16_DONE.md(新)+ 三件套回写
