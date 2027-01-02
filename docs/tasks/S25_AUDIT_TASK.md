# S25 独立审计任务书

> 你是独立审计员,与执行者不是同一会话,**只读代码+构建验证,除本审计报告外禁止修改任何仓库文件**(临时构建产物放 _dsh_work/audit_dd/)。不 git commit。不启动模拟器实弹(执行者已做,你复核其证据即可)。

先读 docs/tasks/S25_TASK.md(需求与红线)与 docs/tasks/S25_DONE.md(执行者自述),再逐项核:

## 审计清单
1. **红线核查**:`git status --short`+`git diff --stat HEAD`,源码改动面必须=仅 ios/DreamLanding/Views/{ChatView,GroupChatView,MeetView}.swift 三文件;`git diff HEAD -- server/ ios/DreamLanding.xcodeproj/ ios/DreamLanding/Services/ ios/DreamLanding/Models/ ios/DreamLanding/ContentView.swift ios/DreamLanding/DreamLandingApp.swift ios/DreamLanding/Info.plist` 逐一为空;Views/ 下除三目标文件外零 diff;ChatDeleteStore 本体(ChatService.swift)零 diff。
2. **W1 正确性**:两文件 grep `ToolbarItemGroup(placement: .keyboard)`/`Button("完成")` 无残留;S23 手势(.simultaneousGesture 点空白收键盘/.scrollDismissesKeyboard/.focused)与 inputFocused 逻辑完整未动;diff 中无越界删改。

3. **W2 数据层正确性**:MeetRoomViewModel.deleteMessage 与 ChatView 版(约1105-1124)逐行为镜:seq>0 → ChatDeleteStore.add+messages.removeAll+renderedSeqs.remove+freshSeqsThisSession.remove+errorBySeq 清理+CacheStore.saveMeetMessages(charId 同键);seq<=0 仅内存移除不入表。三处过滤点齐全:init 缓存秒显/loadLatestHistory 云端合并(fetched 出口或 merged 出口,语义一致即可)/applyPoll fresh 增量;**sinceSeq 水位仍取原始最大 seq 不因过滤下降**;确认删过的行无任何复活路径(含历史翻页 loadEarlier 若存在同样过滤或明确披露)。
4. **W2 UI 层正确性**:MeetMessageRow 保留原签名仅加 onRequestDelete 尾参(带默认值 nil 或闭包可选,不破坏其他调用);userRow/assistantRow 气泡 contextMenu 红色删除(role: .destructive+trash 图标);系统横幅(MeetSystemBand/isSystem 行)不挂菜单;确认弹窗 isPresented 绑定 deleteTarget+destructive 删除+cancel 取消+sensoryFeedback(.success, trigger: deleteFeedback);删除后 toast「已从本地移除」;与 S24 点空白收键盘 simultaneousGesture 共存无冲突。
5. **无交叉污染**:静态推演 ChatDeleteStore 同 charId 键被 chat/meet 两视角共享——ChatView 过滤的行集(mode=chat 可见)与 MeetView 行集(mode=meet 可见)经 ChatService 行可见性(isVisibleInMeet/mode 字段)天然互斥,删除 meet 行不会隐藏 chat 行,反之亦然;若发现行集存在交集场景(横幅/系统行)须如实分级披露。
6. **DONE 如实**:自述行号/行数与真实 diff 一致;截图证据(若存)真实非空;清理记录如实。
7. **残留核查**:新增 diff 无 seed/#if DEBUG/print 调试残留;git status 未跟踪应仅 S25 文书与 _dsh_work/。
8. **构建复核**:独立 derivedDataPath 重构建:`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build 2>&1 | tail -40`,0 error;warning 对比基线(S23_AUDIT.md 记录 19 行/9 条既有诊断)无新增;完成后删除 _dsh_work/audit_dd/。

## 交付
写 docs/tasks/S25_AUDIT.md:逐项结论(✅/❌+证据行号)、问题分级(BLOCKER/MAJOR/MINOR)、末尾单独一行总裁决:`VERDICT: PASS` / `VERDICT: PASS_WITH_RISKS` / `VERDICT: FAIL`(有 BLOCKER 即 FAIL)。stdout 末尾打印 `S25_AUDIT_DONE`。
