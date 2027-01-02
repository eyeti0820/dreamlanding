# S23 独立审计任务书

> 你是独立审计员,与执行者不是同一会话,**只读代码+构建验证,除本审计报告外禁止修改任何仓库文件**(临时构建产物放 _dsh_work/audit_dd/)。不 git commit。不启动模拟器实弹(执行者已做,你复核其证据即可)。

先读 docs/tasks/S23_TASK.md(需求与红线)与 docs/tasks/S23_DONE.md(执行者自述),再逐项核:

## 审计清单
1. **红线核查**:`git status --short` + `git diff --stat HEAD`,源码改动面必须=仅 ChatView.swift(+12) 与 GroupChatView.swift(+4);`git diff HEAD -- server/ ios/DreamLanding.xcodeproj/ ios/DreamLandingWidget/ ios/DreamLanding/Services/ ios/DreamLanding/Models/ ios/DreamLanding/ContentView.swift ios/DreamLanding/DreamLandingApp.swift ios/DreamLanding/Info.plist` 逐一为空;其余 ios/Views/*.swift 除上述两文件外零 diff。
2. **实现正确性**:①两页手势均为 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`,挂在 messageArea 的 ZStack(含 stateOverlay 覆盖);②手势体内无其他副作用;③私聊新增 keyboard toolbar「完成」写法对齐群聊既有(:1096-1103 附近),不改既有 navigationBar toolbar 隐藏;④群聊 GroupMentionTextView 的 isFocused/resignFirstResponder 桥原样;⑤两处 `.scrollDismissesKeyboard(.interactively)` 保留。
3. **回归风险静态审查**:simultaneousGesture 与子视图 Button/onTapGesture/contextMenu/longPress 的共存关系;ScrollView 拖拽是否会被 TapGesture 干扰(理论上移动即 fail);`.contentShape(Rectangle())` 是否可能吞掉子视图命中(应不会,contentShape 只定义自身形状);onChange(of: inputFocused) 失焦分支无副作用。
4. **DONE 如实**:自述行号/行数与真实 diff 一致;截图索引文件在 _dsh_work/s23_shots/ 真实存在且张数对得上;实弹结论与 _dsh_work/s23_run.log 中记录一致(抽查点按收起/完成按钮/长按菜单/lightbox 关键片段);无夸大(特别是"软键盘未渲染,以候选条/输入栏位移为证据"这一环境边界是否如实披露)。
5. **残留核查**:grep 新增 diff 无 seed/#if DEBUG/print 调试残留;仓库根与 ios/ 无执行者遗留 tmp 文件(git status 未跟踪文件应仅 S23_TASK/S23_DONE 文档)。
6. **构建**:独立 derivedDataPath 重构建:`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build 2>&1 | tail -40`,0 error;warning 与基线(19 行/9 条既有诊断)对比无新增;完成后删除 _dsh_work/audit_dd/。

## 交付
写 docs/tasks/S23_AUDIT.md:逐项结论(✅/❌+证据行号)、问题分级(BLOCKER/MAJOR/MINOR)、末尾单独一行总裁决:`VERDICT: PASS` / `VERDICT: PASS_WITH_RISKS` / `VERDICT: FAIL`(有 BLOCKER 即 FAIL)。stdout 末尾打印 `S23_AUDIT_DONE`。
