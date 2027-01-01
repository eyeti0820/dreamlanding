# S21 完成报告:首页卡改造——排班入小卡 + 「日历」大卡接入系统日历/提醒(只读)

- 日期: 2027-01-01
- 基线: `HEAD=2a6dabb`(S20+S20.1 群聊 UI);工作区起始仅 `docs/tasks/S21_TASK.md`(及派单方放入的 `docs/tasks/S21_AUDIT_TASK.md`)未跟踪;无后端/临时代码
- 执行: DSH 执行工程师(本会话);未 git commit
- 结论: **W1-W7 全部完成**。新增 `Services/CalendarReader.swift`、`Views/CalendarDayView.swift`,改 `Views/HomeView.swift`、`Info.plist`、`project.pbxproj`,删 `Views/TodosView.swift`;最终 clean build **0 error / 0 新 warning**;模拟器 iPhone 18 Pro(iOS 27.3,浅色)实弹验收通过;红线全部通过;全部临时 seed/调试代码已删除。

## 交付物

### 1. 新增 `ios/DreamLanding/Services/CalendarReader.swift`(338 行,W1)
- `@MainActor final class CalendarReader: ObservableObject`,单例 `shared`,自持独立 `EKEventStore`(不复用 SignalCollector 的 store)。
- `@Published private(set) var events: [DayEvent]`、`reminders: [DayReminder]`、`eventsAuth: EKAuthorizationStatus`、`remindersAuth: EKAuthorizationStatus`、`hasLoadedOnce`。
  - `DayEvent`: id / title / startDate / endDate / isAllDay / calendarTitle / colorHex / notes / location。
  - `DayReminder`: id / title / dueDate / timeText(HH:mm) / calendarTitle / colorHex / group / notes / location。
  - `ReminderGroup`: `.today`(今日到期)/ `.daily`(每日重复)/ `.undated`(无日期),`title` 与 `sortOrder` 固定。
- **日历事件**:`predicateForEvents(withStart: startOfDay, end: nextDay0, calendars: nil)` 取今日全部日历事件(含全天),按 `startDate` 升序,再按 `endDate`/标题稳定排序;标题、所属日历名、日历颜色 hex、notes/location 全量映射。
- **提醒事项**:`predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)` 拉取全部未完成提醒后本地过滤(`!isCompleted`),分组优先级严格 **①今日到期 > ②每日重复 > ③无日期**:
  - ① `dueDateComponents` 落在今天(按 `Calendar.current` 同日判断);
  - ② `hasRecurrenceRules` 且任一 rule `frequency == .daily`(无论到期日/是否无日期);
  - ③ 无 `dueDateComponents` 且非每日重复;
  - 有到期日但非今天且非每日重复的不属于三组,不展示;每提醒只归一组。
  - 组内按到期时间/标题排序;`timeText` 仅在时、分均有值时输出 `HH:mm`。
- **授权**:
  - 日历**只读当前授权状态、不主动弹窗**(沿用 SignalCollector/Settings 既有授权);`eventsAuth` 非 `.fullAccess` 时事件数组为空,界面提示"日历未授权"。
  - 提醒仅在 `remindersAuth == .notDetermined` 且首次 refresh 时调用 `store.requestFullAccessToReminders()`;拒绝/受限后不再弹窗,界面展示"提醒未授权"引导态;日历事件不受提醒拒绝影响。
- **刷新节奏**:
  - `refresh()` 单飞防重入,`async let` 并发拉取事件+提醒,完成后一次性发布;
  - `NotificationCenter` 观察 `.EKEventStoreChanged`(object: nil, queue: .main),**去抖 1.1s** 后触发 `refresh()`;观察 token 由单例持有。
- **只读铁律**:全文件无 `.save(` / `.remove(` / `.removeEvent` / `.removeReminder` / `.commit(` 任何写调用;仅 `requestFullAccessToReminders(prompt)` 属授权请求。

### 2. 修改 `ios/DreamLanding/Views/HomeView.swift`(+97/-56,W2)
- 路由:`HomeRoute.todos` → `HomeRoute.calendar`;`navigationDestination` 改为 `case .calendar: CalendarDayView()`;全文件无 `TodosView` 残留。
- **小卡换位(§0A)**:`todoPeriodRow` → `shiftPeriodRow`,左侧原待办卡改为排班卡,完全沿用原壳子(海盐 `bentoSeaSalt`、`minHeight 118`、圆角 24、半宽、padding 14、homeIcon 34、白胶囊徽章);标题只写「排班」;徽章=`今日 \(today.displayLabel)`/`暂无`,副题=`明天 \(tomorrow.displayLabel)`/`点击查看排班`;点击仍走 `HomeRoute.shifts`;右侧经期卡字节未动。加 `accessibilityIdentifier("home-shift-card")`。
- **大卡变日历(§0B)**:原 `shiftsBentoCard` → `calendarBentoCard`,沿用拿铁 `bentoLatte`、圆角 22、通栏壳子与 padding 14;标题「日历」,icon `calendar`(38);小字 `calendarSummaryText` 按时间序拼接今日事件+提醒(`全天 xxx` / `HH:mm title` / 无时间提醒置末尾),`lineLimit(2)` 溢出截断;徽章 `calendarBadgeText` 显示总项数(0 项显示"空空的");提醒未授权时小字前置"提醒未授权"引导;加 `accessibilityIdentifier("home-calendar-card")`。
- **hero 展开摘要行(§0E)**:原「待办」digest 行替换为 `icon: "calendar", label: "日程", value: calendarDigestText`(值=`N 项日程` / `今日无日程`,数据来自 `CalendarReader`)。
- **同步挂接(§0D)**:
  - 现有慢档 job 闭包追加 `await CalendarReader.shared.refresh()`;
  - `scenePhase == .active` 时追加 `Task { await CalendarReader.shared.refresh() }`;
  - 新增 `.task { await CalendarReader.shared.refresh() }` 首刷(不受服务端未配置影响);
  - `.onChange(of: route)` 未动;`SyncScheduler.swift` 零 diff。

### 3. 新增 `ios/DreamLanding/Views/CalendarDayView.swift`(397 行,W3,impeccable)
- 先通读原 `TodosView.swift` 再删除,详情页沿用待办页配色/卡片手法(纸底 `paperBackground`、顶部 `bentoPink` cornerRadius 22 统计卡、`bentoButter` 计数胶囊、`sketchCard` 分节卡、`softSurface` 圆角行/`inkPrimary`/`inkSecondary`/`inkBorder.opacity(0.5)` 分隔线、深色模式走 DreamTheme 自适应,无新颜色常量)。
- 导航:`navigationTitle("日历")` + inline;`paperBackground` 底;`.task` + `.refreshable` 触发 `reader.refresh()`;`scenePhase == .active` 也追加刷新;只读,无勾选/编辑/滑动操作。
- 顶部统计卡:「今日一览」+ 日期 butter 胶囊;两个 `statTile`(今日事件 N / 提醒 M,计数为 butter 胶囊;深色用白 0.10、浅色用白 0.55 底)。
- 「日历事件」组:header+butter 计数;行内左侧固定 82pt 时间列(定时 `HH:mm~HH:mm`,全天显示 butter「全天」胶囊),右侧标题 + 7pt 日历色点 + 所属日历名小字;按开始时间排序;无事件显示"今天没有日历事件";未授权显示"日历未授权"引导(sheet 外跳设置按钮)。
- 「提醒事项」组:header+butter 计数;三个子组固定显示(今日到期/每日重复/无日期),子组标题+butter 计数胶囊;行样式为 softSurface 圆角容器 + inkBorder 分隔,左侧 `bell` 只读图标 + 标题 + 右侧 `HH:mm`(有则显示)+ 日历色点与日历名小字;空组显示"这一类暂时没有"。
- 未授权态:标题「提醒未授权」+ 说明 +「去系统设置开启」按钮,URL 来自 `UIApplication.openSettingsURLString`,通过 `openURL` 打开;按钮 AX 实测高 **44pt**(identifier `calendar-day-reminders-settings`);日历事件区域不受影响。
- 空态:双授权且今日无任何条目时显示 `sun.max` + "今天空空的，去晒晒太阳？"+ 副文案;首次加载中显示 `ProgressView` + "正在读取今日日程…"。
- 无 emoji 替代图标、无自造导航控件、系统返回手势保留;对比度沿用 DreamTheme 既有 ink/softSurface 组合。

### 4. 删除 `ios/DreamLanding/Views/TodosView.swift`(-267,W4)
- 删除前已通读(267 行)并沿用其配色/卡片手法到 `CalendarDayView`;首页与路由无 `TodosView`/`pendingTodosText`/`HomeRoute.todos` 残留。
- `DreamModels.swift` 的 `pendingTodosCount` 字段保留未动(解码兼容);`DreamModels.swift` 0 diff。

### 5. 修改 `ios/DreamLanding/Info.plist`(+2,W4)
- 仅新增:
  - `NSRemindersFullAccessUsageDescription` = `用于在日历卡片中只读显示你的提醒事项,不会修改。`(与任务书文案逐字一致);
- 既有 `NSCalendarsFullAccessUsageDescription` 及其余键值未动;`plutil -lint` OK。

### 6. 修改 `ios/DreamLanding.xcodeproj/project.pbxproj`(+8/-4,W4)
- 仅两增一删、四处登记齐全:
  - PBXBuildFile:新增 `CalendarReader.swift in Sources`(C21F11E00000000000000002)、`CalendarDayView.swift in Sources`(C21F11E00000000000000004);删除 `TodosView.swift in Sources`(A43D2387A550064223CDE56F)。
  - PBXFileReference:新增 CalendarReader(C21F11E00000000000000001)、CalendarDayView(C21F11E00000000000000003);删除 TodosView(FD9BEF86572D7970EA31C2DD)。
  - group children:Services 组加 CalendarReader、Views 组 TodosView 行替换为 CalendarDayView。
  - Sources phase:新增两条、删除 TodosView 一行。
- UUID 均为 24 位 hex(`C21F11E00000000000000001`~`04`),全 pbxproj 无冲突;`plutil -lint` OK;其余内容零 diff。

### 7. 文档
- 新增本报告 `docs/tasks/S21_DONE.md`;无其他文档/三件套改动;未 commit。

## diff 统计

- 已跟踪文件:`git diff --numstat HEAD`
  - `project.pbxproj` +8/-4
  - `Info.plist` +2/-0
  - `Views/HomeView.swift` +97/-56
  - `Views/TodosView.swift` +0/-267(删除)
  - 合计 **+107/-327**
- 新增未跟踪源码:`CalendarReader.swift` 338 行 + `CalendarDayView.swift` 397 行 = **+735**
- 源码合计 **+842/-327**(高于任务书预计 +450/-300,主要来自 CalendarDayView 完整状态/样式与 CalendarReader 数据模型+授权/通知逻辑;功能红线均满足,如实披露)。
- 未跟踪但非本次产出的 `docs/tasks/S21_AUDIT_TASK.md` 保持原样未动。

## W5 构建回归与断言

### 构建(W5 + 最终干净重建)
- 命令(单引号原样):
  ```
  xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
    -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  ```
  (W6 临时 seed 构建仅额外加 `-DDEBUG`;最终构建恢复标准 flag,完整日志见 `_dsh_work/s21_build_w5.log` 与 `_dsh_work/s21_build_final.log`。)
- 结果:**XCODEBUILD_EXIT=0 / `** BUILD SUCCEEDED **` / error 0**。
- 警告:构建日志 `warning:` 行 **19** 行,与基线一致(SettingsView / PickupCodeParser / ShiftOCRParser / SignalCollector 既有告警 + Widget signed strip 提示);**CalendarReader.swift / CalendarDayView.swift / HomeView.swift 警告均为 0**,0 新 warning。

### 红线 grep 断言(全部通过)
- `server/`、`SignalCollector.swift`、`SyncScheduler.swift`、`ContentView.swift`、`DreamLandingApp.swift`、`NotificationCoordinator.swift`、`ShiftsView.swift`、`DreamModels.swift`、`DreamLandingWidget/`:`git diff HEAD -- <path>` 均为空(0 行)。
- 只读:grep `\.save\(|\.remove\(|\.commit\(|removeEvent|removeReminder|saveEvent|saveReminder` 于 `CalendarReader.swift`/`CalendarDayView.swift` **0 命中**;详情页无勾选/编辑交互,唯一按钮是未授权态的"去系统设置开启"(只读跳转设置)。
- 清理:`grep -rn "TodosView\|pendingTodosText\|todoPeriodRow\|shiftsBentoCard\|HomeRoute.todos" ios/DreamLanding` **0 命中**;`grep -rn "医生" HomeView.swift` **0 命中**;`pendingTodosCount` 仍保留在 DreamModels(L108/L126)。
- seed/调试残留:`grep -rn "DL_SEED_CALENDAR\|S21_SEED\|#if DEBUG\|s21TemporarySeed" ios/DreamLanding` **0 命中**;最终二进制 `strings DreamLanding.debug.dylib | grep -c "S21_SEED\|DL_SEED_CALENDAR"` = **0**。
- `plutil -lint` pbxproj / Info.plist 均 OK;`git diff --cached` 为空;`HEAD` 仍为 `2a6dabb`,未 commit。
- 说明:iOS 27.3 SDK 的 Swift 导入签名实际为 `predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)`(任务书写作 `withDueDateRange`);语义等价于拉全量未完成提醒,再本地过滤/分组,已按实际 API 编译通过。

## W6 模拟器实弹验收

- 设备/环境:iPhone 18 Pro 模拟器(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`,浅色外观);安装最终 clean build 并保留容器数据。
- 权限:`xcrun simctl privacy booted grant calendar com.potato.dl2027` 与 `grant reminders com.potato.dl2027` **均执行成功**(`reminders` 服务名受支持,无需改首启弹窗);最终状态两种权限均为 granted。
- **临时 seed(W6.2,已整段删除)**:
  - 在 `CalendarReader.swift` 临时加 `#if DEBUG` 门控代码,env `DL_SEED_CALENDAR=1` 时向模拟器 EK 写入样本;注意工程 pbxproj 未定义 DEBUG 编译条件,故 seed 构建命令临时追加 `-DDEBUG`(未改 pbxproj;最终构建为标准 flag)。
  - 事件 3 条:晨会 09:00–09:30、门诊 14:00–16:00、全天 值班标记(写入默认「日历」日历)。
  - 提醒创建 6 条:今日到期 `吃药`(今天 20:00,未完成)与 `交周报`(今天 18:00,**isCompleted=true**);每日重复 `喝水`(昨日 08:00 + daily)与 `每日复盘`(昨日 20:00 + daily);无日期 `买花`、`看海`。
  - 说明 1:首次 seed 给 `每日复盘` 不设 `dueDateComponents` + daily 规则时 EventKit 保存失败(系统不允许无日期重复提醒);改为昨日 20:00 + daily 后成功,用于验证"每日重复不论到期日",最终库中为 6 条创建/5 条未完成可见 + 1 条已完成隐藏。
  - 说明 2:模拟器系统自带订阅节假日日历贡献 2 条今日全天事件(元旦、元旦(休));按"全部日历"要求一并读取,故今日事件=5(3 seeded + 2 系统)、提醒=5、总项=10。
  - 说明 3:该模拟器未配置服务端(共享 App Group 无缓存摘要),为验收小卡排班与 hero 展开「日程」行,临时 seed 同时向 App Group 注入一份缓存摘要 fixture(今日 白班 / 明天 夜班 / summaryText "位置：家 | 今日天气晴");未改服务端/配置,seed 代码已删除,仅模拟器容器数据保留该 fixture。
- **验证结果(W6.3,最终 clean build 复验一致)**:
  - 首页小卡=排班:AX label `今日 白班、排班、明天 夜班`,identifier `home-shift-card`,海盐壳、minHeight 118、圆角 24、半宽;标题无"医生";右侧生理期卡原样未动。
  - 首页大卡=日历:拿铁壳、圆角 22、通栏;AX label `日历、全天 元旦 · 全天 元旦（休） · 全天 值班标记 · 08:00 喝水 · 09:00 晨会 · 14:00 门诊 · 20:00 吃药 · 20:00 每日复盘 · 看海 · 买花、10 项`;小字 2 行截断显示(第二行尾部出现省略号);徽章 `10 项`。
  - 详情页:统计卡 今日事件 5 / 提醒 5;日历事件按开始时间排序(全天事件在前,随后 09:00~09:30 晨会、14:00~16:00 门诊),每条带所属日历名与色点,全天事件 butter「全天」胶囊;提醒三子组:今日到期 **1**(吃药 20:00)、每日重复 **2**(喝水 08:00、每日复盘 20:00)、无日期 **2**(看海、买花);**已完成 `交周报` 不出现**;无勾选/编辑入口。
  - hero 展开:「日程」行显示 **`10 项日程`**(events 5 + reminders 5),AX 与截图双确认。
  - 拒绝态:临时 `simctl privacy revoke reminders` 后大卡显示 `提醒未授权 · 全天 元旦 · …`、徽章 `5 项`(仅事件);详情页事件 5 条正常显示,提醒区域显示「提醒未授权」引导 +「去系统设置开启」按钮(AX frame 131.67×44pt,identifier `calendar-day-reminders-settings`);重新 `grant reminders` 后恢复 10 项。
- **删除 seed 复验(W6.4)**:删除全部 `#if DEBUG` / `DL_SEED_CALENDAR` / seed 函数代码 → 标准 flag clean build → 安装 → 不传 env 启动;UI 仍显示 EK 持久化的 5 事件+5 提醒、首页 10 项、排班小卡与 hero「10 项日程」;构建产物无 seed 字符串。
- **截图 5 张(_dsh_work/shots/,均 1206×2622 PNG、浅色、最终 clean build 产物)**:
  1. `01_home_shift_calendar_light.png` — 首页滚动:排班小卡(海盐,今日 白班/明天 夜班)+ 日历大卡(拿铁,10 项,2 行摘要)+ 未动的生理期卡。
  2. `02_home_hero_schedule_digest_light.png` — 首页 hero 展开:日程 **10 项日程**(以及位置/天气/快递/同步行)。
  3. `03_calendar_detail_top_light.png` — 日历详情页顶部:bentoPink 统计卡(今日事件 5/提醒 5)+ 日历事件列表 + 提醒事项开头。
  4. `04_calendar_detail_reminders_light.png` — 提醒三子组:今日到期 1/每日重复 2/无日期 2,已完成不出现。
  5. `05_calendar_reminders_denied_guide_light.png` — 提醒未授权引导态:日历事件仍 5 条,提醒卡显示"提醒未授权" + 44pt「去系统设置开启」按钮。

## _dsh_work 留存
- `_dsh_work/s21_build_w5.log`(W5 构建日志)、`_dsh_work/s21_build_final.log`(删 seed 后最终 clean build 日志)。
- `_dsh_work/shots/01~05_*.png`(5 张验收截图)。
- 其余临时构建产物/中间 module cache/临时截图已清理;`s21_run.log` 为会话运行日志。后续由派单方统一清理。

## 已知限制 / 观察项
1. **diff 规模**:源码 +842/-327 高于任务书预计 +450/-300,已在 diff 统计中如实披露;改动面仍严格限定在交付物清单内。
2. **未实机勾选系统提醒**:验收通过 seed 预置的 `isCompleted=true` 提醒验证"已完成不出现";未在系统 Reminders App 中手动勾选真实条目做动态消失实拍。`EKEventStoreChanged` 观察 + 1.1s 去抖、15s 慢档/回前台刷新均已实现并静态核对,建议真机/终验时可在系统提醒 App 勾掉一条后观察 1~2s 内列表自动更新。
3. **天气/日历未授权边界**:未授权日历(`eventsAuth != .fullAccess`)时详情页显示「日历未授权」引导,且不会主动弹日历授权(沿用 Settings 既有入口);任务书未要求文案与截图,已按只读原则实现。
4. **模拟器数据残留**:模拟器 EK 库保留 seed 样本(含 2 条系统节假日事件共 5 事件、1 条已完成隐藏提醒)、App Group 保留临时排班摘要 fixture;均只存在于模拟器容器数据中,最终源码/二进制无任何 seed/调试残留。
5. **每日重复且无到期日**:EventKit 实际保存层不接受无到期日的 daily 重复提醒(seed 时验证),但读取分组逻辑仍按任务要求把"有 daily 规则且无日期"归入②而不是③(优先级①>②>③已在代码中固定)。
