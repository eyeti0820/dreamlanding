# Findings: 侦察事实(2026-12-27,GA梅菲斯特)

## 1. App 现状(来自 HANDOFF,repo=fc8c081 working tree clean)
- 入口 `ios/DreamLanding/DreamLandingApp.swift`;导航 `ContentView.swift` DreamTab=home/parcels/settings(+侧边抽屉);`HomeView.swift` HomeRoute 枚举+navigationDestination(todos/periods/shifts/weather/smartHome)
- Views/: HomeView, ParcelsView, SettingsView, ShiftsView, WeatherView, TodosView, PeriodsView, SmartHomeView, AnimatedChibiView
- Services/: DreamAPIClient(Bearer=DreamConfigStore.bearerToken,基址 dl_server_url)、DreamConfigStore(App Group suite)、SignalCollector(含 HomeFeedMonitor ~L798-1150:scenePhase active 时每 300s 轮 `{homeFeedBaseURL}/api/posts?limit=5` + `/api/stories?limit=3`,新内容发本地通知 userInfo `deep_link="home"`→点开 openURL 开 **Safari** PWA)、LiveActivityManager、PickupCodeParser、ShiftOCRParser
- Models/AppBranding:`homeFeedBaseURL=https://macbook-pro.tailbcb960.ts.net`
- 编译验证(不签名):`cd ios && xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination "generic/platform=iOS Simulator" -derivedDataPath /tmp/dl_dd CODE_SIGNING_ALLOWED=NO build`
- Debug 构建=92KB 壳+`DreamLanding.debug.dylib`(Xcode16 DebugDylib),两条警告无害
- 家园服务器入口:根=`https://macbook-pro.tailbcb960.ts.net`(朋友圈/故事),chat=`https://macbook-pro.tailbcb960.ts.net/chat/`(经反代到本机 8789)

## 2. 家园 server(GA家园系统/server,FastAPI,无鉴权,裸 curl 200)
- routers/moments.py:
  - `POST /posts`(body: actor_id, content, images[], gen_task_id → images_json 存路径,201)
  - `GET /posts`(游标分页 limit≤100/before_id/after_id/actor_id;after_id 增量轮询用)
  - `GET /posts/{id}`、`POST /posts/{id}/comments`、`POST|DELETE /posts/{id}/likes`、`DELETE /posts/{id}`、`DELETE /comments/{cid}`
  - ⚠ **server/app 全树无图片上传端点**(upload/UploadFile grep 仅 Chat 侧)→朋友圈用户发图需新增端点
- routers/stories.py:`GET|POST /stories`(GET 带 last_chapter_at/bible_updated_at/chapter_count)、`GET|PATCH|DELETE /stories/{sid}`、`POST|GET|PATCH|DELETE /stories/{sid}/chapters/{cid}`、`GET /stories/duty/{slug}`、`GET /stories/{sid}/pending-notes`
- routers/actors.py:`GET /{actor_id}`;另有 diary.py/notes.py/forum.py
- web/ 前端源码(改UI参考字段/排序/图片路径):moments/stories/diary/forum .html/.js/.css;`images_json` 里图片路径形如 `assets/moments/...`(相对根)

## 3. chat(GA家园系统/Chat/chatapp.py,launchd com.ga.chatapp,端口 8789,无鉴权)
- `/api/health`:`{"status":"ok","port":8789,"chars":["xiazhou","shenxinghui","lishen","qiyu","qinche"],"jobs":{...}}`
- `/api/chars`:`[{char_id, name, avatar:"/media/avatars/x.jpg", last_seq, last_kind, preview, last_ts, typing, mode, ...}]` → **角色映射表数据源齐**(名字+头像现成)
- `/api/config`:`{bg_all:{char:{mode:none|color|image, value}}, ...}` → **换底图后端已有**(POST /api/config/bg 改)
- 路由全集:`/` `/api/att_del` `/api/chars` `/api/config` `/api/config/bg` `/api/health` `/api/history` `/api/mode` `/api/msg` `/api/msg_del` `/api/poll` `/api/retry` `/api/upload` `/api/worldbook` `/media/...` `/sw.js` `/manifest.json`
- `/api/upload`:multipart(file+char_id)→media/in/→image_in 行,返回 seq 供 /api/msg 挂 job;限 15MB
- `/api/msg`:JSON{char_id, text, image_seqs[]}→图片消息链路已通
- `/api/history?char=&limit=&mode=chat`(服务端滤 meet 行防见面长聊挤窗口)
- **见面模式**:mode 存 meta KV(meet_state:{char}),`_get_meet_state`/`_mode_of`,`_MODE_RE`=chat|meet;POST `/api/mode`(char_id/mode/scene/note);见面屏=index.html `#meetScreen`(手帐风·主题撞色底·奶油纸卡·台词贴纸·**霞鹜文楷**——主人嫌重即此版);入口=角色列表 meet-entry 按钮 `openMeet(cid)`;`assets/personas/_meet_reminder.md` 每轮注入(⚠改 persona/_meet_format 须重启生效)
- **语音**:后端 VOICE_DIR=media/voice(opus→afconvert 转 m4a 64k aac,前端 audio 直放 iOS 通);消息 kind='voice' 带 media_path;网页端**只有播放 UI**(自定义语音条+进度+seek),无 MediaRecorder → **用户发语音=新功能(前后端都缺)**
- **通知**:chatapp 用 **wxpusher**(wxpusher.zjiecode.com simple-push)推主人微信=锁屏提醒现状;**无 APNs** → iOS App 锁屏直收需新建 APNs 链路(p8 token 认证,Mac 本地 python 可发,可行)
- 网页轮询:setInterval 2.5s+15s;库=Chat/chat.db(SQLite)
- 环境变量(launchd plist):GA_PROACTIVE=1, GA_PROACTIVE_CHARS=shenxinghui, GA_PROACTIVE_IDLE_SEC=14400

## 4. planning-with-files skill
- `~/.codex/skills/planning-with-files/`(SKILL.md+templates+scripts):三件套=task_plan.md+findings.md+progress.md,放**项目根**(=本目录)

## 5. S6 总审计事实补充(2026-12-28,HEAD 782e614 + S6 工作区)
- **接缝矩阵 8 项**:S3P2×S5 秒同步 / S4.5 缓存×S5 轮询 / S4bg×CacheStore / MeetView×AppRouter / 通知×已读基线 / 权限时序 / trim×分页 / 数据一致性 **全部 PASS**;真实源探针 SchedulerProbe 19/19、AppRouterProbe 36/36、CacheProbe 17/17、ReadProbe 9/9 + Meet 分页模拟(原版缓存边界空翻→修后 2 页取到旧行);唯一 Major(Meet loadEarlier 命中条件)已极小修补(progress 单列“缝修复”)
- **红线基线与 POST 现状**:`git diff ef22a55..HEAD -- server/` 非空(server/app.py +21/-1),唯一来源 S1 前既有 commit `3bfda48`(2026-12-27 14:31 duty_name);`git diff 3bfda48..HEAD -- server/`/`9e83dd3..HEAD -- server/`/工作区均 0 行 → S1–S6 服务端零改动成立,基线口径待主人/梅菲斯特裁决。全仓可达 POST=既有产品写接口(ChatService msg/retry/mode、MomentsService posts/comments/likes、DreamAPIClient 各写接口,均有用户交互调用点)+既有自动 POST(`DreamLandingApp.swift:33` sleep signal 每 active;`SignalCollector` /api/report app_active/位置/围栏/BG;`ChatView.swift:676` 残留 meet 自动纠偏);S6 0 新增/0 实弹
- **APNs/备份/工程**:无 aps-environment/registerForRemoteNotifications/deviceToken/p8;Info.plist UIBackgroundModes 仅 location+fetch;entitlements=healthkit+wifi-info+app group;`git ls-files` 无 *.bak_*/证书;pbxproj 34/34 app Swift+5/5 widget 注册完整
- **wifi-info 签名风险与处置**:真机 Xcode ⌘R 需描述文件含 `com.apple.developer.networking.wifi-info`(Access WiFi Information);若 provisioning/capability 报错 → 移除该键、保留 healthkit/app group、重签;系统读不到 SSID 时 WiFi 特性降级为纯手动登记表+GPS 围栏兜底,立即报告(详见 docs/CHECKLIST.md A1)
- **真机验收入口**:`docs/CHECKLIST.md`(440 行,晚上回家场景流 A 装机→B WiFi/定位→C 秒显/断网/缓存边界→D 聊天/见面/通知/deep_link/红点基线→E 小说最近3章→F 边界与记录;每项 操作+预期+失败症状+处置;含权限口径/无 APNs 边界/deep_link 各目标/wifi 风险预案)
- **须记录的边界**:无 APNs(App 被杀/后台不发新通知,仅前台已投递本地通知);Meet 语音仅占位、用户不能发图/录音、媒体不落盘、ChatList/MeetHome digest 不缓存;`dreamlanding://meet` 只到见面首页不直达 MeetRoom;`settings`/`meet` 无内置通知 deep_link;HomeFeed 通知含摘要(聊天未读严格仅角色名+数字);Meet 不推进聊天已读;summary 多处 force 可能多发只读 GET;进房准备期通知抑制窗口 15s 自愈;Meet 缓存跨度>200 raw 偶发空翻(10页上限)

## 6. S23 聊天键盘点按收起事实(2027-01-02,基线 ef42251)
- **根因复核**:私聊/群聊均只有 `.scrollDismissesKeyboard(.interactively)`,仅响应拖拽;无点按收键盘手势。私聊无 keyboard toolbar;群聊 `GroupChatView:1096-1103` 已有「完成」toolbar,UIKit 输入桥 `GroupMentionTextView.updateUIView` 在 `isFocused=false` 时 `resignFirstResponder`(`:2638-2649` 附近,现 `:2647`)。
- **方案**:messageArea 外层 ZStack 加 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`,覆盖 `stateOverlay` 空态/加载态;`simultaneousGesture` 与滚动/按钮/contextMenu 并行,手势体只置焦点 false。私聊 `ChatView.swift:1292-1299` 仿群聊加 keyboard toolbar「完成」(`ChatPalette.accentGreen`);群聊 `GroupChatView.swift:1339-1343` 同款手势,保留既有 toolbar 与 `.scrollDismissesKeyboard`。
- **模拟器实弹环境**:`iPhone 18 Pro`(iOS 27.3,UDID 0403C1A2-...);`ios_sim_boot` 仍因宿主 PATH 无 node 报 serve-sim code 127;使用 `xcrun simctl` + 缓存 AXe 1.8.0(`tap`/`touch`/`type`/`drag`/`describe-ui`)+ `ios_sim_find_text`/`ui_tree`。该无头运行时处于硬件键盘模拟,不渲染 QWERTY 面板:私聊聚焦表现为输入栏 y 804→759、出现候选条与「完成」药丸;失焦后回 804、三者消失。群聊输入为 UIKit UITextView:候选条出现/消失、草稿保留;既有「完成」药丸在无头硬件键盘模式下未显示(代码未改,非本轮引入)。
- **只读事实**:聊天 API 走 `https://macbook-pro.tailbcb960.ts.net/chat/api`(200);`127.0.0.1:8795` 健康 200 且未触碰。验收未发/未删任何消息;私聊末 seq 仍 1296(系统重置行),群聊末 seq 仍 1795。`axe type` 可向 SwiftUI TextField/UIKit UITextView 注入 ASCII;点按空白/气泡、长按 contextMenu、图片 lightbox、群语音 seq1744 播放、@芯片插入、滚动/回底均已实弹复核。
- **验收材料**:`docs/tasks/S23_DONE.md`;`_dsh_work/s23_build.log`(BUILD SUCCEEDED,0 error,19 warning 行=既有 9 条诊断+Widget 提示);截图 `_dsh_work/s23_shots/` 15 张(验收通过后已按主人指令连同构建/执行/审计日志一并清理,`_dsh_work/` 已空);`_dsh_work/dd` 与临时图已清。无头模拟器设置曾尝试关闭硬件键盘模拟(`com.apple.dt.DeviceKit alwaysSimulateHardwareKeyboard=false`)但无效,已删除该键恢复。
