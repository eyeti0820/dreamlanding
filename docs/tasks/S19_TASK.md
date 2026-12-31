# S19 任务书:群聊文本气泡按句拆分 + 房间UI紧凑化

> 你是本仓库的执行工程师,前端设计用 **impeccable skill**(先读 reference/craft-floor.md)。动手前先读 task_plan_群聊.md、findings_群聊.md、progress_群聊.md、docs/tasks/S18_TASK.md+S18_AUDIT.md(红线与观察项)+S18_DONE.md。

## 0. 目标
A. 群聊房间内,角色/小墨的**文本消息**遇到句末标点(。！？)拆成多个气泡垂直堆叠,缓解长文本挤一泡。
B. 房间UI紧凑化:①顶栏只显示群名「相亲相爱一家人」,不再显示「6 位成员」,**保留"正在输入"状态展示**(有人typing时副标题仍显示,空闲时不显示,不留空位);顶栏整体高度收窄。②快捷@芯片行:「全体」从首位**移到末位**。③输入区上下留白收紧(含芯片行与输入框之间、输入区与底部安全区之间),把屏幕让给聊天内容。微信式观感参照。

## 1. 红线(违者返工)
1. **零后端**;`server/`、`ContentView/MeetView/HomeView/DreamLandingApp/SyncScheduler/NotificationCoordinator/NotificationService/ChatListView` 及 pbxproj **零 diff**;`MeetBubbleParser`(实际定义在 ChatService.swift;任务书初版误写 MeetView.swift,S19 审计已纠正——两文件均属禁改红线)**禁改**——新拆句函数放 GroupChatView.swift
2. **只改 ios/DreamLanding/Views/GroupChatView.swift**(若确需第二文件,先在 stdout 说明理由并最小化)
3. 语音/图片/pending 行**不拆**;写端点**零实弹**(验收不发新消息);不改缓存/合并/已读逻辑
4. 不 git commit;临时构建/测试物用后清理

## 2. 现状锚点(侦察已核,行号±5)
- `GroupMessageRow` @1618,body 1641;isUser→userRow,else assistantRow
- assistant 文本走 `MeetBubbleParser.parse` @1771:parts 枚举(.narration 玻璃斜体泡 / .say GroupCrayonBubble),`Text(part.text)` @1776/1793
- 小墨单泡 `Text(text.isEmpty ? "……" : text)` @1685
- 顶栏 `Text("相亲相爱一家人")` @1028,副标题 `headerSubtitle` @1033,逻辑 @1102-1110(typing→「x正在输入」,否则「6 位成员」)
- 芯片行 mentionBar @1393;「全体」chip @1396-1404 **在首位**,成员 chip @1405+
- 输入区 padding @1538-1542(h12/v3)与 @1603-1605(h12/top4/bottom8),芯片行自身 padding 待自查
- `GroupMessageRow.seed(seq:index:)` @1905(fresh 动画种子,注意拆泡后需加 subIndex 变体防动画复用串扰)

## 3. 工作包(顺序执行)
- **W1 拆句纯函数** `GroupSentenceSplit`:遇 `。！？` 断句;连续句末标点(如`!!!`)归前句;句末引号(」』")跟随本句;换行符天然分段;空段丢弃;返回[String]。放 GroupChatView.swift 顶部纯逻辑区(无 SwiftUI 依赖,可抽段编译)
- **W2 assistant 拆泡**:.say/.narration 的 part.text 过 W1→多子气泡垂直堆叠(间距~4,同 part 内子泡共享同款式样;narration 子泡同玻璃斜体)。头像/昵称/时间戳只显示一次(现有结构)。seed 扩展 subIndex
- **W3 小墨拆泡**:userRow 文本同款拆分
- **W4 顶栏/芯片/输入区紧凑化**(impeccable):顶栏去「6 位成员」保 typing;高度收窄;「全体」移末位;输入区纵向 padding 全面收紧(保持触控目标≥44pt 可用性底线);视觉对齐微信密度感
- **W5 回归自查**:构建 0 error+0 新 warning;断言全过;语音/图片行渲染不受影响;fresh 动画整条触发不串扰;@提及插入功能不受芯片重排影响(identifier 不变)
- **W6 模拟器真数据验收**:真实群历史找多句长文本 assistant 消息+小墨多句消息(只读);验证顶栏/芯片行/输入区新布局;浅色截图 3-4 张(逐张上传勿并发):分泡效果、顶栏简化、输入区紧凑;含上下文
- **W7 回写**:docs/tasks/S19_DONE.md(截图路径/断言数/红线自检/布局前后对比说明)+findings/progress/task_plan 三件套;清理临时物

## 4. 交付物
- 改:ios/DreamLanding/Views/GroupChatView.swift(预计 +140/-40 以内)
- 新:docs/tasks/S19_DONE.md
- 无新源码文件;pbxproj 不动
