# S21 独立审计任务书

> 你是独立审计员,与执行者不是同一人,**只读代码+构建验证,除本审计报告外禁止修改任何仓库文件**(临时构建产物放 _dsh_work/audit_dd/)。不 git commit。

先读 docs/tasks/S21_TASK.md(需求与红线)与 docs/tasks/S21_DONE.md(执行者自述),再逐项核:

## 审计清单
1. **红线核查**:`git status --short` + `git diff --stat HEAD`,确认改动面=任务书交付物清单(HomeView/Info.plist/pbxproj/新增两文件/删TodosView/DONE文档);`server/`、SignalCollector.swift、SyncScheduler.swift、ContentView.swift、DreamLandingApp.swift、NotificationCoordinator.swift、ShiftsView.swift、DreamModels.swift、Widget 目录逐一 `git diff HEAD -- <path>` 必须为空。
2. **只读铁律**:grep 全 ios/ 无 `\.save\(|\.remove\(|\.commit` 作用于 EKEventStore 的调用(CalendarReader/CalendarDayView 重点);详情页无写交互。
3. **需求符合**:①小卡=排班,海盐壳/118/圆角24/半宽,无"医生"字样,点击仍进 ShiftsView;②大卡=「日历」拿铁壳圆角22,小字今日项 lineLimit≤2,徽章计数;③详情页沿用 TodosView 配色(paperBackground/bentoPink/bentoButter),事件+提醒分组,提醒三子组(今日到期/每日重复/无日期)归类优先级正确、已完成不出现;④hero digest「日程」行;⑤手动待办从首页/路由/文件全撤净(grep TodosView/pendingTodosText 无残留引用,DreamModels.pendingTodosCount 保留)。
4. **同步节奏**:CalendarReader.refresh 挂进 HomeView 现有慢档15s job+scenePhase active+EKEventStoreChanged(去抖);SyncScheduler 零 diff;无新建独立 Timer 绕过调度器。
5. **权限**:Info.plist 仅新增 NSRemindersFullAccessUsageDescription;提醒未授权有引导态且不拖垮日历事件显示;日历不重复弹授权。
6. **pbxproj**:两增一删条目齐全(PBXBuildFile/PBXFileReference/group/Sources 四处),UUID 无冲突,无其他 diff;`plutil -lint ios/DreamLanding.xcodeproj/project.pbxproj`。
7. **seed/调试残留**:grep `DL_SEED_CALENDAR|SEED|#if DEBUG` 新增代码,最终 diff 必须零 seed 残留。
8. **构建**:独立 derivedDataPath 重构建:`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=<available iPhone>' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`,0 error;warning 与基线对比无新增。
9. **DONE 文档如实**:自述与 diff 一致,无夸大/漏报。

## 交付
写 docs/tasks/S21_AUDIT.md:逐项结论(✅/❌+证据行号)、发现问题分级(BLOCKER/MAJOR/MINOR)、末尾单独一行总裁决:`VERDICT: PASS` 或 `VERDICT: PASS_WITH_RISKS` 或 `VERDICT: FAIL`(有 BLOCKER 即 FAIL)。
