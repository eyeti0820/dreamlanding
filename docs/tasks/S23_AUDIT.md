# S23 独立审计报告：聊天键盘点按收起

- 审计日期：2027-01-02
- 审计对象：基线 `ef42251`（S22.2）工作区改动；执行者自述 `docs/tasks/S23_DONE.md`
- 审计方式：全程只读代码/diff/执行日志/截图 + 独立 derivedDataPath 重建；未启动模拟器、未改任何既有仓库文件、未 git commit。仅新增本报告，审计临时构建目录 `_dsh_work/audit_dd/` 已按任务书删除。

## 1. 红线核查 ✅

- `git status --short`：源码改动仅 2 个既有文件 `ios/DreamLanding/Views/ChatView.swift`、`ios/DreamLanding/Views/GroupChatView.swift`；另 `findings.md`/`progress.md`/`task_plan.md` 为 S23_TASK W6 要求的三件套回写（非源码）。未跟踪文件为 `docs/tasks/S23_TASK.md`、`docs/tasks/S23_DONE.md`（及审计派单方提供的 `docs/tasks/S23_AUDIT_TASK.md`）。
- `git diff --stat HEAD`：`ChatView.swift +12`、`GroupChatView.swift +4`（源码合计 +16/-0）；三件套文档 +22 行。
- 禁改路径逐一为空（0 行 diff）：`server/`、`ios/DreamLanding.xcodeproj/`、`ios/DreamLandingWidget/`、`ios/DreamLanding/Services/`、`ios/DreamLanding/Models/`、`ios/DreamLanding/ContentView.swift`、`ios/DreamLanding/DreamLandingApp.swift`、`ios/DreamLanding/Info.plist`。
- 其余 `ios/DreamLanding/Views/*.swift`（除上述两文件）零 diff。
- `git diff HEAD --check` 通过（exit 0）。

## 2. 实现正确性 ✅

1. **手势挂载位置与写法** ✅
   - 私聊：`ChatView.swift:1354` `messageArea` → `:1357` `ZStack`（内含 `ScrollView`、`:1461` `stateOverlay`、同步胶囊），`:1486-1489` 为 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`，覆盖 `stateOverlay` 空态/加载/失败区域。
   - 群聊：`GroupChatView.swift:1196` `messageArea` → `:1199` `ZStack(alignment: .bottom)`（内含 `ScrollView`、`:1311` `stateOverlay`、同步胶囊、typing 胶囊），`:1340-1343` 为同款 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`。
2. **手势体无其他副作用** ✅：两处 closure 均只有 `inputFocused = false`，无发送、导航、删除、状态写入等。
3. **私聊 keyboard toolbar** ✅：`ChatView.swift:1292-1299` `ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("完成") { inputFocused = false }.font(.subheadline.weight(.semibold)).tint(ChatPalette.accentGreen) }`，写法对齐群聊既有 `GroupChatView.swift:1096-1103`（`GroupPalette.accentText` 对应私聊配色），既有的 `.toolbar(.hidden, for: .navigationBar)`（`ChatView.swift:1238`）保留未改。
4. **群聊输入桥原样** ✅：`GroupChatView.swift:1638` `isFocused: $inputFocused` 绑定未改；`:2633-2651` `updateUIView` 原样，`:2642-2648` 的 `isFocused != uiView.isFirstResponder → DispatchQueue.main.async { resignFirstResponder() }` 桥接未改（该文件 diff 仅 4 行手势）。
5. **两处 `.scrollDismissesKeyboard(.interactively)` 保留** ✅：`ChatView.swift:1432`、`GroupChatView.swift:1267`，均不在 diff 内。

## 3. 回归风险静态审查 ✅（无 BLOCKER/MAJOR）

- **子视图手势共存**：手势挂在容器 ZStack 且使用 `.simultaneousGesture`，不抢占子手势；消息区内的气泡 `contextMenu`（`ChatView.swift:1866/1892`、`GroupChatView.swift:1796/1877`）、图片/语音 Button（`ChatView.swift:2196`、`GroupChatView.swift:1965` 等）仍可命中。执行日志实测长按删除菜单、图片 lightbox、群语音播放、@ 芯片插入均正常（见 §4）。
- **ScrollView 拖拽**：`TapGesture` 在触摸移动后失败，不会阻断 ScrollView 拖拽/惯性；执行者实测上滑、回底正常（`05_private_back_to_bottom.png`、`14_group_back_to_bottom.png`），且两处 `.scrollDismissesKeyboard(.interactively)` 未动。
- **`.contentShape(Rectangle())` 与命中测试**：仅把容器 ZStack 自身命中区域定义为整个矩形（使空白/`stateOverlay` 可点），不会吞掉子视图命中；子 Button/`onTapGesture`/`contextMenu` 照常生效。父级 `simultaneousGesture` 与子控件同时触发时仅额外把 `inputFocused` 置 false，符合“点消息区任意处收键盘”的需求。
- **`onChange(of: inputFocused)` 失焦分支**：`ChatView.swift:1457-1459`、`GroupChatView.swift:1307-1309` 均只在 `focused == true` 时滚底，失焦分支为空，无副作用。
- **残留不阻断风险**：点击图片/语音等子控件时也会一并收键盘（需求本意）；长按删除菜单若在抬起时被 TapGesture 同时识别，只会额外失焦，无数据副作用。

## 4. DONE 如实性 ✅

- **行号/行数**：`S23_DONE.md` 所述 `ChatView.swift` `:1292-1299`、`:1486-1489`，`GroupChatView.swift` `:1339-1343`、既有 `:1096-1103`/`:1267` 与真实 diff 一致；行数 `2451 → 2463`（+12）、`2992 → 2996`（+4）经 `wc -l` 与 `git show HEAD:<file> | wc -l` 核实一致。
- **截图索引**：`_dsh_work/s23_shots/` 实存 15 张，与 `S23_DONE.md` 索引中 15 个 png 文件名逐项匹配（`diff` 为空）；`01/02`、`06/07` 前后图 shasum 不同，非重复占位图。
- **实弹结论与 `_dsh_work/s23_run.log` 抽查一致**：
  - 私聊点空白收起/草稿保留：run.log:249-253、399-401；点气泡收起：run.log:409-414；工具栏「完成」可点按收起：run.log:403-407（"W2 works"）。
  - 长按删除菜单（私聊+群聊）：run.log:420-430、532；lightbox（群聊 seq 1718、私聊 qiyu seq 1389）：run.log:566-580、658-666；群语音、@ 芯片、滚动/回底：run.log:554-564、584、526-530、596-602。
  - 只读边界：未发送新消息、未删除真实消息，执行者以只读 API 复核末条 seq 未变（私聊 1296、群聊 1795），与 DONE 一致。
- **环境边界如实披露**：`S23_DONE.md:59,120` 明确说明无头/硬件键盘模拟下未渲染 QWERTY 软键盘，聚焦/失焦以“输入栏位移 + 候选条 + 键盘工具栏”为证据；群聊既有「完成」药丸在该环境未观察到亦如实披露并标注为非本轮引入（`:59,121`）。未发现夸大陈述。
- **文档小瑕疵（MINOR）**：`S23_DONE.md:41` 称“Widget signed stripping 提示 10 行（合计 19 行 warning）”；实际该提示为 1 行内拼接 10 条 warning，`grep -c "warning:"` 计 19 行（9 条既有诊断各占 2 行 + Widget 1 行）。计数口径不影响基线对比结论。

## 5. 残留核查 ✅

- 新增源码 diff 中无 `print(`、`#if DEBUG`、`seed`、`debugPrint`、`os_log`、`TODO/FIXME` 等调试残留（`git diff HEAD -- ios/ | grep` 无命中）。
- `git status` 未跟踪文件仅 `S23_TASK.md`/`S23_DONE.md`（及审计派单方预置的 `S23_AUDIT_TASK.md`）；仓库根与 `ios/` 无执行者遗留 tmp 文件。
- `_dsh_work/` 仅保留 `s23_build.log`、`s23_shots/`（15 张）及外层 harness 日志 `s23_run.log`（另有本审计 harness 日志 `s23_audit.log`）；执行者遗留构建目录 `dd/`、临时截图已按 DONE 清理。

## 6. 独立构建 ✅

- 独立命令（产物/日志全部落 `_dsh_work/audit_dd/`）：
  `xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`
- 结果：exit 0，`** BUILD SUCCEEDED **`，**0 error / 19 warning 行**。
- 既有诊断与基线一致（9 条）：`PickupCodeParser.swift`×3、`ShiftOCRParser.swift`×3、`SignalCollector.swift`×2、`SettingsView.swift`×1；另 Widget signed-stripping 提示（1 行拼接 10 条）。`ChatView.swift`、`GroupChatView.swift` **0 warning**，无新增 warning；与执行者日志 `_dsh_work/s23_build.log`（同为 19 warning 行/9 条诊断/0 error）逐项一致。
- 审计完成后已删除 `_dsh_work/audit_dd/`（已确认不存在）。

## 问题分级

- **BLOCKER**：无
- **MAJOR**：无
- **MINOR**：
  1. 群聊既有 keyboard toolbar「完成」在该无头/硬件键盘模拟环境未观察到弹出（代码零改动，执行者已披露）；建议真机/软键盘环境复验其显示，非本轮引入的呈现/环境风险。
  2. 历史翻页/加载更早链路（`handleScrollMetrics`/`requestLoadEarlier`/`prependAnchor`）零改动但未实弹覆盖（执行者已在 DONE 遗留风险第 4 条如实说明）；本轮仅实弹覆盖滚动、回底与媒体定位。
  3. `S23_DONE.md:41` 对 Widget 提示“10 行/合计 19 行”的计数表述略有不精确（实为 1 行拼接 10 条，warning 行总数 19 正确）；不影响构建基线对比结论。

VERDICT: PASS_WITH_RISKS
