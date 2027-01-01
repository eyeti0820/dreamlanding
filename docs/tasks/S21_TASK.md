# S21 任务书:首页卡改造——排班入小卡 + 「日历」大卡接入系统日历/提醒(只读)

> 你是本仓库的执行工程师。前端/UI 设计用 **impeccable skill**(先读 `~/.dsh/skills/impeccable/SKILL.md` 与 `reference/craft-floor.md`)。动手前先读 `docs/tasks/S19_TASK.md`+`S19_AUDIT.md`(流程红线惯例)与 `docs/CHECKLIST.md`。整体风格必须与现有 App 一致(纸纹底/bento 彩卡/白胶囊/ink 文字体系,全部走 DreamTheme 现成色板,禁止引入新颜色常量)。

## 0. 目标(主人已拍板)
A. **小卡换位**:首页"小待办"卡的位置改为**排班卡**——尺寸/颜色/圆角完全沿用现小待办卡壳子(海盐 `bentoSeaSalt`、minHeight 118、圆角 24、半宽),标题只写「排班」(不要"医生"二字)。手动待办功能从首页撤下(详情页删除)。
B. **大卡变日历**:原"医生排班"通栏大卡位置改为「日历」大卡——颜色/圆角沿用现大卡壳子(拿铁 `bentoLatte`、圆角 22、通栏),小字显示今日日程项(日历事件+提醒,最多 2 行,溢出截断),胶囊徽章显示今日总项数(0 项显示"空空的")。
C. **日历详情页**(新):点大卡进入。只读接入 EventKit:
   - **日历事件**:今日 [startOfDay, 明日0点) 全部日历的事件,按开始时间排序,含全天事件;行内显示时间段(HH:mm~HH:mm,全天事件标"全天")、标题、所属日历名(小字/色点)。
   - **提醒事项**:只取**未完成**(`predicateForIncompleteReminders(withDueDateRange: nil, calendars: nil)` 拉全量后本地过滤),分三个子组:①今日到期(dueDateComponents 落在今天)②每日重复(hasRecurrenceRules 且含 .daily 频率,不论到期日)③无日期(无 dueDateComponents 且非每日重复)。同一提醒命中多组只归一组,优先级①>②>③。在系统提醒 App 勾掉完成后,本 App 下轮刷新自动消失。
   - **只读铁律**:全工程不得出现对 EKEventStore 的 save/remove/commit 写调用;详情页无勾选/编辑交互。
D. **同步频率与现状一致**:首页现有慢档 15s 轮询 + 回前台立即刷。日历/提醒是本地读取,挂进同一节奏:HomeView 现有 `runPeriodicJob(tier:.slow, module:.home)` 闭包内追加 `CalendarReader.shared.refresh()`;scenePhase 变 active 时刷;另观察 `NSNotification.Name.EKEventStoreChanged` 触发即时刷新(去抖≥1s)。**SyncScheduler.swift 零 diff**。
E. **hero 展开摘要行**:原「待办」digest 行(HomeView ~L399-406)改为「日程」,icon 用 `calendar`,值=今日事件+提醒总数("N 项日程"/"今日无日程"),数据来自 CalendarReader。

## 1. 红线(违者返工)
1. **零后端**:`server/` 零 diff;`DreamModels.swift` 的 `pendingTodosCount` 字段**保留**(解码兼容,别动模型)。
2. `SignalCollector.swift`(含 fetchTodayCalendarEvents 服务端信号链路)、`SyncScheduler.swift`、`ContentView.swift`、`DreamLandingApp.swift`、`NotificationCoordinator.swift`、`ShiftsView.swift`、Widget 扩展 **全部零 diff**。
3. pbxproj 改动仅限:新增 `Services/CalendarReader.swift`、`Views/CalendarDayView.swift` 两条登记(PBXBuildFile+PBXFileReference+group children+Sources phase 四处齐全,UUID 24位hex不与现有冲突),删除 `TodosView.swift` 的全部四处条目。**其余 pbxproj 内容零 diff**。
4. `Info.plist` 仅新增 `NSRemindersFullAccessUsageDescription`(文案:"用于在日历卡片中只读显示你的提醒事项,不会修改。"),已有 `NSCalendarsFullAccessUsageDescription` 不动。
5. 权限:日历沿用现有授权(不重复弹);提醒 status==.notDetermined 时 `requestFullAccessToReminders()`(iOS17+ API,仓库已用 .fullAccess 风格);拒绝→大卡/详情页显示"提醒未授权"引导态(含跳系统设置按钮 UIApplication.openSettingsURLString),日历事件部分不受影响。
6. 不 git commit;临时构建产物/截图放 `_dsh_work/`,验收截图完成后由派单方统一清理;最终 diff 不得残留任何 seed/调试代码。
7. 删除 `TodosView.swift` 前先通读,把它的配色/卡片样式手法沿用到 CalendarDayView(见 W3)。

## 2. 现状锚点(侦察已核,行号±5)
- HomeView.swift(1317行):`HomeRoute` 枚举 @17(含 .todos/.shifts);首页卡序列 @89 `todoPeriodRow` @91 `shiftsBentoCard`;路由 switch @105 `case .todos: TodosView()`;hero digest「待办」行 @399-406;`todoPeriodRow` @601-661(左=待办小卡 L604-630:VStack spacing10+homeIcon 34+白胶囊徽章 caption2.bold+标题 subheadline.bold+副题 caption2 opacity0.72,padding14,minHeight118,homeCard bentoSeaSalt r24;右=经期卡**不动**);`pendingTodosText` @663;`shiftsBentoCard` @683-739(HStack:homeIcon 38+标题行+副题 caption2+右侧白胶囊今日文案,padding14,homeCard bentoLatte r22);慢档 job @122-127;scenePhase onChange @115。
- 排班数据:`activeSummary?.shiftSummary`(today/tomorrow 的 displayLabel、specialBadgeText、totalCount)——小卡徽章="今日 \(today.displayLabel)"或"暂无",副题="明天 \(tomorrow.displayLabel)"或"点击查看排班",点击仍走 `HomeRoute.shifts`。
- TodosView.swift(267行,将删除):配色=纸底 `DreamTheme.paperBackground` ignoresSafeArea;头部统计卡 `.bentoCard(color: DreamTheme.bentoPink, cornerRadius: 22)`;计数胶囊 `bentoButter`;过滤胶囊 paperBackground+inkBorder 描边;列表行 softSurface/inkPrimary/inkSecondary;分隔线 inkBorder.opacity(0.5)。**CalendarDayView 沿用这套**(首页大卡本身仍是拿铁色,详情页用待办页配色,主人钦点)。
- SignalCollector.swift @781 fetchTodayCalendarEvents:只读今日事件上报服务端——**禁改禁复用其 store**,CalendarReader 自持 EKEventStore。
- Info.plist @39 已有 NSCalendarsFullAccessUsageDescription。
- pbxproj:老式手动登记(无 FileSystemSynchronized);TodosView 条目 @30/@116/@259附近/Sources phase;bundle id=com.potato.dl2027。
- 主题色板:Models/DreamTheme.swift(bentoSeaSalt/bentoLatte/bentoPink/bentoButter/paperBackground/inkPrimary/inkSecondary/inkBorder/softSurface/bentoInkText/terracotta…)。

## 3. 工作包(顺序执行)
- **W1 CalendarReader**(新 Services/CalendarReader.swift):`@MainActor final class CalendarReader: ObservableObject`,单例 shared;`@Published private(set) var events:[DayEvent]`、`reminders:[DayReminder]`(struct 含 id/title/时间/日历名/色值/分组枚举/notes/location);`refresh() async` 并发拉事件+提醒;授权态 published(eventsAuth/remindersAuth);EKEventStoreChanged 观察者(NotificationCenter,去抖);首次 refresh 时按需请求授权;今日无项/未授权语义清晰。**纯只读**。
- **W2 首页改造**(HomeView):按 §0 A/B/E 换卡;`HomeRoute.todos`→`HomeRoute.calendar`,路由 `case .calendar: CalendarDayView()`;删 pendingTodosText;小卡副题/徽章按锚点文案;大卡小字=今日项按时间序拼("09:00 晨会 · 14:00 门诊 · 吃药…"),lineLimit 2;15s job 闭包与 scenePhase active 追加 CalendarReader.shared.refresh()。
- **W3 CalendarDayView**(新 Views/CalendarDayView.swift,impeccable):navigationTitle「日历」;paperBackground 底;顶部 bentoPink 统计卡(今日事件 N/提醒 M,bentoButter 胶囊);「日历事件」组(时间轴行:时间段+标题+日历名小字,全天事件"全天"胶囊);「提醒事项」组三子组(今日到期/每日重复/无日期,子组标题+计数);行样式沿用 TodosView 手法(softSurface 圆角行/ink 文字/inkBorder 分隔);空态文案友好("今天空空的,去晒晒太阳?");未授权态引导;`.task`+`.refreshable` 触发 refresh;只读无勾选。触控目标≥44pt。
- **W4 删旧+登记**:删 TodosView.swift;pbxproj 两增一删(见红线3);Info.plist 加提醒权限文案。
- **W5 构建回归**:模拟器构建 0 error+0 新 warning。模板:`xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=<simctl list devices available 里挑一台 iPhone>' -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`。grep 断言:全工程无 EK save/remove/commit;红线文件 git diff 为空;pbxproj diff 仅预期条目。
- **W6 模拟器实弹验收**(参考坑:无独立 Simulator.app,设备窗口=DeviceHub.app=`/Applications/Xcode.app/Contents/Applications/DeviceHub.app`;`simctl launch` 若报 FBS error 4 改 `xcrun simctl openurl booted "dreamlanding://"` 深链唤醒):
  1. boot 一台 iPhone 模拟器;`xcrun simctl privacy booted grant calendar com.potato.dl2027` 与 `grant reminders com.potato.dl2027`(若 reminders 服务名不支持则记录,靠首启弹窗手动允许)。
  2. **临时 seed**(仅为本步,验完必删):加 `#if DEBUG` 门控代码,env `DL_SEED_CALENDAR=1` 时向模拟器 EK 写入样本——今日事件3条(09:00-09:30 晨会/14:00-16:00 门诊/全天 值班标记)+提醒6条(今日到期2、无日期2、每日重复2,其中1条今日到期先置 isCompleted=true 用于验证"勾掉即消失"过滤)。`SIMCTL_CHILD_DL_SEED_CALENDAR=1 simctl launch` 种入。
  3. 验证:小卡=排班(海盐壳),大卡=日历(拿铁壳,小字今日项),点入详情分组正确,已完成提醒不出现;hero 展开「日程」行计数正确。截图 4-5 张存 `_dsh_work/`(首页/详情页/提醒分组/空态或授权态)。
  4. **删除全部 seed 代码**,重新构建安装(数据留在模拟器 EK 库里,正合验收),复验 UI 仍显示种子数据、无任何调试残留。
- **W7 回写**:docs/tasks/S21_DONE.md(改动清单/diff 统计/构建结果/断言与红线自检/验收描述/已知限制);`_dsh_work/` 留构建日志与截图供派单方与审计复核(后续由派单方清理)。

## 4. 交付物
- 新:Services/CalendarReader.swift、Views/CalendarDayView.swift、docs/tasks/S21_DONE.md
- 改:Views/HomeView.swift、Info.plist、project.pbxproj(仅登记)
- 删:Views/TodosView.swift
- 预计 +450/-300 以内;不 commit。
