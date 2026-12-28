# Task Plan: DreamLanding App 收编家园四页(朋友圈/故事/聊天/见面)

> 2026-12-27 创建,同日主人拍板定稿(A1-A6 落定)。执行=DSH(DeepSeek harness)+dsh-xcode 插件;每片完成调**子 agent 独立审计**;回写本三件套。
> 需求源:HANDOFF_native_home_pages.md(不入 git)+ 主人会话拍板。本三件套**入 git**。

## Goal
把家园「朋友圈/我们的故事」与「chat 聊天/见面」做进 DreamLanding iOS App(SwiftUI 原生),**对齐现有已上线功能、后端零改动**,与云端同一套库双向异步同步(微信/飞书式),消息提醒 App 直接收。

## Current Phase
**S1 导航骨架+朋友圈 + S2 故事书架+阅读器 + S3 chat 聊天 + S3P1 故事书 UI 精修 + S3P2 定位 WiFi-SSID 加固 已完成(独立审计/复核 PASS with minors,待主人真机验收);下一片 S4 见面(重设计)**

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

### S4: 见面(重设计) 【pending】
- 苹果磨玻璃卡片+奶油马卡龙点缀+系统字体,功能对齐现有 meet 模式
- POST /api/mode{char_id,mode:'meet',scene,note};见面消息流 mode=meet(/api/history mode 过滤);场景切换 UI
- **Status:** pending

### S5: 同步+通知集成 【pending】
- 打开 App 秒同步(scenePhase active 立即拉);前台快轮询(参照网页 2.5s/15s 分级)
- HomeFeedMonitor 扩展:/api/chars last_seq 对比本地已读→未达发本地通知(锁屏可见,复用现有 UNUserNotificationCenter+deep_link 体系)
- 通知点击 deep_link→App 内对应页(不再开 Safari)
- 与现有 300s posts/stories 轮询统一编排,避免双轮询
- **Status:** pending

### S6: 总审计+真机验收 【pending】
- 每片:DSH 产出→**DSH 调子 agent 独立审计**(对照验收标准)→回写三件套
- 编译验证:xcodebuild CODE_SIGNING_ALLOWED=NO(见 findings §1)
- 主人真机 Xcode ⌘R 验收
- **Status:** pending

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
