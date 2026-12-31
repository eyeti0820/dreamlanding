# S17 任务书:群未读红点+通知聚合+主页入口

> 你是本仓库的执行工程师,前端设计用 **impeccable skill**。动手前先读 task_plan_群聊.md、findings_群聊.md(§2契约+§8)、progress_群聊.md、docs/tasks/S16_TASK.md+S16_AUDIT.md(观察项)+S16_DONE.md。

## 0. 目标
群聊的「未读感知」三件套:①群卡红点+数字 ②系统通知聚合(群开着不弹、关着才聚合一条) ③主页 bento 卡直达入口。完成后:收到新群消息→主页/列表红点更新→点通知或卡片进群→红点清零。

## 1. 红线(违者返工)
1. **零后端改动**(server/ 不碰)
2. **私聊零回归**:NotificationCoordinator 既有 evaluate(digests:) 私聊路径语义不变;ChatRoomView/MeetView/ContentView 结构禁改
3. **写端点禁实弹**(/api/msg /api/upload /new /reset 等);GET(群 poll/typing)只读可用
4. 不 git commit;新文件入 pbxproj 手工注册;临时测试补丁截图后必须还原
5. 模拟器通知测试:不得真实改后端数据;可用合成本地通知请求验证 UI,但代码路径须以真实 GET 数据自测

## 2. 现状锚点(已侦察,勿重找)
- `GroupChatView.swift:436` 群房间=`SyncScheduler.runPeriodicJob(tier:.fast, module:.chatRoom("group"))` → **抑制集合已自动含 "group"**(SyncScheduler.swift:154 suppressedChatCharIds 取 .chatRoom/.meetRoom 的 charId),群房间开着时群通知天然被抑制
- 群房间**尚未做** markRead/seed(ChatView 私聊口径:620 进室 markRead(lastSeq)+clear通知、758 滚动 markRead、857 渲染 maxSeq、1061 实时 realSeq)
- `NotificationCoordinator.swift:120 evaluate(digests:suppressedCharIds:)`:title=displayName body="有 N 条未读消息",identifier(for:)/notifiedCount/Seq 键(:95-103),`clear(charId:)`(:110)
- 触发链:`SyncScheduler.swift:49` unreadCheck 内部 job(15s)→`fetchChatDigests`(:351)→`ChatUnreadNotifier.evaluate`(:391);fetchChatDigests 只含私聊 digest(服务端 /api/digests 不含群)
- 群 digest 本地聚合:`GroupChatService.buildDigest(messages:typingIds:)`(GroupChatView.swift:2454 已在用);群卡现状=ChatListView 置顶 section(本地 15s 自轮询,S16 审计观察:可与调度器合并=本切片顺手项,非强制)
- `ChatReadStore`(ChatService.swift:~650):readSeq/seedIfNeeded/markRead,charId 通用,群用 "group" 即可
- HomeView bento 菜单:`NavigationLink(value: HomeRoute.xxx)` 模式(546 todos/575 periods/643 shifts),`enum HomeRoute{todos,periods,shifts,weather,smartHome}`,卡内 homeIcon+标题+副题+homeCard(color:) 造型
- 深链:ChatView.swift:285 `navigationDestination(item:$deepLinkDigest)`,既有 chat 深链口径见 ChatView/GaiaNavigation 代码

## 3. 工作项
- **W1 群已读口径**:GroupChatRoomViewModel 对齐私聊四点(进室 seed+markRead+clear、滚动、渲染、实时),ChatReadStore charId="group";ChatUnreadNotifier.clear(charId:"group") 同步清系统通知
- **W2 通知聚合**:NotificationCoordinator 新增群聚合通道(独立函数,勿动私聊 evaluate):title="相亲相爱一家人" body="有 N 条新消息",N=自上次通知以来群新消息数(记 notifiedGroupCount/Seq,口径对齐私聊键结构);identifier 独立("group");deepLink 指向群房间
- **W3 触发接线**:runChatUnreadCheck 里在私聊 digest 之后追加群 digest 评估:用 GroupChatService 只读增量(poll since=本地已知最大 seq 或 digest.lastSeq),**单飞/缓存对齐既有风格,勿额外起定时器**;评估时 suppressedCharIds 已含 "group" 则跳过通知但更新基线
- **W4 群卡红点**:置顶群卡右上角红点+数字(unread=max(0,digest.lastSeq-readSeq("group")),首次 seedIfNeeded 基线=当前 lastSeq 防历史轰炸);红点样式对齐私聊行;刷新频率保持现状
- **W5 主页入口**:HomeView bento 新卡「相亲相爱一家人」(person.3.fill 或六格迷你头像,S17 自定;配色从既有 bento 色板选,impeccable 打磨)+HomeRoute 新 case+navigationDestination→GroupChatView(直推房间页);主页与群状态联动不要求(卡为静态入口+可选红点,红点数据源用 ChatReadStore+GroupChatService 缓存,拿不到就不显示,勿为此加轮询)
- **W6 构建自检**:xcodebuild 0 error(独立 dd 路径,命令见 progress_群聊.md);warning 与 S16 基线(36行)比对零新增;纯函数断言自测(未读计数/聚合N/抑制跳过/清零)写 /tmp 并跑
- **W7 模拟器验收**:浅色+深色截图:主页新卡、群卡红点(可用本地合成消息数据驱动 UI,不改后端);通知外观用一条本地合成 UNNotificationRequest 验证样式(测试后清理);临时补丁还原
- **W8 回写**:findings(§9 新发现)/progress/task_plan;写 docs/tasks/S17_DONE.md;git status 仅预期交付物

## 4. 交付物清单
- 改:Services/NotificationCoordinator.swift(W2,只增不改私聊路径)
- 改:Services/SyncScheduler.swift(W3,runChatUnreadCheck 内追加,注意勿破坏既有缓存语义)
- 改:Views/GroupChatView.swift(W1)
- 改:Views/ChatView.swift(W4,仅群卡 section,其余禁改)
- 改:Views/HomeView.swift(W5,bento 卡+路由)
- 视情况改:Services/GroupChatService.swift(若需公开只读增量 helper)
- 新:docs/tasks/S17_DONE.md
- pbxproj 仅在新增文件时动
