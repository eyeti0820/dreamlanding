# S4.5 任务书:四模块轻量本地缓存(chat/meet/朋友圈/小说)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ S4 刚 commit)
> 前置:S4 已完工(MeetService/MeetView/bg 磁盘缓存已就位,可复用其缓存基建风格)

## 0. 一句话
给 chat 聊天、meet 见面、朋友圈、小说四个模块加**轻量本地 JSON 窗口缓存**:进页先秒显缓存、后台拉云端替换;断网可回看。**不做 CoreData 全量库**(与云端同步的初衷相背),后端零改动。

## 1. 主人已拍板的设计决策(勿改)
- **窗口大小:30 条**(chat/meet 每角色每流各 30;朋友圈 30 帖;小说见 §3)
- **修剪策略:写时修剪**(落盘时只保留最新 30,**不提供任何手动清理入口**)——存储天然硬上限,主人明确否掉了手动清理方案
- 存储介质:**Caches 目录**(非 Documents),系统磁盘紧张时可自动回收;总量自然上限 <2MB
- **媒体文件不落盘**:朋友圈图片/语音维持在线拉(现有行为),本片只缓存 JSON 文本;bg 图已有文件缓存不动
- 真相源永远是云端:缓存仅为"进页零等待+断网回看",不做离线编辑

## 2. chat / meet
- 每角色每流一个 JSON 文件(如 `chat_<charId>.json` / `meet_<charId>.json`,Caches/dl_cache/ 下)
- 进页:**有缓存先渲染(标记"同步中")→ 后台 GET /api/history?limit=30 拉云端最新窗口 → 合并/替换 → 落盘 trim 30**
- 打开期间 poll 增量轮询照旧,新消息同样进落盘
- 翻旧消息(beforeSeq 分页)照旧在线拉,不入缓存
- 已读进度(既有 UserDefaults)不动
- 缓存损坏/解码失败:静默丢弃重建,不崩不报弹窗

## 3. 朋友圈 / 小说
- 朋友圈:进页先显缓存 → 后台 fetchPosts 替换 → 落盘 30 帖;图片在线
- 小说:
  - 书架列表(fetchStories)+书详情含目录(fetchStory):缓存 JSON,先显后刷
  - 章节全文:每本书**只保留最近读的 3 章**(主人刚读过的上下文,断网可续读);新书章节缓存超过 3 章时删最旧
  - 阅读进度(既有 UserDefaults StoryProgress)不动
  - 若云端章节内容可能更新(重生成),以后台拉到的新版为准覆盖

## 4. 实现约束
- 统一轻量工具(一个 CacheStore/文件读写+trim 的 util 即可,勿过度设计;可参考 MeetService 既有 DiskIndex 风格)
- 新文件手动注册 pbxproj;编译 `-derivedDataPath /tmp/dl_dd_s45`,新改动 0 error 0 warning
- **红线**:服务端零改动;禁一切 POST 实弹(本片纯只读+本地);勿 git commit
- 完成后:独立子 agent 审计(重点=先显后刷的覆盖竞态/trim 正确性/缓存损坏容错/Caches 目录合规/断网路径穷举)→ progress.md append → task_plan.md 记 S4.5 → 任务书归档 docs/tasks/
