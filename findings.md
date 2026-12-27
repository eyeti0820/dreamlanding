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
