# S19 任务书:群聊文本气泡按句拆分(标点分泡)

> 你是本仓库的执行工程师,前端设计用 **impeccable skill**。动手前先读 task_plan_群聊.md、findings_群聊.md、progress_群聊.md、docs/tasks/S18_TASK.md+S18_AUDIT.md(红线与观察项)+S18_DONE.md。

## 0. 目标
群聊房间内,角色/小墨的**文本消息**遇到句末标点(中文圆句号。、感叹号！、问号？)时拆成多个气泡连续堆叠,缓解长文本挤一个泡的问题。微信式观感:同一发送者的多句=垂直多个泡。

## 1. 红线(违者返工)
1. **零后端**;`server/`、`ContentView/MeetView/HomeView/DreamLandingApp/SyncScheduler/NotificationCoordinator/ChatRoomView/ChatView(私聊)/ChatService.swift`、`project.pbxproj` 全部 **0 diff**
2. **MeetBubbleParser 禁改**(定义在 MeetView.swift,红线文件);新拆句函数放 GroupChatView.swift
3. 纯渲染层改动:**不改消息模型/缓存/网络/合并逻辑**;写端点零实弹(验收不发新消息,只用既有真实历史消息)
4. 语音/图片/系统/错误/待确认(pending"……")行**不拆**;单句消息(无句末标点)保持单泡与现状完全一致
5. 不 git commit;临时物用完清理(log 保留)

## 2. 现状锚点(GroupChatView.swift)
- `GroupMessageRow`@1618;userRow@1655(小墨右列,`contextMenu { deleteMenu }`@1658 包裹整个 userContent)
- user 文本@1683-1685:单 `Text`(整个 content 一个泡)
- assistantRow 文本@1770-1800:先 `MeetBubbleParser.parse` 得 parts;`.narration`→groupGlass 泡@1776;`.say`→GroupCrayonBubble@1788,`seed(seq:index:)`@1905
- 拆句插入点:parts 之后的**段内**再拆

## 3. 切片(完成一项勾一项)
- [ ] **W1 纯函数**:GroupChatView.swift 内新增 `enum GroupSentenceSplit { static func sentences(in: String) -> [String] }`
  - 规则:句末标点=。！？(全角三种);切分点在标点**后**;连续同类标点(如！！！)归前句不重复切;标点后紧跟的右引号/右括号(」』"'）】》)归属前句;各句 trim 首尾空白;空句丢弃;结果仅 1 句时返回原样(调用方走单泡现状路径)
  - 独立 swiftc 断言:空串/无标点/多句/连续标点/尾随引号/换行混排/半角句点与小数不切/标点开头/全角数字混中文
- [ ] **W2 assistant 行拆句**:`.say` part 拆句→ForEach 多个 GroupCrayonBubble(VStack spacing 6,同 maxBubbleWidth);seed 加 subIndex 维度(如 `seed(seq:index:sub:)` 重载)保每泡蜡笔纹理有差异;`.narration` part 同样拆句→多个 groupGlass 泡(spacing 6)
- [ ] **W3 小墨行拆句**:user 文本拆句→VStack(alignment:.trailing, spacing 6) 多个现有样式 user 泡(样式抽小私有 func 复用,避免复制粘贴);`contextMenu`/长按删除仍挂整条(删=整条消息所有分泡一起删)
- [ ] **W4 回归自查**:构建 0 error+改动文件 0 新 warning;断言全过;语音/图片行渲染不受影响;fresh 动画仍整条触发
- [ ] **W5 模拟器真数据验收**:在真实群历史里找一条**多句长文本** assistant 消息与一条小墨多句消息(只读,不发新消息);浅色截图 2-3 张(逐张上传勿并发)证明分泡;截图含上下文(头像昵称可见)
- [ ] **W6 回写**:docs/tasks/S19_DONE.md(含截图路径/断言数/红线自检)+findings/progress/task_plan 三件套;清理临时物

## 4. 交付物
- 改:ios/DreamLanding/Views/GroupChatView.swift(W1/W2/W3,预计 +90/-25 以内)
- 新:docs/tasks/S19_DONE.md
- 无新源码文件;pbxproj 不动
