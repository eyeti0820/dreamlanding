# Task Plan: DreamLanding App 收编家园四页(朋友圈/故事/聊天/见面)

> 2026-12-27 创建,同日主人拍板定稿(A1-A6 落定)。执行=DSH(DeepSeek harness)+dsh-xcode 插件;每片完成调**子 agent 独立审计**;回写本三件套。
> 需求源:HANDOFF_native_home_pages.md(不入 git)+ 主人会话拍板。本三件套**入 git**。

## Goal
把家园「朋友圈/我们的故事」与「chat 聊天/见面」做进 DreamLanding iOS App(SwiftUI 原生),**对齐现有已上线功能、后端零改动**,与云端同一套库双向异步同步(微信/飞书式),消息提醒 App 直接收。

## Current Phase
**S1–S14 全部 done**(S1 导航骨架+朋友圈、S2 故事书架+阅读器、S3 chat 聊天、S3P1 故事书 UI 精修、S3P2 定位 WiFi-SSID 加固、S4 见面+聊天背景只读渲染、S4.5 四模块轻量本地缓存、S5 同步+通知集成、S6 总审计+真机验收清单、S7 卡片视觉精修、S8 删 SSID 定位+手动地点三档、S9 视觉调色方案A+阅读排版放宽、S10 主页纯白+其他页米白、S11 阴影加深、S12 纸边 rim+meBadge 锚定、S13 手动档修复+单位 chip+诊断钩子、S14 生理期统一口径+侧边栏去取件码+聊天发图);S14 已 commit,独立审计 PASS(7/7,0 FAIL);⚠ server/adapter.py 新生理期口径需 8795 下次重启才生效;真机发图全链路待主人验收(见 docs/tasks/S14_DONE.md §4)
> 2027-01-01 续:S15–S20 群聊系列已 commit(见 progress_群聊.md 与 git log);**S21 首页卡改造**(排班入小卡+「日历」大卡接系统日历/提醒只读,撤手动待办)执行+独立审计完成(**PASS_WITH_RISKS**,见 docs/tasks/S21_TASK/DONE/AUDIT.md),待主人模拟器验收后 commit。**S21.1 返工**(主人选项2:详情页奶油浅紫+首页整月月历大卡)执行+独立审计完成(**PASS_WITH_RISKS**,0 BLOCKER/MAJOR,R-1 勾选消失已实测通过,见 docs/tasks/S21.1_TASK/DONE/AUDIT.md),待主人二次验收后 S21+S21.1 一并 commit。**2027-01-01 主人二次验收通过,S21+S21.1 已一并 commit。**
> 2027-01-02 续:S22/S22.1+S22.2 已 commit(基线 `ef42251`);**S23 聊天键盘点按收起(私聊+群聊)** 执行完成(2 文件 +16/−0,构建 0 error/既有 warning 基线,模拟器实弹通过,见 docs/tasks/S23_DONE.md);独立审计 PASS_WITH_RISKS(docs/tasks/S23_AUDIT.md),**主人验收通过,已 commit+push**。

## 主人拍板定稿(2026-12-27)
- A1 架构:**全原生 SwiftUI**
- A2 通知:参照现有 HomeFeedMonitor 本地通知体系集成 chat 未读(评估=可行不难,见 findings §5);**不开发 APNs**;保底=打开 App 聊天页见红角标
- A3 朋友圈:发帖(用户发文字)+评论+点赞全要;**发图=角色值班生图发圈(后端已有),App 仅同步展示**;用户无需发图
- A4 故事:微信读书风=书架+目录+阅读进度记忆,三者全要
- A5 入口:**设置页一组入口卡+现有左下角菜单(侧边抽屉)切换**;不加首页卡、不加底部 tab
- A6 widget/LiveActivity:本期不做

## 关键需求边界(主人约束,不可违背)
1. **不重新开发任何后端功能**——功能全部在家园/chat 已完成上线,App 端对齐即可
2. 「可发语音」=角色 TTS 语音(kind='voice' m4a),App **播放**即可,不是用户录音
3. 「朋友圈可发图」=角色生图发圈,App 同步展示九宫格
4. App 不做重;同一套云端库,App/网页双端同步
5. 聊天底图可换(后端 /api/config/bg 已有)
6. 见面 UI 重设计:苹果立体阴影磨玻璃卡片+奶油马卡龙点缀,参考 DreamLanding 卡片风,**系统字体**(弃霞鹜文楷);现版手帐风色彩过重

## Phases / 切片

### S1: 导航骨架+朋友圈 【done】
- 设置页加「家园」入口卡组(朋友圈/故事/聊天/见面 4 入口,含未读角标位)
- 侧边抽屉(左下角菜单)加 4 页切换项;路由占位页
- 朋友圈页纯仿微信(照抄家园 web/moments 样式):feed 列表(头像/昵称/文字/图九宫格/时间/点赞数评论数)、发帖(文字)、评论列表+发评论、点赞/取消、下拉刷新+分页(before_id 游标)
- API:GET/POST /api/posts、POST /posts/{id}/comments、POST|DELETE /posts/{id}/likes;图片 URL=homeFeedBaseURL+images_json 路径
- **Status:** done (2026-12-27;DSH 执行完毕;新增 MomentsService.swift/MomentsView.swift/GaiaNavigation.swift,改 ContentView/SettingsView/pbxproj;generic iOS 编译成功 + 真 API 只读解码/分页探针通过 + 子 agent 独立审计 PASS;真机验收待主人)

### S2: 我们的故事(仿微信读书) 【done】
- 书架(程序化封面:书名首字+稳定 hash 渐变色;标题/章节数/最近更新相对时间;2-3 列自适应)、目录(只列 kind=='chapter',过滤 master_note 纸条与 master_seg;标题+字数+作者角色名+上次读到标记)、正文阅读页(分段排版/字号三档/行距/深浅色纸色,底部上一章/下一章)、**阅读进度记忆**(UserDefaults 键 dl_story_progress `{sid:{cid,idx,title,updated_at}}`;点书有进度直接续读,无进度进目录;卡片/阅读器均有「目录」入口)
- API(仅 GET):GET /api/stories(兼容 `{count,stories}` 信封与数组)、GET /api/stories/{sid}、GET /api/stories/{sid}/chapters/{cid}
- **Status:** done (2026-12-27;DSH 执行完毕;新增 StoryService.swift/StoryView.swift,改 GaiaNavigation/ContentView/pbxproj;generic iOS Simulator 编译成功(0 新增警告)+ 真 API 只读探针全 PASS + 子 agent 独立审计 PASS + 审计后低危修复复核 PASS;真机验收待主人)

### S3: chat 聊天(仿微信) 【done】
- 角色列表(头像/名字/preview/**未读红角标**=last_seq−本地已读seq,数据 /api/chars)
- 消息流:文本/图片/语音条(kind=voice m4a 播放)/打字指示(typing);GET /api/history?char&limit&mode + /api/poll 增量
- 发消息 POST /api/msg{char_id,text,image_seqs};发图 /api/upload multipart(file+char_id)→seq
- 换底图:GET /api/config(bg_all)+POST /api/config/bg(mode color/image),相册选图上传
- **本片按 S3_TASK §2 清单执行**:会话列表(五角色+红角标)、聊天室(气泡/历史50+上滑翻页/乐观发送/typing/err_seqs重试/`/new`文本)、切泡(括号原子+<8合并+≤6泡+300ms)、voice 播放、image_out 查看、avatar。**S3_TASK §2 未列出的发图上传(/api/upload)与换底图(/api/config/bg)本片未实现**(红线也禁 POST 实弹),留待后续/主人拍板。
- **Status:** done (2026-12-28 凌晨;DSH 执行完毕;新增 ChatService.swift/ChatView.swift,改 GaiaNavigation/ContentView/pbxproj;generic iOS Simulator 编译成功(0 新增警告,clean 复验通过)+ 真 API 只读探针全 PASS + 切泡 JS↔Swift 384/384 一致 + 子 agent 独立审计 **PASS with minors**(无 blocker/major;6 项 minor 已全部修复并 clean 重建);发消息/重试/`/new` POST 链路按红线仅编译+静态审计,未实弹;真机验收待主人)

### S3P1: 故事书 UI 精修(奶油莫兰迪配色 + 目录磨玻璃卡片) 【done】
- 任务书 `S3P1_UI_TASK.md`(已归档 `docs/tasks/`);纯 UI 精修切片,impeccable skill 指导(ios/craft-floor/polish/quieter)
- 书架:`StoryView.swift` 内建 `StoryPalette`(奶油画布+低饱和环境光晕)+ 5 套莫兰迪封面成对动态色(灰粉/燕麦/灰绿/灰蓝/驼色,按书架顺序分配、书名哈希兜底);封面墨字/进度条/徽标/「目录」按钮共享同一封面色系;网格 `adaptive(minimum: 132)`(手机 2 列)
- 目录页:header/章节行/状态与加载卡全部无边框磨玻璃(`.ultraThinMaterial` + 玻璃 tint/高光 + 双层柔和阴影 + continuous 大圆角),移除全部显式描边;上次读到改实心徽标+芯片+封面色 wash;meta 胶囊 `ViewThatFits` 窄屏换行;继续阅读按钮改封面色成对主按钮
- 共享顶栏/图标按钮改磨玻璃 chrome(44pt 点击区);阅读器内页正文排版/纸色/底栏未动(仅共享顶栏 chrome 与章节标签 accent 随封面色)
- 仅改 `ios/DreamLanding/Views/StoryView.swift` 视图层;StoryService.swift/数据逻辑/API/pbxproj 零改动;未新增文件;未 git commit(HEAD 仍 `e946ff0`)
- **Status:** done (2026-12-28 早晨;DSH 执行完毕;impeccable skill 指导 + xcodebuild clean 构建 0 error/StoryView 0 warning(既有 9 条 warning 未新增)+ WCAG 对比度实算新配色全 ≥4.5:1 + 子 agent 独立审计 **PASS with minors**(无 blocker/major;2 项低风险建议已修并复核 PASS,余项入 progress 遗留);本环境无模拟器未做运行时截图,真机验收待主人)

### S3P2: 定位 WiFi-SSID 加固(SSID > GPS 围栏) 【done】
- 任务书 `S3P2_TASK.md`(已归档 `docs/tasks/`);定位漂移修复切片(仅 App 端,服务端零改动)
- `SignalCollector`: `NEHotspotNetwork.fetchCurrent` 读当前 SSID(Xcode 27 SDK 下 `CNCopyCurrentNetworkInfo` 恒 NULL 且已废弃,改用官方替代;1s 超时 + 一次性 resume 兜底;沿用现有定位授权,`DreamLanding.entitlements` 增 `com.apple.developer.networking.wifi-info` 能力;无新增权限申请流程);读取时机=每次 `buildAndSendReport` 判定前 + `pathUpdateHandler` 网络变化 + 授权变化 + 设置页刷新;并发采用最新代次优先并返回最新结果(上报/登记直接使用 fresh 值,不依赖缓存)
- `resolvePlaceSemantic`: 已登记 SSID(家/公司)优先于 GPS 围栏;家取启用 isHome 围栏名(否则「家」),公司取公司围栏名(否则「公司」);读不到/未登记/蜂窝/未授权/超时/无围栏等全部原样回退 GPS 原逻辑;上报 payload 结构不变(无新增字段)
- `DreamConfigStore` + `DreamModels`: `WiFiPlaceKind`/`RegisteredWiFi`,`dl_registered_wifis` UserDefaults JSON 持久化;逐条容错解码(未知 kind 丢弃)+ 规范化去重/更新标签
- `SettingsView` 新增「家庭 WiFi / 公司 WiFi」区: 当前 WiFi 实时名 + 刷新、登记为家/公司 WiFi 一键按钮(登记前强制 fresh fetch)、已登记列表(SSID+标签,左滑/点按删除)、手动输入 SSID + 标签添加
- **Status:** done (2026-12-28;DSH 执行完毕;改 DreamModels/DreamConfigStore/SignalCollector/SettingsView/DreamLanding.entitlements,无新增文件/pbxproj 未改;clean 编译 0 error/0 新增 warning + 模型/并发状态机探针 PASS + 子 agent 独立审计 **PASS with minors**(初检) → minor 修复 → 复核 M1 并发回归 FAIL → 改最新代次优先+返回值 → 最终复核 **PASS with minors**;SSID 实际读取无法在模拟器验证,真机验收待主人;未 git commit,HEAD 仍 `3a3db2d`)

### S4: 见面(全新 UI)+ 聊天背景只读渲染 【done】
- 任务书 `S4_TASK.md`(已归档 `docs/tasks/S4_TASK.md`);impeccable skill 指导(context/ios/new-work/craft-floor/polish,参考 S3P1 磨玻璃与主页彩铅);后端零改动;新增 `Views/MeetView.swift` + `Services/MeetService.swift`;改 `ChatService.swift`/`DreamModels.swift`/`ChatView.swift`/`GaiaNavigation.swift`/`ContentView.swift`/`project.pbxproj`(手工注册 2 新文件);未 git commit(HEAD 仍 `df9dc1a`)
- **A 聊天背景只读渲染**:`ChatService.fetchConfig()` GET `/api/config`;`ChatBgMode/ChatBgSetting/ChatConfigResponse` 模型容错;`ChatBackgroundStore.shared`(App Group `Library/Application Support/ChatBackgrounds/index.json` + URL keyed `bg_<hash>.img`)+ `ChatBackgroundBackdropView` Chat/Meet 共用同一缓存/同一代码;首拉下载原子落盘 + ETag/Last-Modified/sha256 索引;进入页面先本地缓存秒开再静默拉配置;启动 HEAD 校验器一致用本地,变化/缺失走条件 GET(304 用本地,200 按 sha256 判重替换);`inflightImageTasks` 合并同 URL 并发;validated 仅成功记录 + validating 防并发;配置合并+旧文件 prune;配置/缓存/下载/坏图/超大/磁盘/目录失败全降级且全程只 GET/HEAD(无 `/api/config/bg`);ChatView 状态卡在底图上保读
- **B 见面模式全新 UI(系统字体、非手帐)**:奶油画布+角色色低饱和光晕;磨玻璃 `.ultraThinMaterial`+高不透明托底+高光+双层柔和阴影大圆角;彩铅 Canvas 纹理底块;五角色马卡龙代表色(夏橙/秦红/黎蓝/沈紫/祁粉)+ user 统一奶咖燕麦;旁白括号=白底磨玻璃灰黑斜体,台词=角色马卡龙彩铅底块深墨字;聊天列表每角色「见面」贴纸入口 + 抽屉/设置「见面」页 `MeetHomeView`;赴约/换场景弹层两级级联照抄 web `CHAR_SCENES/MEET_COMMON/BASE_ROOMS`(6/5/3/3/4 组)+最近 3 条+自定义≤30 字+可选便签≤40 字;`MeetRoomView` 对话流(history `mode=meet` 20 条/页+首屏自动最多 10 页、滚动 `before_seq` 原始游标锚点翻页、2.5s poll 原始 since 推进、meetFilter、typing/时间 pill/err retry/乐观发送/`/new`/图片语音占位、不碰 ChatReadStore)
- **mode 状态机与双流隔离**:`POST /api/mode` `{char_id,mode,scene,note,quiet:true}`(对齐 web openMeet/closeMeet/pickScene);enter/sceneUpdate/exit/retry 串行去重等待链;退出失败回滚+toast;4xx/ok=false 明确拒绝 vs 网络/超时/5xx/解码失败可能已落库区分;`MeetPendingExitStore` 持久化待纠偏;`ChatRoomViewModel` 进聊天室/发消息/重试前 GET `/api/mode` 实时对账(或 pending/列表快照 meet)→静默 POST chat quiet 纠偏(对齐 web openChat:702),成功仅 `ok==true && mode=="chat"` 清 pending;对账 task 去重/可取消/不闪空态
- **Status:** done (2026-12-28;DSH 执行完毕;clean build `/tmp/dl_dd_s4_final3` + 审计独立 clean build `/tmp/dl_dd_s4_audit4` 均 BUILD SUCCEEDED 0 error,7 改+2 新文件 0 warning、既有 9 条 warning 不新增;WCAG 新配色实算全 ≥4.5(最低 4.84:1);场景清单脚本与 web 全等;parser 54 真实+500 fuzz=554/554;只读 GET 探针 config/mode/history/poll 双流互斥 0 重叠 + 背景 HEAD 200/ETag/LM/条件 GET 304;独立子 agent 只读审计初检 FAIL 1 Major(M1 残留 meet 无对账)→修复→复核 PASS with minors→修 4 项 minor→最终 **PASS**(无 Blocker/Major),采纳非阻塞硬化建议后再次 clean build 通过;未实弹任何 POST,未 git commit,HEAD 仍 `df9dc1a`;真机验收待主人)

### S4.5: 四模块轻量本地 JSON 窗口缓存(chat/meet/朋友圈/小说) 【done】
- 任务书 `S4P5_TASK.md`(已归档 `docs/tasks/S4P5_TASK.md`);后端零改动;新增 `Services/CacheStore.swift`(397 行,统一轻量工具);改 `ChatService/MomentsService/StoryService`(Codable 缓存回环)与 `ChatView/MeetView/MomentsView/StoryView`(先显后刷/合并竞态/落盘)+ `project.pbxproj`(手工注册 1 新文件,+4 行);未 git commit(HEAD 仍 `d604a6d`)
- 缓存策略:窗口 chat/meet 每角色每流 30 条(`chat_<charId>.json`/`meet_<charId>.json`)、朋友圈 30 帖(`moments.json`)、小说书架(`stories.json`)+详情含目录(`story_<id>.json`)+每书最近读 3 章(`story_<id>_chapters.json`,新版覆盖旧版/超 3 删最旧);仅 `Library/Caches/dl_cache/` JSON,写时修剪 + load 规范化;媒体不落盘;无 CoreData/无手动清理入口;损坏/结构错 JSON 静默删文件重建
- 行为:chat/meet 进页先显缓存(顶部“同步中…” pill,`initial:true` 首屏滚底)→后台 GET history `limit=30` 合并/替换(云端可见行为底,保留 optimistic pending 与会话新到行;meet 保留缓存可见行补窗口)→落盘 trim30;poll/发送新行继续落盘;beforeSeq 翻旧不入缓存;缓存满 30 初始化分页状态;朋友圈 mutationEpoch 合并本地操作;小说详情缓存缺失时章节缓存可重建目录断网续读;已读/阅读进度 UserDefaults 未动
- 验证:clean build `/tmp/dl_dd_s45` BUILD SUCCEEDED(0 error,改动/新增文件 0 warning,既有 9 类 warning 不新增);模型/CacheStore/并发探针全 PASS;只读 GET 验证 moments limit=30 与 meet user 行 meta.mode=meet;子 agent 独立审计初检 **PASS with minors**(5 项)→全部修复→复核 **PASS**(无 Blocker/Major)
- **Status:** done (2026-12-28;DSH 执行完毕;独立审计 PASS;未实弹任何 POST;未 git commit;真机验收待主人)

### S5: 同步+通知集成 【done】
- 任务书 `S5_TASK.md`(已归档 `docs/tasks/S5_TASK.md`);后端零改动、无 APNs、无新增 POST、未 git commit(HEAD 仍 `eade1f8`);新增 `Services/SyncScheduler.swift`/`Services/NotificationCoordinator.swift`/`Services/AppRouter.swift`,修改 `DreamLandingApp`/`ContentView`/`SignalCollector`/`StoryService`/`ChatView`/`MeetView`/`MomentsView`/`StoryView`/`HomeView`/`project.pbxproj`(手工注册 3 新文件,+12 行)
- **统一调度器**:全 App 唯一 ticker 循环;`scenePhase active`(initial:true 冷启/回前台)立即秒同步四模块(chat digest/朋友圈/小说/摘要)+已注册页面/内务 job;前台快档 2.5s(聊天室/见面室)与慢档 15s(聊天列表/见面首页/朋友圈/书架/首页),快档暂停并取消在途慢档、退出恢复;内务 15s `/chat/api/chars` 未读检查 + 300s 家园动态检查;旧 SignalCollector 300s Timer+didBecomeActive 观察者删除;`inactive/background` 真停(取消 ticker/job/共享请求+清缓存,共享 fetch 入口与 Task 体内双守卫);四模块共享单飞+1s TTL,页面与内务/全局共用请求;未读评估串行异步不阻塞列表
- **通知**:`NotificationGate` 权限只在首次真正投递前请求(前台、单飞;冷启不再弹;denied 静默);`ChatUnreadNotifier` 按 `dl_chat_read_seq_<id>` 计算未读,文案仅角色名+「有 N 条未读消息」(无正文/preview),固定 identifier `chat-unread-<id>`+thread,按 `dl_chat_notified_unread_*` + `dl_chat_notified_seq_*` 去重(未变不重发、变化更新同条、同数量新消息按 seq 可再提醒、归零/进房撤销、房内抑制);HomeFeedMonitor 改用共享 `/api/posts?limit=30` 与 `/api/stories` 快照,旧三基线 key 保留、StoryBook 新字段兼容旧缓存、投递结果后才提交基线;诚实边界:本地通知仅前台有效,杀进程/长后台无法主动发(无 APNs)
- **deep_link**:`AppRouter` pending 请求总线(通知 delegate 与 onOpenURL 统一);冷启(通知回调早于视图挂载由 pending+initial onChange 兜底,`SignalCollector` 在 App.init 提前设 delegate)/热启都能 App 内切 tab/直达聊天室(等 digest 就绪,离线已知角色可兜底进房)/朋友圈/故事/取件码/见面/设置;彻底移除 Safari/`UIApplication.shared.open`;legacy 裸 `home`/`dreamlanding://parcels` 兼容
- 验证:clean build `/tmp/dl_dd_s5` BUILD SUCCEEDED(0 error,新/改文件 0 warning,既有 9 类 warning 不变);AppRouter 探针 28/28、模型/缓存探针 9/9、调度器状态机探针(真实源文件+stub)27/27;独立子 agent 审计初检 FAIL(1 Major + 8 Minor(含故事签名兼容建议),无 Blocker) → 修复 → 复核 **PASS**(无 Blocker/Major;n1/n2 再修);无模拟器运行时,真机验收待主人
- **Status:** done (2026-12-28;DSH 执行完毕;独立审计复核 PASS;未实弹 POST;未 git commit;真机验收待主人)

### S6: 总审计+真机验收清单 【done】
- 任务书 `S6_TASK.md`(已归档 `docs/tasks/S6_TASK.md`);只读审计+文档为主、不改新功能;产出新增 `docs/CHECKLIST.md`(440 行,晚上回家场景流 A–F:每项操作+预期+失败症状+处置,含 wifi-info 签名风险/降级预案、无 APNs 边界、权限口径、deep_link 各目标、小说最近3章、红点基线);仅 1 处极小缝补丁 `ios/DreamLanding/Views/MeetView.swift:1850-1857`(Meet loadEarlier 缓存边界空翻条件收紧,progress 单列“缝修复”);未 git commit(HEAD 仍 `782e614`);`server/` 工作区 0 改动、S6 0 POST 实弹;未改 Info.plist/entitlements/pbxproj
- **接缝矩阵 8 项**(S3P2×S5 秒同步 / S4.5 缓存×S5 轮询 / S4 bg×CacheStore / MeetView×AppRouter / 通知×已读基线 / 通知权限时序 / 缓存 trim×分页 / 数据一致性):全部 PASS;实测探针 SchedulerProbe 19/19、AppRouterProbe 36/36、CacheProbe 17/17、ReadProbe 9/9 + Meet 分页模拟(原版空翻→修后 2 页取到旧行);静态证据与低风险观察见 progress.md Session 10
- **红线终检(硬验证)**:`git diff ef22a55..HEAD -- server/` **非空(字面 FAIL)**——唯一来源为 S1 前既有 commit `3bfda48`(2026-12-27 14:31,五角色轮值 duty_name);`git diff 3bfda48..HEAD -- server/`/`9e83dd3..HEAD -- server/`/工作区均 0 行 → **S1–S6 服务端零改动成立**,基线口径待主人/梅菲斯特裁决(未回滚);全仓可达 POST 均为 S1–S4 既有产品写功能 + S1 前既有自动 report/sleep signal,S6 新增 0/实弹 0;无 APNs/p8/deviceToken/aps-environment;无 `*.bak_*` 被跟踪;pbxproj 34/34 app Swift + 5/5 widget 注册完整
- **验证**:补丁后 `/tmp/dl_dd_s6` clean build → **BUILD SUCCEEDED**(0 error,0 新增 warning;36 行/9 条既有基线);独立子 agent 交叉复核(审计的审计):**0 Blocker;1 已修复 Major(Meet 缓存边界空翻,修后复核安全 PASS);1 项字面红线 FAIL(来源 S1 前 commit);其余 PASS + 低风险观察**
- **Status:** done (2026-12-28;DSH 执行完毕;独立交叉复核 0 Blocker;未实弹 POST;未 git commit;主人真机验收待按 `docs/CHECKLIST.md` 执行)

### S7: 卡片视觉精修(去 ink 边框 + 双层立体影,全 App 统一) 【done】
- 任务书 `S7_TASK.md`(保持原位 `docs/tasks/S7_TASK.md`);纯视觉切片,仅改 `ios/DreamLanding/Models/DreamTheme.swift`(+17/-8,25 行 diff);`paperBackground`/`StoryView.swift`/`server/`/业务逻辑/`*.bak_*`/pbxproj/entitlements/Info.plist 均未动;`ios/` 无新增文件;未 git commit(HEAD 仍 `e46a3b1`)
- **去描边**:`SketchCardModifier` 删除 `.overlay(...stroke(strokeColor, lineWidth: strokeWidth))` 与旧单影,清理内部 `strokeColor`/`strokeWidth`;`sketchCard(cornerRadius:)`/`bentoCard(color:cornerRadius:border:)` 对外签名保留(当前 28 处 bentoCard 调用均未传 `border:`),`inkBorder` 色定义保留供 29 处小控件 `.stroke(DreamTheme.inkBorder)`(只列不改,完整清单见 `docs/tasks/S7_DONE.md`/progress S7);保留 CrayonPaperFill/PencilHatch/fill/圆角/continuous
- **双层立体影**:新增 `DreamTheme.shadowAmbient`(light 0.29/0.22/0.16/0.12,dark white0/0.30)与 `shadowContact`(light 0.18/0.13/0.09/0.06,dark white0/0.24),与 `StoryView.swift:33-40` StoryPalette 逐值全等(抄值不 import);`clipShape` 后挂 `.shadow(ambient, radius: 18, x: 0, y: 10)` + `.shadow(contact, radius: 3, x: 0, y: 1.5)`,纸纹/排线在 clip 内、影在外
- **验证**:clean build `/tmp/dl_dd_s7` → **BUILD SUCCEEDED**(0 error,0 新增 warning;既有 36 行/9 条基线);36 处调用(8 sketchCard+28 bentoCard)0 改动;`SketchCardModifier` 无 strokeBorder/ink 描边;无网络/POST 新增;独立子 agent 全新 session 只读审计 **PASS(0 Blocker/0 Major/0 Minor)**;无模拟器,双层影真机观感待主人验收;`docs/tasks/S7_DONE.md` 已写
- **Status:** done (2026-12-28;DSH 执行完毕;独立审计 PASS;未实弹 POST;未 git commit;真机验收待主人)

### S8: 定位方案切换(删 SSID 全链路 + 手动地点三档) 【done】
- 任务书 `S8_TASK.md`(保持原位 `docs/tasks/S8_TASK.md`);起因=免费 Personal Team 无 `wifi-info` entitlement 真机构建必败,主人拍板弃 SSID/LAN 全路线;6 个 iOS 文件 +137/-443(模型/存取/采集/UI/entitlements 全清,grep 0 残留),`server/`/plist/pbxproj 零动
- **手动地点模式**:`ManualPlaceMode` 三档(自动/在家/在单位)Settings Picker + HomeView「在家」chip;`dl_manual_place_mode` 持久化;手动档跳 GPS 拉取+围栏/显著位置事件静音(省电防漂移),上报 place=围栏语义(无缓存合成围栏中心坐标);对应围栏未启用回落 GPS 判定;旧 WiFi 登记数据启动清理;自动档与 HEAD 逐行等价(审计全文级对照)
- **验证**:独立编译 BUILD SUCCEEDED(0 error,warning=既有 9 条基线);SSID grep 清零;审计 AUDIT PASS(0B/0M/3Minor);`docs/CHECKLIST.md` B 段改写为手动三档验收场景
- **Status:** done (2026-12-28;DSH 执行完毕;亲自抽查+独立审计 PASS;未实弹 POST;已统一 commit;真机验收待主人按 CHECKLIST A1/B1-B3)

### S9: 视觉调色(方案A 白卡浮微暖纸底)+故事阅读排版放宽 【done】
- 任务书 `S9_TASK.md`(保持原位 `docs/tasks/S9_TASK.md`);起因=主人真机反馈主页面底色偏黄+故事正文页文字挤;梅菲斯特 Lab 量化(底黄 b*3.7/卡 1.5)出三方案主人拍板 A;2 文件 +12/-12(仅 light 分支,dark 字节级不动)
- **调色**:`paperBackground` #F6F3EC→#FAF8F5(黄度 b* 3.7→1.7)、`cardBackground` #FDFCF9→#FFFFFF(底卡 ΔE=2.88 浮起层次)、`bentoBg`→(0.988,0.980,0.961,0.96)、`paperTone` #FAF7F1→#FCFBF8;`softSurface`/双影/马卡龙跳色/dark 全不动
- **排版**:`lineSpacing` 三档 8/9/11→10/11/13、正文段距 +6→+10、左右边距 22→28、章头 top 14→24、分隔线 v20→24;字号档位不动
- **验证**:clean build BUILD SUCCEEDED(0 error,warning=9 条基线);旧色值 grep 0 残留;审计 AUDIT PASS(0B/0M/2Minor:任务书 A4 旧值笔误 0.949 应为 0.957,已按 HEAD 实际值处理+注记);构建模板:xcodebuild 须 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`+独立 `-derivedDataPath`
- **Status:** done (2026-12-28;DSH 执行完毕;亲自抽查+独立审计 PASS;已统一 commit;真机复验待主人按 CHECKLIST 阶段 G)


### S10: 主页底色纯白+其他页底回米白#F6F3EC(最终方案) 【done】
- 任务书 `S10_TASK.md`(保持原位 `docs/tasks/`);起因=主人真机反馈底色仍偏黄(护眼加成),三问拍板:主页底纯白/其他页底回 S9 前米白 #F6F3EC/主页贴底 chip+刷新钮米白;彩卡/白卡/白胶囊/ChatView/StoryView/dark 全零改动;2 文件 +7/-5
- 改动:`DreamTheme.swift` `paperBackground` light 回 #F6F3EC+新增 `homePaperBackground`(纯白)/`creamSurface`(米白)双 token(dark 照抄现值);`HomeView.swift` L90/L149/L189 三处换引用
- 验证:clean build 0 error/warning 基线 9×2;dark 字节级复核(原 22 条 byte-identical+新增 2 条照抄现值);独立审计 **PASS(0B/0M/1Minor=任务书白胶囊计数笔误,零触碰)**;彩卡三重边界(彩色主体+inkBorder+双影)纯白底无白斑,仍嫌弱留 S11 一行调阴影
- **Status:** done (2026-12-28;DSH 执行完毕;亲自抽查+独立审计 PASS;已统一 commit;真机复验待主人按 CHECKLIST 阶段 G)

## DSH 执行规范(来自 dsh_xcode_sop)
- 插件:~/.dsh/profiles/{web,headless}/node_modules/@zseven-w/dsh-xcode/(已 patch 两处,⚠npm reinstall 会抹 patch)
- 前置:**Xcode 开着 DreamLanding 工程**;插件桥已信任零弹窗
- 工具入参叫 workspaceDir(非 cwd);插件桥要 tabIdentifier;diagnostics 用工作区相对路径(`DreamLanding/X.swift`)
- ⚠ DSH 勿与 GLM 并发;杀进程精确 PID
- 每片任务书须含:验收标准+三件套路径(执行完回写 progress.md)

## Key Constraints(防踩坑)
- 不动 `ios/` 下 `*.bak_*` 备份
- App Group=group.com.example.dreamlanding;bundle com.potato.dl2027(+widget);team 5D739X756Z Automatic
- 家园 server+chatapp 无鉴权(tailscale);App 自有服务 8795/8796 要 Bearer(DreamConfigStore)
- 后端零改动红线:任何「后端缺端点→补一个」的想法都违反拍板,发现缺口先报主人

## 全片总结(S1–S6)
- **交付范围**:DreamLanding iOS 原生 SwiftUI 收编家园四页 + 定位/缓存/同步/通知体系:①S1 朋友圈(仿微信 feed/发帖/评论/点赞/九宫格/分页)+四页导航骨架;②S2 故事书架/目录/阅读器(微信读书风+进度记忆+莫兰迪 UI 精修 S3P1);③S3 chat 聊天(会话列表/红角标/切泡/语音播放/图片/翻页/乐观发送,新增 ChatService/ChatView);④S3P2 定位 WiFi-SSID 加固(`NEHotspotNetwork.fetchCurrent`,SSID>GPS 围栏+一键登记+手动兜底+优雅回退,GPS 偏差修复);⑤S4 见面模式全新磨玻璃/马卡龙 UI(五角色色+旁白/台词双样式+场景两级级联+便签+mode 状态机/残留对账/双流隔离)+聊天背景只读渲染共享磁盘缓存;⑥S4.5 统一 CacheStore 四模块 JSON 窗口缓存(chat/meet 30、朋友圈 30、小说最近 3 章,先显后刷/断网回看/损坏静默重建);⑦S5 SyncScheduler 秒同步+前台 2.5s/15s 快慢档+后台真停+本地未读通知(角色名+条数、去重、权限门卫)+AppRouter deep_link 冷热启 App 内直达;⑧S6 接缝总审计+红线终检+`docs/CHECKLIST.md` 主人真机验收清单+1 处 Meet 缓存边界翻页极小缝修复。
- **新增服务/视图文件**:GaiaNavigation、MomentsService/View、StoryService/View、ChatService/View、MeetService/View、CacheStore、SyncScheduler、NotificationCoordinator、AppRouter;模型扩展 DreamModels;pbxproj 手工注册完整(34 app Swift + 5 widget)。除 App 写入既有后端 API 外,`server/` 自 S1 起零改动(既有 `3bfda48` duty_name 为 S1 前历史 commit,见 S6 红线说明)。
- **验证体系**:每片 clean build(`/tmp/dl_dd_s*`)+ 只读 API/本地探针 + 独立子 agent 只读审计(初检→修复→复核);S6 汇总矩阵 8 项全部有探针/静态链路证据(Scheduler 19/19、AppRouter 36/36、Cache 17/17、Read 9/9、Meet 分页模拟),最终 clean build 0 error/0 新 warning;全程未实弹服务端写 POST(S1–S6 真实写入留主人真机验收)。
- **诚实边界(详见 docs/CHECKLIST.md F1)**:本地通知无 APNs——仅 App 前台发现未读时投递,被杀/后台期间不主动发现/通知;聊天锁屏文案仅角色名+未读数(HomeFeed 既有通知仍含摘要);Meet 语音仅占位、用户不能发图/录音;媒体不落盘(断网仅 JSON 文字/CDN 图占位);ChatList/MeetHome digest 不缓存;`dreamlanding://meet` 仅到见面首页不直达房间;`settings`/`meet` 无内置通知 deep_link;Meet 不推进聊天已读;S6 红线字面 `ef22a55..HEAD -- server/` 因 S1 前 `3bfda48` 非空(待主人/梅菲斯特裁决基线)。
- **收尾状态**:HEAD `782e614` 未 commit;S6 工作区改动=`docs/CHECKLIST.md`(新)、`docs/tasks/S6_TASK.md`(新/归档)、`progress.md`、`task_plan.md`、`findings.md`、`ios/DreamLanding/Views/MeetView.swift`(缝修复 6 行);`server/` 零改动;`*.bak_*`/`s6_dsh.log`/`dreamlanding_sop（作者）.md` 未动;真机验收入口=`docs/CHECKLIST.md`(⌘R 起按 A→F 顺序执行)。

### S23: 聊天键盘点按收起(私聊+群聊,微信式交互) 【done】
- 任务书 `docs/tasks/S23_TASK.md`;完成报告 `docs/tasks/S23_DONE.md`;基线 `ef42251`(S22.2);仅改 `ios/DreamLanding/Views/ChatView.swift`(+12)·`GroupChatView.swift`(+4),无新增源码文件,未改 server/pbxproj/发送逻辑,未 git commit
- 实现:私聊 `ChatView.swift:1292-1299` keyboard toolbar「完成」(`ChatPalette.accentGreen`);私聊 `:1486-1489` 与群聊 `GroupChatView.swift:1339-1343` messageArea 外层 ZStack `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`;群聊输入经 `GroupMentionTextView.updateUIView` 既有 resign 桥收起;保留两边 `.scrollDismissesKeyboard(.interactively)` 与群聊既有工具条
- 验证:`_dsh_work/s23_build.log` BUILD SUCCEEDED(0 error / 19 warning 行=既有 9 条诊断+Widget 提示,改动文件 0 warning);iPhone 18 Pro iOS 27.3 实弹:私聊/群聊输入→点空白或气泡收键盘且草稿保留(未发送)、点「完成」收起、长按删除菜单、图片 lightbox、群语音播放、@芯片插入、滚动/回底全 PASS;未发/未删任何消息;截图 `_dsh_work/s23_shots/`(15 张);`_dsh_work/dd` 与临时物已清
- **Status:** done (2027-01-02;DSH 执行+独立审计 PASS_WITH_RISKS;主人模拟器验收通过;已 commit+push github/main;过程截图/日志已按指令清理)
### S25: 移除键盘「完成」工具条 + 见面模式长按删本地 【done】
- W1: ChatView/GroupChatView 各-8 行键盘工具条,收键盘=S23/S24 手势,零逻辑改动
- W2: MeetView +85/-8:VM `deleteMessage`(确认弹窗+toast+触感)+`ChatDeleteStore.meetDeletedSeqs`,init/云端合并/poll/loadEarlier 四处过滤,水位取原始 seq;server/pbxproj/Services 零改动
- 验证: 构建 0error/19warn 基线一致;实弹 W1/W2 全过含杀 App 重启持久性;审计 8/8 ✅
- **Status:** done (2027-01-03;DSH 执行+独立审计 PASS_WITH_RISKS:2 MINOR 非阻断,详见 docs/tasks/S25_AUDIT.md;已 commit+push github/main;过程截图/日志已清理)
