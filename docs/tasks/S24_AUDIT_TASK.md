# S24 独立审计任务书

> 你是独立审计员,与执行者不是同一会话,**只读代码+构建验证,除本审计报告外禁止修改任何仓库文件**(临时构建产物放 _dsh_work/audit_dd/)。不 git commit。不启动模拟器实弹(执行者已做+主人人工验收,你复核其证据即可)。

先读 docs/tasks/S24_TASK.md(需求与红线)与 docs/tasks/S24_DONE.md(执行者自述),再逐项核:

## 审计清单
1. **红线核查**:`git status --short` + `git diff --stat HEAD`,源码改动面必须=仅 ios/DreamLanding/Views/MeetView.swift(+4);`git diff HEAD -- server/ ios/DreamLanding.xcodeproj/ ios/DreamLandingWidget/ ios/DreamLanding/Services/ ios/DreamLanding/Models/ ios/DreamLanding/ContentView.swift ios/DreamLanding/DreamLandingApp.swift ios/DreamLanding/Info.plist` 逐一为空;ios/DreamLanding/Views/ 下除 MeetView.swift 外零 diff。
2. **实现正确性**:读 MeetView.swift 2430-2450 附近,手势必须为 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`,挂在 messageArea 的 ZStack 收口(含 stateOverlay 覆盖);手势体内仅失焦无其他副作用;写法与 S23 的 ChatView/GroupChatView 同款(可对照)。
3. **回归风险静态审查**:simultaneousGesture 与子视图 Button(返回 meet-back/菜单/发送)/onTapGesture/contextMenu/longPress/lightbox 的共存;ScrollView 拖拽理论上移动即 fail 不被吞;contentShape 只定义自身形状不吞子视图命中;既有 toolbar「完成」与 scrollDismissesKeyboard 路径不受影响。
4. **DONE 如实**:自述行号/行数与真实 diff 一致;_dsh_work/s24_shots/ 三张截图真实存在且非空;环境边界(硬件键盘勾选/微信抢焦作废证据/屏左缘坐标)披露如实,无夸大。
5. **残留核查**:新增 diff 无 seed/#if DEBUG/print 调试残留;git status 未跟踪应仅 S24 文书与 _dsh_work/。
6. **构建复核**:独立 derivedDataPath 重构建:`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build 2>&1 | tail -40`,0 error;warning 与基线(19 行/9 条既有诊断,见 docs/tasks/S23_AUDIT.md)对比无新增;完成后删除 _dsh_work/audit_dd/。

## 交付
写 docs/tasks/S24_AUDIT.md:逐项结论(✅/❌+证据行号)、问题分级(BLOCKER/MAJOR/MINOR)、末尾单独一行总裁决:`VERDICT: PASS` / `VERDICT: PASS_WITH_RISKS` / `VERDICT: FAIL`(有 BLOCKER 即 FAIL)。stdout 末尾打印 `S24_AUDIT_DONE`。
