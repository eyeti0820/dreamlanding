# 群聊接入 — 进度日志

## 2026-12-31 · 摸底与对齐(总控 GA)
- 后端群分支契约摸清(poll/typing/msg/upload/reset 口径+消息字段+渲染规范),见 findings_群聊.md §2
- App 资产盘点:ChatService 可复用(poll/send/upload 带 charId)、CacheStore 按 charId 泛化、ChatRoomView/MeetView 为 UI 底座;缺口=meta.speaker/群 typing 端点/群卡聚合
- 主人对齐终版决策 6 项(入口/通知聚合/@芯片/重置确认/长按删本地(群+私聊)/UI 主题),见 findings_群聊.md §1
- 建立三件套(task_plan_群聊/findings_群聊/progress_群聊)+S15 任务书(docs/tasks/S15_TASK.md)
- 下一步:开 Xcode → DSH headless 派单 S15 → 子 agent 审计 → commit

## 2026-12-31 · S15 收官 + S16 派单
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

