# S4 任务书:见面模式(meet)+ 聊天背景只读渲染(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ df9dc1a)
> 侦察事实库:findings.md §3(Chat 侧全部后端契约,已核验)

## 0. 一句话
App 新增"见面模式"(chat 模式的姊妹篇,原网页版手帐风主人嫌重,本片**全新设计**),顺带给 ChatView 补上**聊天背景图只读渲染**。后端零改动。

## 1. 后端契约(已侦察,零改动,直接用)
- **模式存储**:meta KV `meet_state`,`/api/chars` 每角色带 `mode` 字段
- **POST /api/mode** `{char_id, mode, scene, note}`:进入/退出见面+场景+手帐便签(⚠开发期禁实弹,见红线)
- **历史双流隔离**:`GET /api/history?char=&limit=&mode=meet` 拉见面行;chat 流已滤 meet 行(S3 已做 mode=chat)
- **poll**:`GET /api/poll?since=` 沿用,自行侦察响应中 mode 相关字段(参考 index.js 用法)
- **persona 注入**:`assets/personas/_meet_reminder.md` 每轮注入(后端行为,App 无感知,此处仅背景知识)
- **背景图**:`GET /api/config` → `bg_all:{char:{mode:none|color|image, value}}`+`avatar_user`;图片=URL(相对根,拼 https://macbook-pro.tailbcb960.ts.net)

## 2. 本片两件事

### A. 聊天背景只读渲染(ChatView 顺带升级)
- ChatView 进入时拉 `/api/config`,该角色 `bg_all[char].mode==image` → 铺底图(value URL);color → 铺色;none → 现有默认
- **缓存**:首次下载存本地(App Group/Cache 皆可,自侦察 DreamConfigStore 风格),之后启动静默校验(URL 或内容 hash 变化才重拉),不变用本地——**见面模式共享同一份缓存**(同图同缓存,一套代码两处用)
- 磨玻璃气泡在底图上要保证可读性(底图上有 Material 面板托底,注意对比度)

### B. 见面模式(全新 UI,主人已拍板设计基调)
- **入口**:角色会话列表每角色加"见面"入口(网页版=meet-entry 按钮,App 端样式自设计,icon 或按钮)
- **进入**:`POST /api/mode`(mode=meet+scene);**退出**回 chat(mode=chat)。⚠**审计期禁实弹 POST**(只静态审查+GET 只读探针看 mode 字段真格式),真实切换=主人真机验收
- **主界面=对话流**(与 chat 同构但视觉独立):
  - 主体气泡:**苹果风高级立体阴影磨玻璃卡片**(大 radius 低 opacity 阴影,参考 S3P1 目录卡片质感)
  - **双输出样式区分**(核心需求):
    - 括号()旁白描述 → **白底磨玻璃气泡+黑字**(可灰黑/斜体,与 S3 chat 的括号段处理风格呼应)
    - 台词部分 → **角色代表色的奶油马卡龙底色块**(inline 彩底块/贴纸感),**彩铅质感**(参考 App 主页彩铅风格),黑字或深字
  - **user 气泡**:与角色气泡颜色区分(奶油马卡龙系,如统一奶咖/燕麦色),勿用角色色防混淆
- **五角色代表色(马卡龙调,勿高饱和)**:夏以昼=橙、秦彻=红、黎深=蓝、沈星回=紫、祁煜=粉
- **场景选择**:`scene` 参数(两级级联?自行侦察 index.js 的场景列表来源后决定,若场景列表在 JS 硬编码则照抄清单)
- **手帐便签**:`note`(进入时可选填,网页版手帐风遗留概念,App 端做成轻量可选输入)
- **底图**:与 chat 共享(见 A,同 URL 同缓存)
- 深色模式适配;新配色 WCAG 对比度实算 ≥4.5:1(沿用 S3P1 方法)

## 3. 工具与纪律
- **impeccable skill 必须调用**(craft-floor 一定读;polish/colorize 视路由),UI 质感是本片一半的命
- 新文件放 Views/MeetView.swift + Services 需要的话 MeetService.swift 或并入 ChatService(mode/history-m复用);新文件手动注册 pbxproj;新模型进 DreamModels.swift
- 编译:`-derivedDataPath /tmp/dl_dd_s4 ... build`,新改动 0 error 0 warning(既有基线不新增)
- **红线**:服务端零改动;禁一切 POST 实弹(mode/msg/retry 全静态审查);勿 git commit
- 完成后:独立子 agent 审计(重点=mode 状态机/双流隔离不串/背景缓存降级路径穷举/UI 对比度)→ 执行摘要 append progress.md → task_plan.md 记 S4 → 任务书归档 docs/tasks/
