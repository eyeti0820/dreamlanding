# 群聊接入 — 进度日志

## 2026-12-31 · 摸底与对齐(总控 GA)
- 后端群分支契约摸清(poll/typing/msg/upload/reset 口径+消息字段+渲染规范),见 findings_群聊.md §2
- App 资产盘点:ChatService 可复用(poll/send/upload 带 charId)、CacheStore 按 charId 泛化、ChatRoomView/MeetView 为 UI 底座;缺口=meta.speaker/群 typing 端点/群卡聚合
- 主人对齐终版决策 6 项(入口/通知聚合/@芯片/重置确认/长按删本地(群+私聊)/UI 主题),见 findings_群聊.md §1
- 建立三件套(task_plan_群聊/findings_群聊/progress_群聊)+S15 任务书(docs/tasks/S15_TASK.md)
- 下一步:开 Xcode → DSH headless 派单 S15 → 子 agent 审计 → commit

## 2026-12-31 · S15 派单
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

