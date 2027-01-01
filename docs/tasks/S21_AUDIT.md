# S21 独立审计报告

- 审计对象:`docs/tasks/S21_TASK.md` 要求的交付物(基线 `HEAD=2a6dabb`,工作区未 commit)
- 审计方式:只读代码 + 独立重构建(产物落 `_dsh_work/audit_dd/`) + 截图/日志复核;未修改任何仓库文件(除本报告),未 commit
- 构建环境:iPhone 18 Pro 模拟器(iOS 27.3),`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`
- 审计构建结果:`XCODEBUILD_EXIT=0` / `** BUILD SUCCEEDED **` / `error:` 0 行 / `warning:` 19 行(详见 `_dsh_work/audit_dd/build.log`)

## 逐项结论

### 1. 红线核查 — ✅

- `git status --short`:仅 `M ios/DreamLanding.xcodeproj/project.pbxproj`、`M ios/DreamLanding/Info.plist`、`M ios/DreamLanding/Views/HomeView.swift`、`D ios/DreamLanding/Views/TodosView.swift`、未跟踪新增 `ios/DreamLanding/Services/CalendarReader.swift`、`ios/DreamLanding/Views/CalendarDayView.swift`、`docs/tasks/S21_DONE.md`(以及派单方放入的 `S21_TASK.md`/`S21_AUDIT_TASK.md`);无其他改动面。
- `git diff --stat HEAD`:`project.pbxproj` +8/-4、`Info.plist` +2/-0、`HomeView.swift` +97/-56、`TodosView.swift` +0/-267,合计 4 文件 +107/-327,与 DONE 第 73-81 行一致。
- 禁改路径 `git diff HEAD -- <path>` 逐项均为 0 行:`server/`、`ios/DreamLanding/Services/SignalCollector.swift`、`ios/DreamLanding/Services/SyncScheduler.swift`、`ios/DreamLanding/ContentView.swift`、`ios/DreamLanding/DreamLandingApp.swift`、`ios/DreamLanding/Services/NotificationCoordinator.swift`、`ios/DreamLanding/Views/ShiftsView.swift`、`ios/DreamLanding/Models/DreamModels.swift`、`ios/DreamLandingWidget/`。
- `DreamModels.swift` 的 `pendingTodosCount` 保留(`DreamModels.swift:108,126`)且该文件 0 diff。
- `HEAD` 仍为 `2a6dabb`,`git diff --cached` 为空,无 commit。

### 2. 只读铁律 — ✅

- `CalendarReader.swift` / `CalendarDayView.swift` 中 `.save(` / `.remove(` / `.commit(` / `removeEvent` / `removeReminder` / `saveEvent` / `saveReminder` 均为 **0 命中**。
- `CalendarReader` 对 EventKit 的调用仅:授权状态读取(`CalendarReader.swift:78-79,125,137,146`)、`requestFullAccessToReminders()`(142)、`predicateForEvents`/`events(matching:)`(171-172)、`predicateForIncompleteReminders`/`fetchReminders`(206-211)。
- `CalendarDayView` 唯一交互按钮是未授权态的「去系统设置开启」(`CalendarDayView.swift:340-357`),仅打开 `UIApplication.openSettingsURLString`(`365-368`);无勾选/编辑/删除入口。
- 全 `ios/` grep 到的 `.save(` 仅 `SignalCollector.swift:777` 的 `healthStore.save`(HealthKit,既有且该文件 0 diff)与忽略文件 `SignalCollector.swift.bak_1227_notif:688`(同为 HealthKit;其 EK 调用仅 693-694 行读取);不存在 EKEventStore 写调用。

### 3. 需求符合 — ✅

① 小卡=排班:`HomeView.swift:607-668`,`NavigationLink(value: HomeRoute.shifts)`(610),标题「排班」(623),海盐 `bentoSeaSalt` + 圆角 24(634),`minHeight: 118`(632),半宽 HStack(608);徽章「今日 \(today.displayLabel)」/「暂无」(670-675),副题「明天 \(tomorrow.displayLabel)」/「点击查看排班」(677-682);`grep 医生 HomeView.swift` 0 命中;右侧生理期卡未动(639-666 未在 diff 中)。
② 大卡=日历:`HomeView.swift:749-780`,`bentoLatte` + 圆角 22(776),通栏,标题「日历」(754),`lineLimit(2)`(760),摘要 `calendarSummaryText` 按时间序拼事件+提醒(710-742),徽章总数/「空空的」(704-707),点击走 `HomeRoute.calendar`(750;路由 `HomeView.swift:18`、`106`)。
③ 详情页:`CalendarDayView.swift` 纸底 `paperBackground`(33)、顶部 `bentoPink` 圆角 22 统计卡(47-69,`68`)、`bentoButter` 计数/日期胶囊(59,88,171,234,300)、`softSurface` 行容器(154,254,361);「日历事件」组(132-195)含时间段/全天胶囊(166,174)、标题、日历色点+日历名(189,306-316),事件按 `startDate` 排序(`CalendarReader.swift:173-179`);「提醒事项」组(199-286)三子组 `ReminderGroup.allCases`(212-214)标题「今日到期/每日重复/无日期」(`CalendarReader.swift:14-20`);只取未完成:`predicateForIncompleteReminders`(`CalendarReader.swift:206`)+ `!isCompleted` 过滤(216);分组优先级 dueToday → daily → undated(`CalendarReader.swift:216-230`),每日判断含 `.daily`(286-289),同条只归一组;已完成项不出现(截图 `04` 中「交周报」未出现)。
④ hero digest「日程」:`HomeView.swift:407-411`,值 `calendarDigestText`(699-702)输出「N 项日程」/「今日无日程」。
⑤ 手动待办撤净:`TodosView.swift` 已删除(git `D`,diff +0/-267);`ios/DreamLanding` 内 `TodosView`/`pendingTodosText` 0 命中;`HomeRoute.todos` 无命中;`DreamModels.pendingTodosCount` 保留(108/126)。注:`ios/gen_pbxproj.py` 仍有 2 处 TodosView 引用(见 MINOR-1),不影响 App 编译/运行。

### 4. 同步节奏 — ✅

- `HomeView` 慢档 job 闭包内追加 `await CalendarReader.shared.refresh()`(`HomeView.swift:129-135`,133);`scenePhase == .active` 时刷新(116-121,119);新增 `.task` 首刷(126-128)。
- `SyncScheduler.swift` 0 diff,慢档 15s 常量见 `SyncScheduler.swift:18`;未新建 Timer(`CalendarReader`/`CalendarDayView`/`HomeView` grep `Timer` 0 命中)。
- `CalendarReader` 观察 `.EKEventStoreChanged`(object: nil, queue: .main,`CalendarReader.swift:80-88`),去抖 1.1s(`150-161`,154 行 `1_100_000_000` ns)后 `refresh()`;`CalendarDayView` 另有 `.task`/`.refreshable`/scenePhase 刷新(36-42)。

### 5. 权限 — ✅

- `Info.plist` 仅新增 `NSRemindersFullAccessUsageDescription`(`Info.plist:41-42`,文案与任务书逐字一致);既有 `NSCalendarsFullAccessUsageDescription`(`39-40`)未动;diff 仅 +2 行。
- 日历不主动弹授权:`CalendarReader` 只读 `authorizationStatus(for: .event)`(78,125),无 `requestFullAccessToEvents`;全仓该调用仅既有 `SignalCollector.swift:155`(0 diff)。
- 提醒仅在 `status == .notDetermined` 且未请求过时调用 `store.requestFullAccessToReminders()`(`CalendarReader.swift:136-147`,142;防重复 72,139-140),拒绝后不再弹。
- 未授权态:大卡摘要前置「提醒未授权」(`HomeView.swift:737-740`);详情页「提醒未授权」引导(`CalendarDayView.swift:202-207`)+ 设置按钮(340-357,`openURL` 366-367,`minHeight: 44` 于 351);日历事件区独立渲染不受影响(25-26,132-160;截图 `05` 实证:提醒 0 时事件仍显示 5 条);日历未授权另有引导(135-140)。

### 6. pbxproj — ✅

- diff 仅 3 个 hunk:PBXBuildFile 新增 `CalendarReader.swift in Sources`(`project.pbxproj:30`)、`CalendarDayView.swift in Sources`(31);PBXFileReference 新增两条(117-118);Services group 新增 CalendarReader(248);Views group 以 CalendarDayView 替换 TodosView(264);Sources phase 新增两条、删除 TodosView(408-409)。两增一删四处登记齐全。
- UUID 为 24 位 hex(`C21F11E00000000000000001`~`04`),在文件内出现次数分别 3/2/3/2(定义+引用+group / 定义+Sources),无冲突;被删的 `A43D2387A550064223CDE56F`、`FD9BEF86572D7970EA31C2DD` 残留 0 处。
- `plutil -lint ios/DreamLanding.xcodeproj/project.pbxproj` → `OK`(Info.plist 亦 OK);其余 pbxproj 内容 0 diff。

### 7. seed/调试残留 — ✅

- 新增/改动文件(`CalendarReader.swift`、`CalendarDayView.swift`、`HomeView.swift`)grep `DL_SEED_CALENDAR|S21_SEED|SEED|#if DEBUG|s21TemporarySeed` 0 命中;`print(`/`debugPrint`/`NSLog`/`assert(` 0 命中。
- 全 `ios/DreamLanding` grep `#if DEBUG` 0 命中;不区分大小写 `seed` 仅命中既有且未改的随机纹理代码(`DreamTheme.swift`、`MeetView.swift`、`GroupChatView.swift`、`ChatService.swift`、`GroupChatService.swift`、`NotificationCoordinator.swift` 等),与 S21 无关。
- 独立构建产物 `strings` 检查:`DreamLanding.debug.dylib`、`DreamLanding` 主二进制中 `DL_SEED_CALENDAR|S21_SEED` 命中 0。

### 8. 构建 — ✅

- 独立 `derivedDataPath _dsh_work/audit_dd`,构建 0 error、`BUILD SUCCEEDED`(日志 `_dsh_work/audit_dd/build.log`)。
- warning 19 行,与执行者最终日志 `_dsh_work/s21_build_final.log` 的 19 行警告集合逐条一致(仅签名 strip 提示中的 derivedData 路径不同);全部位于未改动文件:`SettingsView.swift:867`、`PickupCodeParser.swift:3/58`、`ShiftOCRParser.swift:3/164`、`SignalCollector.swift:556/784` 及 Widget 签名 strip 提示;`CalendarReader.swift`/`CalendarDayView.swift`/`HomeView.swift` 警告 0 行 → 无新增 warning。

### 9. DONE 文档如实性 — ✅

- 行数/统计核对一致:`CalendarReader.swift` 338 行、`CalendarDayView.swift` 397 行;`git diff --numstat HEAD` 与 DONE 第 73-81 行(pbxproj 8/4、Info.plist 2/0、HomeView 97/56、TodosView 0/267,源码 +842/-327)完全吻合。
- 构建/断言/日志/截图声明可复核:两份构建日志存在且均 0 error/19 warning;5 张截图存在且均为 1206×2622(`_dsh_work/shots/01~05_*.png`);抽查 01/02/04/05:小卡「排班/今日 白班/明天 夜班」、大卡「日历/10 项/2 行截断」、hero「日程 10 项日程」、详情统计 5/5、提醒 1/2/2 三子组且「交周报」不出现、未授权引导与 44pt 按钮,均与 DONE 第 116-128 行一致。
- DONE 第 103 行关于 iOS 27.3 SDK `predicateForIncompleteReminders(withDueDateStarting:ending:calendars:)` 实际签名的说明属实(代码 206 行按该签名编译通过),与任务书 `withDueDateRange` 写法差异已如实披露。
- 已知限制披露诚实(动态勾选提醒未实机验证、模拟器数据残留、日历未授权路径),未发现夸大或漏报。

## 发现问题与风险

- **MINOR-1(非运行时残留)**:`ios/gen_pbxproj.py:31` 与 `:269` 仍登记已删除的 `TodosView.swift`,且未包含新增的 `CalendarReader.swift`/`CalendarDayView.swift`。该脚本为既有追踪文件、不参与构建(历史文档 `docs/tasks/S2_TASK.md:33`、`docs/tasks/S3_TASK.md:33`、`progress.md:70` 已明确其落后且「勿跑」);若误运行会生成缺新文件/含已删文件的 pbxproj。不影响当前工程与本次交付,建议后续单独清理或同步,不构成本次返工项。
- **风险 R-1(已披露的验证缺口)**:「系统提醒 App 勾掉完成后本 App 下轮自动消失」仅静态验证(未完成谓词 `CalendarReader.swift:206`、`!isCompleted` 过滤 216、`EKEventStoreChanged` 观察 80-88、慢档 15s `HomeView.swift:133`)+ seed 预置 `isCompleted=true` 的过滤验证,未在系统提醒 App 实机动态勾选复验;DONE 第 137 行已如实披露。代码路径满足需求,残留风险为真机行为待终验。
- **解释边界(非缺陷)**:提醒未授权时大卡仅显示「提醒未授权」文案并可通过整卡点击进入详情页获取「去系统设置开启」按钮(`HomeView.swift:737-740`、`CalendarDayView.swift:202-207,340-357`),符合「大卡/详情页显示引导态」的整体意图,记录供复核。

## 审计产物

- 构建日志与警告对比:`_dsh_work/audit_dd/build.log`、`_dsh_work/audit_dd/warn_audit.txt`、`_dsh_work/audit_dd/warn_final.txt`
- 本报告:`docs/tasks/S21_AUDIT.md`

VERDICT: PASS_WITH_RISKS
