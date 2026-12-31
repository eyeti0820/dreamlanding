# 群聊接入 — 进度日志

## 2026-12-31 · 摸底与对齐(总控 GA)
- 后端群分支契约摸清(poll/typing/msg/upload/reset 口径+消息字段+渲染规范),见 findings_群聊.md §2
- App 资产盘点:ChatService 可复用(poll/send/upload 带 charId)、CacheStore 按 charId 泛化、ChatRoomView/MeetView 为 UI 底座;缺口=meta.speaker/群 typing 端点/群卡聚合
- 主人对齐终版决策 6 项(入口/通知聚合/@芯片/重置确认/长按删本地(群+私聊)/UI 主题),见 findings_群聊.md §1
- 建立三件套(task_plan_群聊/findings_群聊/progress_群聊)+S15 任务书(docs/tasks/S15_TASK.md)
- 下一步:开 Xcode → DSH headless 派单 S15 → 子 agent 审计 → commit

## 2026-12-31 · S16 收官 + S17 派单
- S16_COMMIT=698e195(10 文件 3074+;审计 10/10 PASS+83/83 断言);s16_*.log 移 /tmp/dl_s16_logs/
- S17 侦察锚点:群房=module .chatRoom("group")@GroupChatView:436(通知抑制天然生效)| markRead 私聊口径=ChatView 620/758/857/1061 | 通知链=SyncScheduler:49 unreadCheck(15s)→fetchChatDigests→ChatUnreadNotifier.evaluate:391 | HomeRoute{todos,periods,shifts,weather,smartHome}+bento NavigationLink 模式 546/575/643 | ChatReadStore charId 通用
- S17 任务书已建(W1 群已读/W2 通知聚合"相亲相爱一家人:N条新消息"/W3 unreadCheck 接线/W4 群卡红点/W5 主页bento入口/W6构建+断言/W7模拟器验收/W8回写);派单记录:

- S15_COMMIT=467de60(9 文件,审计 8/8 PASS);s15_*.log 移 /tmp/dl_s15_logs/
- UI 侦察:ChatView(2348 行,ChatListView 252/ChatRoomView 1141/录音无→语音只收不发/导航=NavigationLink 442);MeetView(2987 行,MeetCharacterTone 80/气泡组件 2703-2986/ChatBackgroundBackdropView 413);HomeView(1259 行,S17 菜单入口)
- S16 任务书已建(docs/tasks/S16_TASK.md):W1 isSystem 修正/W2 VM/W3 房间页/W4 @芯片栏/W5 重置/W6 置顶群卡基础版/W7 构建自检/W8 回写;派单记录:
- (待填:PID/log)
- Xcode 开 ios/DreamLanding.xcodeproj(PID 20493);DSH headless 派单 PID 20815,任务书=docs/tasks/S15_TASK.md
- log: s15_dsh.log(仓库根);启动 ~20s 已完成三件套+任务书阅读,进入 ChatService/CacheStore/pbxproj 结构分析
- 派单前环境核查:无 GLM/dsh 并发会话(串行纪律 ✓)
- DSH 完成 W1-W6(约 12 分钟):speaker 三处对称改/GroupChatService.swift(139行全API)/pbxproj 恰4行/独立 xcodebuild **BUILD SUCCEEDED 0 error**/自测全过(speaker 解码/旧缓存兼容/群缓存5类消息往返/buildDigest 10项)
- GA 侧 diff 复核:Views/server 零改动 ✓,改动面=ChatService(+14/-3)+pbxproj(+4)+新文件3个 ✓
- 独立审计已派单:DSH PID 30003(新会话),log=s15_audit.log,审计报告=docs/tasks/S15_AUDIT.md(含独立重跑构建+后端源码交叉核对+typing线上只读探针)

## 2026-12-31 · S15 服务层(零 UI)执行完成(DSH 执行,待独立审计)
- 执行范围:W1-W6 全部完成;未 git commit
- 红线自查:零后端改动(`git diff -- server` = 0 行);零 UI 改动(Views/ChatView.swift、Views/MeetView.swift diff = 0 行);私聊调用点/签名无改动;未调用任何写端点(/api/msg、/api/upload、/new 仅静态薄封装,零实弹);仅只读探活 GET /chat/api/group/typing 一次;未引入第三方依赖
- 改动文件:
  - 改 `ios/DreamLanding/Services/ChatService.swift`:ChatMessageMeta 增 `speaker: String?`(CodingKeys + decode + encodeIfPresent + init 默认 nil);ChatMessage 增 `speakerId`;`ChatService.perform` 仅 `private`→internal 可见性放宽(供 GroupChatService 复用,无其他重构)
  - 新 `ios/DreamLanding/Services/GroupChatService.swift`:GroupChatService(groupId/fetchTyping/pollInitial/pollIncremental/sendMessage/uploadImage/reset/buildDigest)+ GroupChatDigest + GroupChatTypingResponse;五人组 id→显示名映射硬编码本文件
  - 改 `ios/DreamLanding.xcodeproj/project.pbxproj`:新文件 fileRef + Services group + 主 App Sources build phase 三处(未新增 target,未动 Widget)
  - `ios/DreamLanding/Services/CacheStore.swift` 未改(群行过滤验证全放行,见 findings §7)
- W1-W6 勾选:
  - [x] W1 ChatMessageMeta.speaker + ChatMessage.speakerId
  - [x] W2 GroupChatService.swift:fetchTyping/pollInitial/pollIncremental + send/upload/reset 薄封装;GroupChatTypingResponse Codable,解码失败 catch 打日志返回 `[]`(不抛解码错误)
  - [x] W3 群缓存口径验证:`isVisibleInChat` 仅滤 meet/mode_evt/“—— 意识同步”,群行(speaker/voice/image_*/system/user)全放行;save/load `charId=="group"` 过滤放行;35 条实测回环保留最近 30 条(seq 6...35),30 条窗口生效;无需改 CacheStore
  - [x] W4 GroupChatDigest + buildDigest(messages:typingIds:):空数组 preview="" lastSeq=0;图片/语音/文本/user/系统/角色映射按任务书口径
  - [x] W5 project.pbxproj 注册新文件(仅主 App iOS target)
  - [x] W6 xcodebuild 全量 clean build + 自检清单(见下)
- 构建命令与结果:
  - `cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s15 CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build`
  - 结果:**BUILD SUCCEEDED**(exit 0,0 error);warning 仅既有基线 9 类(PickupCodeParser/ShiftOCRParser/SignalCollector/SettingsView,双架构 36 行),改动/新增文件 `ChatService.swift`/`GroupChatService.swift`/`CacheStore.swift` **0 warning**;日志 `/tmp/dl_s15_build.log`(交付前已清理)
- typing 契约实探(只读一次):
  - `GET https://macbook-pro.tailbcb960.ts.net/chat/api/group/typing` → HTTP/2 200,`content-type: application/json`,body `{"typing":[]}`(13 bytes;无人在打字时为空数组)
- 自检清单(逐条核对):
  - [x] 私聊路径 grep/git diff:`git diff -- ios/DreamLanding/Views/ChatView.swift` 0 行;ChatRoomView/ChatView/MeetView 私聊调用点零改动;既有签名兼容(speaker 默认 nil,perform 仅放宽可见性)
  - [x] speaker 解码:合成 JSON `{"role":"assistant","kind":"content","content":"hi","meta":{"speaker":"夏以昼"}}` 经 ChatMessage 解码 → `meta.speaker=="夏以昼"`、`speakerId=="夏以昼"`;编码回环保留
  - [x] 旧缓存兼容:无 meta.speaker 的旧 JSON → `speaker==nil` 不炸;无 meta 行 → `speakerId==nil` 不炸
  - [x] 群缓存:5 条群消息(user 文本/assistant 文本 speaker/voice/image_out/系统行)经 `saveChatMessages`/`loadChatMessages(charId:"group")` 回环 5/5 不丢行,speaker/media_path/dur 保留
  - [x] typing 契约:实探响应 `{"typing":[]}`,已记录 findings §7;未依赖 poll.typing
  - [x] buildDigest:样例断言全 PASS——空消息 preview=""/lastSeq=0;user `小墨:你好 世界 测试`(空白折叠);assistant `夏以昼:`+截 20 字;image_out `秦彻:[图片]`;voice `黎深:[语音]`;user 图片 `小墨:[图片]`;系统行原文/截 20 字;乱序取 max seq;typingIds 透传;GroupChatTypingResponse 解码数组
- 自测方式与清理:临时 swiftc 自测脚本 `/tmp/dl_s15_selftest`(未入库,交付前已删),CacheStore 用 `CFFIXED_USER_HOME=/tmp/dl_s15_home` 隔离并清宿主缓存;`/tmp/dl_dd_s15`、`/tmp/dl_s15_*` 临时物交付前已清理;仓库内无新增临时脚本/日志(`s15_dsh.log` 为调用方日志且被 `.gitignore` 的 `*.log` 忽略,未入库)
- 完成声明:S15 服务层全部交付物完成、构建通过、自检清单全勾;待总控派独立审计后统一 commit(执行侧未 git commit)。

## 2026-12-31 · S16 群聊房间页 UI(最大切片)执行完成(DSH 执行,待独立审计)
- 执行范围:W1-W8 全部完成;未 git commit;基线 HEAD=467de60(工作区原有未跟踪三件套+S16_TASK)
- 交付物:
  - 改 `ios/DreamLanding/Services/ChatService.swift`(+9/-3):`ChatMessageMeta` 增 `system: Bool?`(CodingKeys/decode via `ChatDecode.bool`/encodeIfPresent/init 默认 nil);`ChatMessage.isSystem` 补 `meta?.system == true`(对齐 web `groupIsSystem`,覆盖 /new 重置行)
  - 新 `ios/DreamLanding/Views/GroupChatView.swift`(单文件,2698 行):
    - `GroupChatDisplayLogic` 纯逻辑:typing 名单转换/文案、时间胶囊阈值、seq 回退判定、`@` 光标处插入(UTF-16 NSRange)
    - `GroupChatRoomViewModel`:缓存秒显→pollInitial→SyncScheduler `.fast` `.chatRoom("group")` 增量 poll+顺带 fetchTyping;发送乐观 UI/失败草稿恢复;/new 手动发送与重置按钮双通道;发图上传/待发托盘/撤回;seq 回退→清缓存+pollInitial;收发/拉取后 `saveChatMessages("group")`
    - `GroupChatView`:顶栏(六格拼贴头像+标题+成员数/typing 字幕+玻璃返回/重置按钮)、消息流(时间胶囊/系统灰字胶囊/角色马卡龙彩铅气泡+玻璃旁白/小墨右侧奶油白气泡/图片全屏查看/语音波形气泡/typing 胶囊)、底部(@ 芯片栏 全体+五角色、待发图托盘、UITextView 自动增高输入框+光标插入、图片按钮、发送按钮禁用口径)、重置 confirmationDialog「重置群聊？」+「历史将从新开始」、加载/失败/空状态、深浅色动态配色
    - `GroupChatCardSection`/`GroupChatCardModel`:ChatListView 置顶群卡基础版(六格拼贴头像+GroupChatService.buildDigest 预览/时间+typing 小字；15s 本地轮询随 scenePhase 停止；未读红点/通知聚合未做留 S17)
  - 改 `ios/DreamLanding/Views/ChatView.swift`(+10/-0):仅 ChatListView body 增加 `groupSection` 一行 + 新增 `groupSection` 计算属性;既有角色行/NavigationLink/模型逻辑一行未改
  - 改 `ios/DreamLanding.xcodeproj/project.pbxproj`(+4 行):GroupChatView.swift fileRef `D5E2A1000000000000000011` / buildFile `D5E2A1000000000000000012`,仅主 App target;`plutil -lint` OK
  - 文档:`progress_群聊.md`/`findings_群聊.md`/`task_plan_群聊.md` + 新建 `docs/tasks/S16_DONE.md`
- W1-W8 勾选:
  - [x] W1 isSystem 口径修正(meta.system 解码/编码/私有路径兼容校验)
  - [x] W2 GroupChatRoomViewModel(状态/缓存/全量+增量/typing/seq 回退/发送/发图/重置)
  - [x] W3 GroupChatView 房间页(MeetView 气泡口径+浅奶油薄荷绿玻璃卡片+群底图 bg_all['group'])
  - [x] W4 @ 芯片栏 + 光标处插入 + 输入栏禁用口径
  - [x] W5 顶栏重置按钮 + confirmationDialog + reset()→清缓存→pollInitial
  - [x] W6 ChatListView 置顶群卡基础版(固定 section,兼容加载/失败/空态;不改角色行)
  - [x] W7 xcodebuild 0 error + 自测(52 断言全过)+ 模拟器浅/深色渲染核验
  - [x] W8 回写三件套 + docs/tasks/S16_DONE.md
- 构建命令与结果:
  - `cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s16_final CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build`
  - 结果:**BUILD SUCCEEDED**(exit 0,0 error);warning 36 行与 S15 基线一致(仅 PickupCodeParser/ShiftOCRParser/SignalCollector/SettingsView 既有告警);改动/新增文件 `ChatService.swift`/`ChatView.swift`/`GroupChatView.swift` **0 warning**
  - 日志 `/tmp/dl_s16_build_final.log`(交付前已清理)
- 逻辑自测(纯函数+真实模型/缓存):
  - 从 `GroupChatView.swift` 抽取 `// MARK: - 群聊纯逻辑` 块,与真实 `ChatService.swift`/`GroupChatService.swift`/`CacheStore.swift` 等用 `swiftc` 编成独立可执行文件,`CFFIXED_USER_HOME=/tmp/dl_s16_home` 隔离运行 → **ALL 52 ASSERTIONS PASS**
  - 覆盖:meta.system 解码 true/1/false、编码回环保留/缺省省略、旧缓存无 system 兼容;私聊 row(mode=chat 无 system)执法不变;role/kind=system 仍系统行;/new 行 isSystem 且 buildDigest 得原文截 20 无 speaker 前缀;speaker 行预览/媒体占位/空白折叠/截断;typing 名单去重过滤+1/2/3 人文案;时间胶囊 >300s(300 不显示、301 显示);seq 回退多组边界;@ 插入(空串/中间光标/选区替换/emoji UTF-16/越界 clamp);群缓存 5 类行往返保留 speaker/system/dur,35→30 窗口,空保存清缓存
- 模拟器渲染核验(iPhone 18 Pro / iOS 27.3,临时视觉路由补丁仅本机测试后已还原,未入库):
  - 真实只读数据:群房间加载到 13 条真实消息(bg_all['group'] 底图、夏以昼/祁煜角色马卡龙气泡+名字小标、小墨奶油白气泡、系统灰字胶囊、固定群卡真缓存预览+相对时间);浅色/深色均正常
  - 合成视觉夹具(临时补丁后已还原):旁白玻璃泡/语音波形气泡/typing 胶囊/两行输入框自动增高/发送按钮启用态;验证过程中修复 typing 胶囊遮挡末条消息(底部留白放到 anchor 之前)与语音按钮命中区域过宽问题
- 红线自查:
  - 零后端改动:`git diff -- server` 0 行;GA家园系统仅只读查看,未写入任何文件/数据
  - 私聊零回归:`git diff -- ios/DreamLanding/Views/ChatView.swift` 仅 +10 行(new section),ChatRoomView/ChatRoomViewModel/MeetView 0 改动;W1 推演:私聊后端 meta 无 system 键→解码 nil,isSystem 原 role/kind 判定不变,旧缓存 JSON 无 system 解码不炸,encodeIfPresent 不写出 system 键
  - 写端点零实弹:/api/msg、/api/upload、/api/att_del、/new 未真实调用;仅只读 GET(群 poll/typing、chars/config 等 App 既有只读拉取);自测全本地
  - 新文件已手工入 pbxproj(4 行,ID 0011/0012,主 App target,plutil OK)
  - 未 git commit;临时脚本/截图/构建产物仅在 `/tmp` 且交付前清理(仓库内无杂物)
- 完成声明:S16 全部交付物完成、构建 0 error、自测/渲染核验通过;待总控派独立审计后统一 commit(执行侧未 git commit)。

## 2026-12-31 · S17 未读红点+通知聚合+主页入口 收尾完成(DSH 收尾,待独立审计)
- 执行范围:W1-W8 收尾(前会话已完成实现落盘;本会话仅删 fixture、复验、真实数据视觉验收、回写文档);未 git commit;基线 HEAD=698e195;源码净改动 6 文件 +383/-10 行(不含文档)
- 交付物:
  - 改 `ios/DreamLanding/Services/GroupChatService.swift`(+68/-0):`GroupUnreadDecision`/`GroupUnreadPolicy`(未读计数/通知 N/抑制/清零决策)+ `GroupChatService.unreadCount(lastSeq:defaults:)`(`seedIfNeeded` 防历史轰炸)+ `cachedUnreadCount(defaults:)`(本地缓存红点数据源,无轮询)
  - 改 `ios/DreamLanding/Services/NotificationCoordinator.swift`(+72/-0,仅追加):`ChatUnreadNotifier.evaluateGroup(_:suppressed:)` 群聚合独立通道(title `相亲相爱一家人` / body `有 N 条新消息` / identifier `chat-unread-group` / deep_link `dreamlanding://chat?char_id=group`;notified 键 `dl_chat_notified_unread_group`/`dl_chat_notified_seq_group`);私聊 `evaluate`/`clear` 无删除行
  - 改 `ios/DreamLanding/Services/SyncScheduler.swift`(+98/-0):`runChatUnreadCheck` 追加 `fetchGroupChatDigest(force:maxAge:)`(缓存 max seq 增量/首次 pollInitial,单飞+1s TTL,仅前台,30 条窗口合并,群房激活不覆盖缓存)与 `scheduleGroupUnreadEvaluation`(串行/最新快照/评估时实时 suppressed);无新增定时器
  - 改 `ios/DreamLanding/Views/GroupChatView.swift`(+65/-9):VM 群已读四点(进室 seed+markRead+clear、初始渲染、增量 poll、发送成功);`GroupUnreadBadge`(#FA5151 对齐私聊行)与群卡模型 `unread`/`syncUnread()`;文案无障碍含未读
  - 改 `ios/DreamLanding/Views/ChatView.swift`(+16/-1):仅 `ChatListView` 群卡区域 + `char_id=="group"` 深链直达群房间分支;私聊房间/列表逻辑零改动
  - 改 `ios/DreamLanding/Views/HomeView.swift`(+64/-0):`HomeRoute.groupChat` + bento 新卡「相亲相爱一家人」(`GroupCollageAvatar`+`bentoMint`+红点+chevron)→ `GroupChatView`;onAppear/scenePhase active/route 变化读 `cachedUnreadCount`,无新增轮询
  - 还原 `ios/DreamLanding/DreamLandingApp.swift`:`git checkout --` 整文件还原,diff 0,`import UserNotifications` 与 `S17VisualFixture` 消失
  - 文档:`docs/tasks/S17_DONE.md` + `findings_群聊.md §9` + 本文件 + `task_plan_群聊.md`
- W1-W8 勾选:
  - [x] W1 群已读口径(VM 四点 + ChatReadStore charId="group" + clear 通知)
  - [x] W2 通知聚合(独立 evaluateGroup,title/body/identifier/deepLink/notified 键;私聊零改动)
  - [x] W3 触发接线(runChatUnreadCheck 追加群 digest 增量;单飞/TTL;suppressed 跳过并更新基线)
  - [x] W4 群卡红点(红点+数字、首次 seed、归零隐藏、房间返回清零)
  - [x] W5 主页 bento 入口(浅/深色渲染;可选红点只读缓存)
  - [x] W6 构建 0 error(任务书 flag 串非法 exit 65 → 用仓库标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` 增量构建成功)+ warning 与 S16 基线一致 36 行 + 轻量自测 61 断言全过
  - [x] W7 模拟器真实数据验收:主页 bento 浅/深色、聊天列表群卡红点、群房间页 4 张 + 群通知横幅 1 张;红点→进群→清零端到端;截图 OCR/AX/像素校验,未并发上传图片;无 422
  - [x] W8 三件套回写 + `docs/tasks/S17_DONE.md`;临时 fixture 还原;模拟器污染清理
- 构建与自测证据:
  - 任务书给出的 `OTHER_SWIFT_FLAGS='(XMX... = -DIWZUIB -suppress-warnings)'` 原样实跑 exit 65:`SwiftDriver unknown argument: '-suppress-warnings)'`(非法 token);改用标准命令:`cd ios && xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s17_final CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build` → **BUILD SUCCEEDED / 0 error**;warning 36 行同基线(PickupCodeParser/ShiftOCRParser/SignalCollector/SettingsView 既有告警),改动文件 0 warning
  - 自测:`/tmp/dl_s17_test/main.swift` + 真实 ChatService/GroupChatService/CacheStore/AppBranding/DreamModels/StoryService/MomentsService `swiftc` 编译,`CFFIXED_USER_HOME=/tmp/dl_s17_home` 隔离 → **61 passed, 0 failed**;覆盖未读计数/seed/markRead/清零、聚合 N/抑制 updateBaseline/同水位去重/回退、缓存红点、30 条窗口、语音与系统行往返、buildDigest、typing 解码
- 模拟器真实数据验收(iPhone 18 Pro iOS 27.3):
  - 先卸载旧 App(清除旧 fixture 容器与默认值)并删除 simulator 全局 `com.potato.dl2027` 域,重装最终构建;真实只读 GET 群 poll 重拉 seq 1677-1688(12 条);验收期间实时群聊新增 2 条,未读 3→5,均为真实数据
  - 截图留 `/tmp/dl_s17_shots/`(非仓库):`01_home_light.png`(AX 标签 `相亲相爱一家人，3 条未读`)、`02_home_dark.png`、`03_chat_list_reddot_light.png`(AX 标签 `…，5 条未读，…`,红点像素 ~2034)、`04_group_room_light.png`(真实消息/6 位成员/@芯片)、`05_notification_banner_light.png`(真实 `evaluateGroup` 触发横幅 OCR「相亲相爱一家人」「有3条新消息」,SpringBoard 日志 requestIdentifier `chat-unread-group`)
  - 端到端:点群卡进房后 `dl_chat_read_seq_group` 推进到真实 1688;无参重启后 Home 卡片标签无未读、列表群卡标签无「条未读」;最终容器仅真实 readSeq=1688 与真实缓存 1677-1688,无合成键/缓存,通知 pending/delivered 已清
  - 降级说明:截图未上传图片模型(防 422),用 `xcrun simctl io screenshot` + 本地 Vision OCR + AXe 树 + 红点像素采样核验;`ios_sim_tap_element` 用于系统权限/深链确认弹窗;通知权限最终允许(用于横幅验证)
- 红线自查:
  - 零后端改动:`git diff -- server` 0 行;写端点零实弹(仅只读 GET 群 poll + App 既有只读请求)
  - 私聊零回归:`ContentView.swift`/`MeetView.swift` 0 diff;`NotificationCoordinator.swift` 仅 +72/-0(私聊 evaluate/clear 零改动);`ChatView.swift` 仅 +16/-1(群卡区+群深链路由),ChatRoomView/ChatRoomViewModel 零改动
  - `DreamLandingApp.swift` diff 0(fixture 与 UserNotifications import 已消失);未新增文件/未动 pbxproj
  - 未 git commit;临时构建/脚本已清理;`s17_dsh.log` 保留(ignored)
- 完成声明:S17 全部交付物完成、构建 0 error、自测 61/61、真实数据视觉验收通过;待总控派独立审计后统一 commit(执行侧未 git commit)。


## 2026-12-31 · S17 收官
- 审计 9/9 PASS 0 FAIL(独立76断言+独立构建;注记:派单flag串非法,标准`$(inherited) -disable-sandbox`复现BUILD SUCCEEDED);观察项6条入S17_AUDIT.md(非法flag模板/suppression注册窗口/ChatView深链支路/通知thread复用/重复轮询/断言脚本未固化)
- S18输入:GroupMessage.isVisibleInChat已存在;合并链@GroupChatView:489-513+561-586;删除需持久hiddenSet防重拉复活

## 2026-12-31 · S17 commit + S18 派单
- S17_COMMIT=04ee356(12文件744+;审计9/9 PASS);日志归档 /tmp/dl_s17_logs/
- S18 任务书已建(长按删除本地隐藏:ChatDeleteStore+群/私聊ingestion过滤+重置联动;⚠deleteAttachment真删服务器禁碰);派单记录:


## 2026-12-31 · S18 长按删除本地隐藏(群+私聊)执行完成(DSH 执行,待独立审计)
- 执行范围:W1-W6 全部完成;未 git commit;基线 HEAD=04ee356(工作区原有 S18_TASK.md + progress 派单行)
- 交付物:
  - 改 `ios/DreamLanding/Services/ChatService.swift`(+66/-1):新增 `ChatDeleteStore`(键 `dl_chat_deleted_seqs_<charId>`、JSON seq 数组、纯函数 decode/encode/inserting/filtering、add 幂等、removeAll);`ChatMessage.isVisibleInChat` 追加隐藏表剔除(统一防线,使 CacheStore/SyncScheduler 不回流隐藏行)
  - 改 `ios/DreamLanding/Views/GroupChatView.swift`(执行时 +92/-9;S18B 回退群卡改动后最终 +80/-6):VM 缓存加载/applyInitial/applyPoll 三 ingestion 全过滤(renderedSeqs/freshSeqs 同步剔除,水位按服务端原始 max);`deleteMessage(seq:)`(seq<=0 仅内存);`reloadAfterReset()` 联动 `removeAll("group")`;`GroupChatCardModel` 读缓存过滤(已于 S18B 回退,最终 0 diff);`GroupMessageRow` 文本/图片/语音 contextMenu 红色删除 → `confirmationDialog`「删除这条消息？/仅从本地移除」→ success 触觉 + toast「已从本地移除」(删正在播放语音先停播)
  - 改 `ios/DreamLanding/Views/ChatView.swift`(+85/-7):仅 `ChatRoomViewModel`(初始缓存过滤 + loadLatestHistory/loadEarlier/applyPoll 过滤 + deleteMessage)、`ChatRoomView` 气泡行/确认弹窗/performDelete、`ChatMessageRow` contextMenu;聊天列表/群卡/S17 深链代码 0 diff
  - 新 `docs/tasks/S18_DONE.md`;回写 `findings_群聊.md §10` + 本文件 + `task_plan_群聊.md`;无新源码文件,pbxproj 未动
- W1-W6 勾选:
  - [x] W1 ChatDeleteStore(范式对齐 ChatReadStore,API 齐全,幂等,纯函数边界)
  - [x] W2 群聊三 ingestion+缓存过滤+气泡 contextMenu/确认/触觉/持久+重置联动+群卡过滤
  - [x] W3 私聊同款(缓存+~747/805/860 过滤,charId=角色 id,禁改区域零触碰)
  - [x] W4 断言 45/45(纯函数边界+删→重拉→不复活/重启/重置恢复/群卡过滤)
  - [x] W5 标准 flag clean build 0 error(warning 36 行基线,改动文件 0 warning)+模拟器真数据群删 seq 1688/私聊删 seq 1649→轮询20s/全量重拉/重启不复活;浅色截图 3 张逐张上传
  - [x] W6 S18_DONE+三件套+清理临时物(仅留 3 张证据截图 + s18_dsh.log)
- 验证数据:容器 prefs `dl_chat_deleted_seqs_group="[1688]"`、`dl_chat_deleted_seqs_shenxinghui="[1649]"`;群缓存 11 条(1677-1687)、私聊缓存 29 条(无 1649);重启后群卡预览为 seq 1687「夏以昼:来了，我在呢…」
- 红线自查:server 0 diff;ChatView 仅允许区域(无 ChatListView hunk);MeetView/ContentView/HomeView/NotificationCoordinator/SyncScheduler/CacheStore 0 diff;diff 无 deleteAttachment/写端点新增调用;写端点零实弹;未 commit
- 观察项:私聊列表摘要仍显示服务端 digest(禁改列表);iOS 27 confirmationDialog 锚定气泡不展示 cancel 按钮(代码保留 cancel role);语音/图片 contextMenu 本轮真数据仅文本实删,其余由代码+断言覆盖

## 2026-12-31 · S18 返工(S18B,独立审计 FAIL 第 6 项:群卡被改)
- 审计阻塞:`GroupChatView.swift` 中 `GroupChatCardModel` 3 处 `CacheStore.loadChatMessages` 被替换为 `Self.visibleCachedMessages()` 并新增 helper,违反任务书红线 3「群卡/S17 新增代码禁动」。
- 链核验:`GroupChatCardModel.reloadFromCache()/refresh()` → `CacheStore.loadChatMessages(charId: GroupChatService.groupId)` → 过滤 `isVisibleInChat` → `ChatDeleteStore.deletedSeqs(for: charId).contains(seq)` 命中即隐藏；真实群缓存行 `char_id="group"`，故回退后群卡仍自动过滤，不会展示已删消息。
- 回退:仅手工回退 `GroupChatCardModel` 3 处调用+helper/注释,该区域与 HEAD 逐行一致;W2 其他改动未动;最终 `GroupChatView.swift` +80/-6(原 +92/-9),三源码合计 +231/-14。
- 验证:标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` 增量构建(同 `/tmp/dl_dd_s18b`)exit 0 / BUILD SUCCEEDED / 0 error,改动文件 0 warning(warning 36 行基线);真实源码 `swiftc` 断言 31/31(含删 1688→群卡 digest 1687、删 1687→1686 预览推演、未过滤保存/重启/私聊同 seq/pending/reset)。
- 模拟器真数据复核(iPhone 18 Pro iOS 27.3 浅色,保留真实容器):进群删最新真实消息 seq 1687 → 隐藏表 `[1687,1688]`、群缓存 10 条(1677-1686)、轮询 18s 不复活 → 返回聊天列表群卡预览由 1687「夏以昼：来了，我在呢…」回退到 1686「小墨:我那么大个哥呢？好好吃饭没？@夏以昼」,16s 刷新仍正确;截图 4 张保留 `/tmp/dl_s18b_shots/`(逐张上传未并发)。
- 文档/红线:`S18_DONE.md` 群卡口径改为 0 diff(最终 diff 口径)、`findings_群聊.md §10` 同步;`docs/tasks/S18_AUDIT.md` 未动;server 0 diff;写端点零实弹;未 git commit;返工临时构建/脚本/日志已清理,保留证据截图与 `s18b_dsh.log`。

## 2026-12-31 · S18 commit + S19 派单(含UI紧凑化)
- S18_COMMIT=0a11839(审计8PASS+1FAIL返工回退群卡hunk后复验过);日志归档 /tmp/dl_s18_logs/;主人模拟器验收通过
- S19 扩容:分气泡+顶栏去成员数保typing/全体芯片移末位/输入区紧凑;派单记录:

## 2026-12-31 · S19 群聊文本气泡按句拆分 + 房间UI紧凑化 执行完成(DSH 执行,待独立审计)
- 执行范围:W1-W7 全部完成;未 git commit;基线 HEAD=0a11839(工作区起始仅有 S19_TASK.md 与 progress 派单变更)
- 交付物:
  - 改 `ios/DreamLanding/Views/GroupChatView.swift`(+156/-82,净+74):顶部纯逻辑 `GroupSentenceSplit`(遇 `。！？`/半角 `!?` 断句;连续标点归前句;句末引号 `」』"”’` 与 `）)` 跟随;`Character.isNewline` 分段;空段丢弃);`.say/.narration` 与 userRow 文本按句拆多泡垂直堆叠(spacing 4,part 间 8,头像/昵称/时间戳/contextMenu 仅一次);`seed(seq:index:subIndex:)` 防纹理复用;`seq<=0` pending 与图片/语音不拆;顶栏去「6 位成员」保留条件 typing 副标题(空闲无副标题无空位)、头像 40→34、纵向 padding 6→2(顶栏高 48pt);@芯片行 全体移末位、行高 48→44、`group-mention-*` identifier 不变;输入区 top 4→2/bottom 8→4(底部 chrome 104→94pt,按钮仍 44×44)
  - 新 `docs/tasks/S19_DONE.md`;回写 `findings_群聊.md §11` + 本文件 + `task_plan_群聊.md`;无新源码文件,pbxproj 未动
- W1-W7 勾选:
  - [x] W1 GroupSentenceSplit 纯函数(顶部纯逻辑区,无 SwiftUI 依赖,可抽段编译)
  - [x] W2 assistant `.say/.narration` 按句拆泡 + subIndex seed;样式/头像/昵称/时间戳/contextMenu 保持
  - [x] W3 小墨 userRow 文本同款拆泡;pending `seq<=0`、图片、语音不拆
  - [x] W4 顶栏/芯片/输入区紧凑化(impeccable craft-floor 走查;触控目标≥44pt;配色材质未改)
  - [x] W5 标准 flag clean build 0 error / warning 36 行基线 / GroupChatView 0 warning;独立 swiftc 断言 53/53;展开含 `MeetBubbleParser` 与 mention 回归
  - [x] W6 iPhone 18 Pro iOS 27.3 浅色真实群历史验收(可见 1677-1686,只读):1678/1679/1684/1685 各拆 2 泡、1686 小墨拆 3 泡、1680(`....`)保持 1 泡;顶栏/芯片行/输入区 AX 实测;浅色截图 3 张逐张上传未并发
  - [x] W7 文档回写 + 临时物清理(仅保留 `/tmp/dl_s19_shots/` 3 张截图)
- 验证数据:
  - 构建:`OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` clean build(derivedData `/tmp/dl_dd_s19`)exit 0 / BUILD SUCCEEDED / 0 error;warning 36 行同基线(`PickupCodeParser` 6 / `ShiftOCRParser` 6 / `SignalCollector` 4 / `SettingsView` 2 ×双架构+诊断);`GroupChatView.swift` 0 warning
  - 断言:`/tmp/dl_s19_test/main.swift` + 真实服务/模型源码 `swiftc`,`CFFIXED_USER_HOME` 隔离 → **`S19_ASSERTIONS passed=53 failed=0`**;覆盖断句/连续标点/引号/括号/换行/全角空格/空段/省略号/小数点/拼接保真 + `MeetBubbleParser` 组合 + `typingText`/`insertMention`/时间胶囊/水位
  - 模拟器布局实测:顶栏 48pt(返回/重置 44×44 `y=64..108`,标题 y75.83,消息区 y110);芯片行 y746..790 高 44(顺序 xiazhou→shenxinghui→lishen→qiyu→qinche→all;静止全体 x373 部分可见,右拖到 x315.67..390 完整);输入行 y792..836(photo/send 44×44),底部 padding 4 + 安全区 34
- 截图:`/tmp/dl_s19_shots/01_group_split_bottom_light.png`(底部分泡+紧凑输入区/顶栏)、`02_group_assistant_split_light.png`(顶部真实历史 1678/1679 拆泡+1680 未拆)、`03_group_chips_all_last_light.png`(芯片行滚动后 沈星回/黎深/祁煜/秦彻/全体,全体末位)
- 红线自查:源码仅 `GroupChatView.swift`;`server/`/`MeetView.swift`/`ChatService.swift`(含 `MeetBubbleParser`)/`ContentView`/`HomeView`/`DreamLandingApp`/`SyncScheduler`/`NotificationCoordinator`/`NotificationService`/`ChatView`/`project.pbxproj` 0 diff;无新源码文件;图片/语音/pending 不拆;写端点零实弹(仅导航/滚动/横向拖芯片,未发新消息/未上传/未重置);未 git commit;临时 `/tmp/dl_dd_s19`、`/tmp/dl_s19_test`、`/tmp/dl_s19_build*.log`、`/tmp/dl_s19_tree.json` 已清理
- 观察项:「全体」静止时在横向滚动行末位部分露边(右滑完整);真实历史暂无括号旁白/图片/语音行,由断言+代码覆盖;typing 状态本会话未遇真实事件,条件分支由代码+`typingText` 断言覆盖

## 2026-12-31 · S19 审计+commit
- S19 审计 7/7 PASS 零阻塞(51条独立断言+真数据AX复核1678/1679/1684/1685各2泡、1686拆3泡、1680不拆;种子19264组合无碰撞;顶栏48pt/全体末位/底部94pt实测一致);观察项:全体静止露边需横滑、typing无实拍事件(代码+AX验证)、实现方53断言已清但审计51条全类覆盖、任务书MeetBubbleParser位置笔误已在本次commit修正
- 日志归档 /tmp/dl_s19_logs/;截图 /tmp/dl_s19_shots/ 3张


## 2027-01-01 · S20+S20.1 群聊UI对齐家园网页端(字号/质感/间距)+底栏磨玻璃 执行完成(审计PASS,模拟器验收✓,commit)

- 触发: 主人反馈群聊App观感与家园网页端不一致(气泡字号/名字标签/快捷芯片/群卡位置),追加验收反馈(底栏磨玻璃透绿+间距放宽)
- [x] S20 规划(GA): 下抓家园网页 Chat/web/index.html 群聊 CSS 实测值(气泡 15.5px/500、名字卡 12px、芯片 12px、行高 1.52);viewport=device-width,initial-scale=1 → CSS px 与 iOS pt 1:1 直换算;任务书 /tmp/dl_s20_task.md(12 项)
- [x] S20 执行(DSH): 12 项全落地(+166/-83,仅 GroupChatView.swift+HomeView.swift;BUILD SUCCEEDED 0 error,warning 36 基线不增)
- [x] S20 独立审计(全新子 agent 只读,重查 diff+重建构建): **PASS**(A1-A10/B1-B2 全✓,0 阻断;6 条非阻断观察:换角色间距可调 16/暗色圆点对比度/范围外残留动态字号)
- [x] S20.1(主人验收两连改): DSH 挂 impeccable skill 一轮(bottomBarFill 0.72→0.45、inputFill 0.84→0.66、间距 16/8、placeholder 加深保 4.5:1)+ GA 补刀(bottomBarFill→0.30/dark 0.50、同角色间距 8→10)
- [x] 模拟器验收: iPhone 18 Pro(0403C1A2)装 dl_s201_sim 产物 + App Group 配置注入(group.com.example.dreamlanding 域 dl_server_url/dl_bearer_token,token 未落对话)+ 深链 dreamlanding://chat?char_id=group 直进群房;vision 两轮(首轮透色弱→补刀 0.30→复验✓:草地绿渗色/层级分明/间距适中不挤);主人终验通过
- [x] 文档回写 + commit + push + 过程残留清理
- 验证数据: 最终 git diff +172/-88(GroupChatView +144/-80 级别,HomeView 28);构建 0 error/0 新 warning;iOS 27.3 模拟器真机渲染验收
- 红线自查: 源码仅两 swift 文件;server/ 零触碰;写端点零实弹(仅深链查看);App 服务器 token 从 server/config.json 直读进注入命令,不打印不落盘
