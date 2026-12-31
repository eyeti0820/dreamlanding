# S18 任务书:长按删除消息(群聊+私聊,仅本地)

> 你是本仓库的执行工程师,前端设计用 **impeccable skill**。动手前先读 task_plan_群聊.md、findings_群聊.md(§2契约+§8)、progress_群聊.md、docs/tasks/S17_TASK.md+S17_AUDIT.md(观察项)+S17_DONE.md。

## 0. 目标
主人在群聊房间和私聊房间都能**长按气泡(文本/图片/语音)→确认→从本地移除该消息**。纯本地隐藏:服务器不动,重新拉取/重启App后该消息不得复活。

## 1. 红线(违者返工)
1. **零后端**(server/ 不碰);**禁调 ChatService.deleteAttachment/G GroupChatService 同名删除端点**——那是真删服务器附件的接口(待上传回滚用),本地删除绝不能碰
2. **零实弹写**:模拟器验收只读;发送按钮禁按;不触发任何写端点
3. **私聊零回归**:既有排序/去重/已读/通知/红点语义不变;ChatView.swift 仅允许改:ChatRoomView气泡行(加contextMenu)+ChatRoomViewModel(删点+ingestion过滤)+初始缓存加载过滤。聊天列表/群卡/S17新增代码禁动
4. MeetView/ContentView/HomeView/NotificationCoordinator/SyncScheduler 本切片禁改
5. 构建用仓库标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`(S17审计注记:勿用非法flag串)
6. 不 git commit

## 2. 技术锚点(已侦察)
- 群:GroupChatView.swift 消息合并三 ingestion 点:~489-513(初始/全量合并)、~561-586(轮询增量)、~421-438(缓存加载);气泡行 seed:文本~1716、语音~2034/2060、图片~1404
- 群pending( seq≤0 待确认):已有 removePending 流(642-684),内存移除即可,不入持久
- 私聊:ChatView.swift ingestion:~747(cloudVisible)、~805(新消息append过滤)、~860(pollOnce visible);初始缓存加载找 ChatRoomViewModel 加载点
- ChatReadStore@ChatService.swift:649-683 是 store 范式(keyPrefix+UserDefaults+纯函数),照此风格加新 store
- S16群重置(确认弹窗):本地重置入口,须联动清空隐藏表

## 3. 工作项
- **W1 ChatDeleteStore**(ChatService.swift,贴 ChatReadStore):key `dl_chat_deleted_seqs_<charId>`(charId 私聊角色id或"group"),存JSON seq数组;API:`deletedSeqs(for:)->Set<Int>`/`add(charId:seq:)`幂等/`removeAll(charId:)`(重置联动);纯函数+边界断言(空/重复/乱序/大seq)
- **W2 群聊**:三个 ingestion 点+缓存加载全部过滤 hidden seqs(含 renderedSeqs/freshSeqs 同步剔除);文本/图片/语音气泡行加 contextMenu「删除」(红色+触觉反馈)→confirmationDialog「删除这条消息?仅从本地移除」→移除+持久;群重置确认弹窗路径同步 removeAll("group")
- **W3 私聊**:气泡行(文本/图片/语音)同样 contextMenu+确认+移除+持久;~747/805/860+初始缓存加载过滤;chatId 用私聊角色id
- **W4 断言**:W1纯函数+隐藏过滤合成测试(删→重拉→不复活,内存级模拟 ingestion)
- **W5 构建模拟器**:xcodebuild 0 error(改动文件0新warning);真数据验收:群房长按删1条真实消息→强制重拉(触发轮询15s)不复活→重启App不复活;私聊删1条同验;浅色截图2-3张
- **W6 回写**:docs/tasks/S18_DONE.md+三件套;清理临时物(log保留);git status 仅预期交付物

## 4. 交付物
- 改:Services/ChatService.swift(W1)
- 改:Views/GroupChatView.swift(W2)
- 改:Views/ChatView.swift(W3)
- 新:docs/tasks/S18_DONE.md
- 无新源码文件,pbxproj 不动
