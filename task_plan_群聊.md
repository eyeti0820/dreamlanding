# 群聊接入 DreamLanding — 总控任务计划(S15-S19)

## 任务
把家园系统「相亲相爱一家人」五角色群聊(后端 chatapp 群分支,零改动)接入 DreamLanding iOS App:
群聊房间页(MeetView 气泡口径+浅奶油薄荷绿苹果卡片感)+聊天列表置顶群卡+主页菜单直达入口+聚合通知+@芯片+重置(确认弹窗)+长按删除本地缓存(群+私聊)。

## 当前状态
- 摸底完成(后端 API 契约+App 资产盘点),需求与主人对齐完毕(终版决策见 findings_群聊.md §1)
- S15 服务层完成(commit 467de60,独立审计 8/8 PASS)
- S16 群聊房间页 UI 完成(commit 698e195,审计 10/10 PASS+83/83 断言)
- S17 已完成(commit 04ee356,审计 9/9 PASS)
- S18 长按删除本地隐藏(群+私聊)完成(commit 0a11839,审计 PASS 后返工回退群卡改动)
- S19 群聊气泡按句拆分+房间UI紧凑化执行完成,待独立审计:任务书=docs/tasks/S19_TASK.md,执行报告=docs/tasks/S19_DONE.md(W1-W7:GroupSentenceSplit 纯函数+assistant/小墨拆泡+顶栏去成员数保 typing/全体芯片移末位/输入区收紧;仅改 GroupChatView.swift +156/-82;构建 0 error/53 断言/真数据模拟器 3 张浅色截图/清理)

## 切片(每片:DSH 执行 → GA 子 agent 独立审计 → 回写文档 → 清残留 → commit)
- **S15 服务层**:GroupChatService/typing 端点/meta.speaker/群缓存复用/群卡数据聚合(pure data)。零 UI。
- **S16 群聊房间页 UI**:GroupChatView,MeetView 气泡复刻+薄荷绿主题+发图+语音+@芯片+重置确认弹窗+底图 bg_all['group']。
- **S17 入口+通知**:ChatListView 顶部置顶群卡(六格拼贴头像+preview+typing+未读)+HomeView 菜单直达+本地通知聚合"相亲相爱一家人:N条新消息"。
- **S18 长按删除+收尾**:群+私聊气泡长按删本地缓存(不碰云端);全量回写+CHECKLIST 验收+清理。
- **S19 分句拆泡+UI紧凑化**:群聊文本按 `。！？` 拆多气泡(语音/图片/pending 不拆);顶栏去成员数保 typing/全体芯片移末位/输入区收紧;仅改 GroupChatView.swift。

## 关键发现摘要(详见 findings_群聊.md)
- ChatService 现有 poll/send/upload 全带 charId 参数,传 "group" 即复用;/api/history 拒绝 group,初始全量走 poll full=1(最近 200 条)
- ChatMessageMeta 缺 meta.speaker 字段(群角色行必需)→ S15 W1
- CacheStore.loadChatMessages/saveChatMessages 按 charId 泛化,群传 "group";⚠ isVisibleInChat 过滤器需验证群行不被误滤
- 群 typing 专用端点 GET /chat/api/group/typing → {typing:[char_id...]};poll 响应的 typing 字段群分支语义不同,勿依赖
- /api/chars digest 无群卡 → App 群卡本地自聚合(照 web 端做法)
- 长按删除=纯本地缓存操作(主人已拍板不调云端 purge API)

## 文件清单(本线新增/触碰)
- ios/DreamLanding/Services/GroupChatService.swift(新,S15)
- ios/DreamLanding/Services/ChatService.swift(改:meta.speaker,S15)
- ios/DreamLanding/Services/CacheStore.swift(可能改:群行过滤口径,S15)
- ios/DreamLanding/Views/Chat/GroupChatView.swift(新,S16)
- ChatView.swift/HomeView.swift/ChatListView.swift(S17 入口)
- docs/tasks/S15..S18_TASK/AUDIT/DONE.md + 三件套(本文件)

## 验证悬崖(完成定义)
- 每片 xcodebuild 独立 derivedDataPath 构建 0 error(模板见 findings §6)
- S16-S18 完成后:模拟器 boot+install+截图核对(GA 侧);主人真机终验
- 写端点(/api/msg /api/upload)禁实弹探测(S3 纪律沿用);只读端点可探
