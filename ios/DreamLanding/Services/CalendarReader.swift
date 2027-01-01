import Foundation
import Combine
import EventKit
import UIKit

/// 提醒事项在「日历」详情页中的三个只读子组(优先级: 今日到期 > 每日重复 > 无日期)
enum ReminderGroup: String, CaseIterable, Identifiable {
    case today
    case daily
    case undated

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return "今日到期"
        case .daily: return "每日重复"
        case .undated: return "无日期"
        }
    }

    fileprivate var sortOrder: Int {
        switch self {
        case .today: return 0
        case .daily: return 1
        case .undated: return 2
        }
    }
}

/// 今日日历事件的只读快照
struct DayEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendarTitle: String
    let colorHex: String?
    let notes: String?
    let location: String?
}

/// 未完成提醒事项的只读快照
struct DayReminder: Identifiable, Equatable {
    let id: String
    let title: String
    let dueDate: Date?
    let timeText: String?
    let calendarTitle: String
    let colorHex: String?
    let group: ReminderGroup
    let notes: String?
    let location: String?
}

/// 内置 2027 年官方节假日/调休数据（路线 B：启动时解码一次为 Set<Date>，不联网、不读系统节假日日历）。
/// 来源：国务院办公厅 国办发明电〔2026〕10号
/// https://www.gov.cn/gongbao/2026/issue_13106/202611/content_7086651.html
/// 维护：每年国务院办公厅发布次年放假安排后更新一次本内嵌 JSON（year/holidays/workdays），并核对调休上班日；
/// 未覆盖年份无数据命中，isRestDay 自动回退纯周末规则。
private enum CalendarHolidayData {
    private struct HolidayFile: Decodable {
        let year: Int
        let source: String
        let holidays: [HolidayEntry]
        let workdays: [WorkdayEntry]
    }

    private struct HolidayEntry: Decodable {
        let date: String
        let name: String
    }

    private struct WorkdayEntry: Decodable {
        let date: String
    }

    private struct DecodedSets {
        let holidays: Set<Date>
        let workdays: Set<Date>
    }

    private static let json = """
    {
     "year": 2027,
     "source": "国办发明电〔2026〕10号 https://www.gov.cn/gongbao/2026/issue_13106/202611/content_7086651.html",
     "holidays": [
      { "date": "2027-01-01", "name": "元旦" },
      { "date": "2027-01-02", "name": "元旦" },
      { "date": "2027-01-03", "name": "元旦" },
      { "date": "2027-02-05", "name": "春节" },
      { "date": "2027-02-06", "name": "春节" },
      { "date": "2027-02-07", "name": "春节" },
      { "date": "2027-02-08", "name": "春节" },
      { "date": "2027-02-09", "name": "春节" },
      { "date": "2027-02-10", "name": "春节" },
      { "date": "2027-02-11", "name": "春节" },
      { "date": "2027-02-12", "name": "春节" },
      { "date": "2027-02-13", "name": "春节" },
      { "date": "2027-04-03", "name": "清明节" },
      { "date": "2027-04-04", "name": "清明节" },
      { "date": "2027-04-05", "name": "清明节" },
      { "date": "2027-05-01", "name": "劳动节" },
      { "date": "2027-05-02", "name": "劳动节" },
      { "date": "2027-05-03", "name": "劳动节" },
      { "date": "2027-05-04", "name": "劳动节" },
      { "date": "2027-05-05", "name": "劳动节" },
      { "date": "2027-06-09", "name": "端午节" },
      { "date": "2027-09-15", "name": "中秋节" },
      { "date": "2027-10-01", "name": "国庆节" },
      { "date": "2027-10-02", "name": "国庆节" },
      { "date": "2027-10-03", "name": "国庆节" },
      { "date": "2027-10-04", "name": "国庆节" },
      { "date": "2027-10-05", "name": "国庆节" },
      { "date": "2027-10-06", "name": "国庆节" },
      { "date": "2027-10-07", "name": "国庆节" }
     ],
     "workdays": [
      { "date": "2027-01-31" },
      { "date": "2027-02-14" },
      { "date": "2027-05-08" },
      { "date": "2027-09-26" },
      { "date": "2027-10-09" }
     ]
    }
    """

    /// 首次访问时解码一次，生成 startOfDay 归一的日期集合
    private static let decoded: DecodedSets = decode()

    static var holidays: Set<Date> { decoded.holidays }
    static var workdays: Set<Date> { decoded.workdays }

    private static func decode() -> DecodedSets {
        guard let data = json.data(using: .utf8),
              let file = try? JSONDecoder().decode(HolidayFile.self, from: data) else {
            return DecodedSets(holidays: [], workdays: [])
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        let calendar = Calendar.current
        let holidays = Set(file.holidays.compactMap { entry in
            formatter.date(from: entry.date).map { calendar.startOfDay(for: $0) }
        })
        let workdays = Set(file.workdays.compactMap { entry in
            formatter.date(from: entry.date).map { calendar.startOfDay(for: $0) }
        })
        return DecodedSets(holidays: holidays, workdays: workdays)
    }
}

/// 提醒事项内部快照: 同时支撑今日三组分组、任意日到期过滤与当月 busy 日合成
private struct ReminderEntry {
    let id: String
    let title: String
    let actualDueDate: Date?
    let hasDueDateComponents: Bool
    let timeText: String?
    let dailyTimeOnToday: Date?
    let calendarTitle: String
    let colorHex: String?
    let notes: String?
    let location: String?
    let isDaily: Bool

    func makeReminder(group: ReminderGroup, dueDate: Date?) -> DayReminder {
        DayReminder(
            id: id,
            title: title,
            dueDate: dueDate,
            timeText: timeText,
            calendarTitle: calendarTitle,
            colorHex: colorHex,
            group: group,
            notes: notes,
            location: location
        )
    }
}

/// 日程只读读取器(S21/S21.1): 自持 EKEventStore,绝不执行任何写操作。
/// - 今日事件/提醒 + 当月 busy 日集合(monthBusyDays) + 任意日事件/当日到期提醒查询
/// - 首页慢档 15s 轮询 / 回前台 / EKEventStoreChanged(去抖 1.1s)驱动 refresh()
/// - 日历沿用既有授权(不主动弹窗);提醒仅在 notDetermined 时首次请求 fullAccess
/// - 仅读取未完成提醒,由调用方只读展示,本类不提供任何勾选/编辑入口
@MainActor
final class CalendarReader: ObservableObject {
    static let shared = CalendarReader()

    @Published private(set) var events: [DayEvent] = []
    @Published private(set) var reminders: [DayReminder] = []
    /// 当月含事件或到期提醒的日期集合(startOfDay 归一)
    @Published private(set) var monthBusyDays: Set<Date> = []
    /// 当前月数据对应锚点(当月 1 日 00:00)
    @Published private(set) var monthAnchor: Date
    @Published private(set) var eventsAuth: EKAuthorizationStatus
    @Published private(set) var remindersAuth: EKAuthorizationStatus
    @Published private(set) var hasLoadedOnce = false

    private let store = EKEventStore()
    private var didRequestReminderAccess = false
    private var isRefreshingNow = false
    private var debounceTask: Task<Void, Never>?
    private var storeChangedObserver: NSObjectProtocol?
    private var reminderEntries: [ReminderEntry] = []

    private init() {
        // 启动时解码一次内嵌 2027 节假日数据，避免首帧同步解码卡顿
        _ = CalendarHolidayData.holidays
        let calendar = Calendar.current
        monthAnchor = calendar.date(
            from: calendar.dateComponents([.year, .month], from: Date())
        ) ?? Date()
        eventsAuth = EKEventStore.authorizationStatus(for: .event)
        remindersAuth = EKEventStore.authorizationStatus(for: .reminder)
        storeChangedObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleDebouncedRefresh()
            }
        }
    }

    // MARK: - 派生状态

    var hasEventsAccess: Bool { eventsAuth == .fullAccess }

    var hasRemindersAccess: Bool { remindersAuth == .fullAccess }

    /// 提醒被拒绝/受限(或尚未决定)时为 true,用于大卡/详情页展示引导态
    var remindersUnavailable: Bool { remindersAuth != .fullAccess }

    var totalCount: Int { events.count + reminders.count }

    /// 日历与提醒均已授权且今日没有任何条目(用于详情页空态)
    var isFullyEmpty: Bool {
        hasEventsAccess && hasRemindersAccess && events.isEmpty && reminders.isEmpty
    }

    func reminders(in group: ReminderGroup) -> [DayReminder] {
        reminders.filter { $0.group == group }
    }

    func count(in group: ReminderGroup) -> Int {
        reminders(in: group).count
    }

    // MARK: - 节假日判定（内置 2027 年数据，不联网）

    /// 是否休息日：内置节假日 ∪ 周末（周六/周日）− 调休上班日；入参按 startOfDay 归一。
    /// 数据仅覆盖 2027 年，其他年份无命中，自动回退纯周末规则。
    func isRestDay(_ date: Date) -> Bool {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: date)
        return CalendarHolidayData.holidays.contains(day)
            || (calendar.isDateInWeekend(day) && !CalendarHolidayData.workdays.contains(day))
    }

    // MARK: - 刷新

    func refresh() async {
        if isRefreshingNow { return }
        isRefreshingNow = true
        defer {
            isRefreshingNow = false
            hasLoadedOnce = true
        }

        eventsAuth = EKEventStore.authorizationStatus(for: .event)
        await ensureReminderAuthorizationIfNeeded()

        let calendar = Calendar.current
        let now = Date()
        let todayStart = calendar.startOfDay(for: now)
        let todayEnd = calendar.date(byAdding: .day, value: 1, to: todayStart) ?? todayStart
        let monthStart = calendar.date(
            from: calendar.dateComponents([.year, .month], from: now)
        ) ?? todayStart
        let monthEnd = calendar.date(byAdding: .month, value: 1, to: monthStart) ?? todayEnd

        async let loadedReminderState = loadReminderState(calendar: calendar, now: now)
        let newEvents = loadEvents(from: todayStart, to: todayEnd)
        let monthEvents = loadEvents(from: monthStart, to: monthEnd)
        let reminderState = await loadedReminderState

        events = newEvents
        reminders = reminderState.today
        reminderEntries = reminderState.entries
        monthAnchor = monthStart
        monthBusyDays = Self.makeMonthBusyDays(
            monthStart: monthStart,
            monthEnd: monthEnd,
            events: monthEvents,
            entries: reminderState.entries,
            calendar: calendar
        )
    }

    /// 日历沿用既有授权,不主动弹窗;提醒仅在首次 notDetermined 时请求全量访问
    private func ensureReminderAuthorizationIfNeeded() async {
        let status = EKEventStore.authorizationStatus(for: .reminder)
        remindersAuth = status
        guard status == .notDetermined, !didRequestReminderAccess else { return }
        didRequestReminderAccess = true
        do {
            _ = try await store.requestFullAccessToReminders()
        } catch {
            // 用户拒绝或系统错误: 重新读取真实状态,由界面展示未授权引导
        }
        remindersAuth = EKEventStore.authorizationStatus(for: .reminder)
    }

    /// EKEventStoreChanged 去抖(1.1s)后即时刷新
    private func scheduleDebouncedRefresh() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(nanoseconds: 1_100_000_000)
            } catch {
                return
            }
            guard let self, !Task.isCancelled else { return }
            await self.refresh()
        }
    }

    // MARK: - 日历事件(只读)

    /// 任意日事件详情(复用今日事件的排序与字段映射逻辑)
    func events(on date: Date) async -> [DayEvent] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        return loadEvents(from: start, to: end)
    }

    private func loadEvents(from start: Date, to end: Date) -> [DayEvent] {
        guard hasEventsAccess else { return [] }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let raw = store.events(matching: predicate)
        let sorted = raw.sorted { lhs, rhs in
            if lhs.startDate != rhs.startDate { return lhs.startDate < rhs.startDate }
            if lhs.endDate != rhs.endDate { return lhs.endDate < rhs.endDate }
            let lt = Self.displayTitle(lhs.title, fallback: "未命名日程")
            let rt = Self.displayTitle(rhs.title, fallback: "未命名日程")
            return lt.localizedStandardCompare(rt) == .orderedAscending
        }
        return sorted.map { event in
            let cal = event.calendar
            let eventID: String
            if let identifier = event.eventIdentifier, !identifier.isEmpty {
                eventID = identifier
            } else {
                eventID = event.calendarItemIdentifier
            }
            return DayEvent(
                id: eventID,
                title: Self.displayTitle(event.title, fallback: "未命名日程"),
                startDate: event.startDate,
                endDate: event.endDate,
                isAllDay: event.isAllDay,
                calendarTitle: cal?.title ?? "日历",
                colorHex: Self.hexString(from: cal?.cgColor),
                notes: event.notes,
                location: event.location
            )
        }
    }

    /// 当月 busy 日合成: 当月范围内事件覆盖的每一天 ∪ 到期日落在当月的未完成提醒
    private static func makeMonthBusyDays(
        monthStart: Date,
        monthEnd: Date,
        events: [DayEvent],
        entries: [ReminderEntry],
        calendar: Calendar
    ) -> Set<Date> {
        var days = Set<Date>()
        for event in events {
            var day = calendar.startOfDay(for: event.startDate)
            if day < monthStart { day = monthStart }
            while day < monthEnd && day < event.endDate {
                days.insert(day)
                guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }
        for entry in entries {
            guard let due = entry.actualDueDate, due >= monthStart, due < monthEnd else { continue }
            days.insert(calendar.startOfDay(for: due))
        }
        return days
    }

    // MARK: - 提醒事项(只读,仅未完成)

    private struct ReminderLoadState {
        let today: [DayReminder]
        let entries: [ReminderEntry]
    }

    /// 任意日到期提醒(从已加载未完成提醒中按实际到期日过滤)
    func remindersDue(on date: Date) -> [DayReminder] {
        let calendar = Calendar.current
        let due = reminderEntries.compactMap { entry -> DayReminder? in
            guard let actualDue = entry.actualDueDate,
                  calendar.isDate(actualDue, inSameDayAs: date) else { return nil }
            return entry.makeReminder(group: .today, dueDate: actualDue)
        }
        return Self.sortDayReminders(due)
    }

    private func loadReminderState(calendar: Calendar, now: Date) async -> ReminderLoadState {
        guard hasRemindersAccess else { return ReminderLoadState(today: [], entries: []) }
        let raw = await fetchIncompleteReminders()

        var entries: [ReminderEntry] = []
        entries.reserveCapacity(raw.count)
        for reminder in raw where !reminder.isCompleted {
            let components = reminder.dueDateComponents
            let cal = reminder.calendar
            let hasDatePart = components?.year != nil || components?.month != nil || components?.day != nil
            let actualDueDate = hasDatePart ? Self.date(from: components, calendar: calendar) : nil
            entries.append(
                ReminderEntry(
                    id: reminder.calendarItemIdentifier,
                    title: Self.displayTitle(reminder.title, fallback: "未命名提醒"),
                    actualDueDate: actualDueDate,
                    hasDueDateComponents: components != nil,
                    timeText: Self.timeText(from: components),
                    dailyTimeOnToday: Self.dateAtTimeOnToday(components: components, calendar: calendar, now: now),
                    calendarTitle: cal?.title ?? "提醒事项",
                    colorHex: Self.hexString(from: cal?.cgColor),
                    notes: reminder.notes,
                    location: reminder.location,
                    isDaily: Self.isDailyRecurring(reminder)
                )
            )
        }

        var mapped: [DayReminder] = []
        for entry in entries {
            let group: ReminderGroup
            if let actualDue = entry.actualDueDate, calendar.isDate(actualDue, inSameDayAs: now) {
                group = .today
            } else if entry.isDaily {
                group = .daily
            } else if !entry.hasDueDateComponents {
                group = .undated
            } else {
                // 有到期日但不在今天且非每日重复: 不属于今日三组(仍保留在 entries 供月历/任意日查询)
                continue
            }

            let dueDate: Date?
            switch group {
            case .today:
                dueDate = entry.actualDueDate
            case .daily:
                dueDate = entry.dailyTimeOnToday
            case .undated:
                dueDate = nil
            }
            mapped.append(entry.makeReminder(group: group, dueDate: dueDate))
        }
        return ReminderLoadState(today: Self.sortDayReminders(mapped), entries: entries)
    }

    private func fetchIncompleteReminders() async -> [EKReminder] {
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        return await withCheckedContinuation { continuation in
            store.fetchReminders(matching: predicate) { fetched in
                continuation.resume(returning: fetched ?? [])
            }
        }
    }

    private static func sortDayReminders(_ items: [DayReminder]) -> [DayReminder] {
        items.sorted { lhs, rhs in
            if lhs.group.sortOrder != rhs.group.sortOrder {
                return lhs.group.sortOrder < rhs.group.sortOrder
            }
            switch (lhs.dueDate, rhs.dueDate) {
            case let (l?, r?):
                if l != r { return l < r }
            case (nil, _?):
                return false
            case (_?, nil):
                return true
            case (nil, nil):
                break
            }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    // MARK: - 解析辅助

    private static func displayTitle(_ raw: String?, fallback: String) -> String {
        guard let raw else { return fallback }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }

    private static func isDailyRecurring(_ reminder: EKReminder) -> Bool {
        guard reminder.hasRecurrenceRules, let rules = reminder.recurrenceRules else { return false }
        return rules.contains { $0.frequency == .daily }
    }

    private static func date(from components: DateComponents?, calendar: Calendar) -> Date? {
        guard let components else { return nil }
        var cal = calendar
        if let timeZone = components.timeZone { cal.timeZone = timeZone }
        return cal.date(from: components)
    }

    private static func timeText(from components: DateComponents?) -> String? {
        guard let components, let hour = components.hour, let minute = components.minute else { return nil }
        return String(format: "%02d:%02d", hour, minute)
    }

    private static func dateAtTimeOnToday(components: DateComponents?, calendar: Calendar, now: Date) -> Date? {
        guard let components, let hour = components.hour, let minute = components.minute else { return nil }
        let startOfToday = calendar.startOfDay(for: now)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: startOfToday)
    }

    private static func hexString(from cgColor: CGColor?) -> String? {
        guard let cgColor else { return nil }
        let color = UIColor(cgColor: cgColor)
        var red: CGFloat = 0
        var green: CGFloat = 0
        var blue: CGFloat = 0
        var alpha: CGFloat = 0
        if color.getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
            return String(
                format: "#%02X%02X%02X",
                Int((red * 255).rounded()),
                Int((green * 255).rounded()),
                Int((blue * 255).rounded())
            )
        }
        var white: CGFloat = 0
        if color.getWhite(&white, alpha: &alpha) {
            let value = Int((white * 255).rounded())
            return String(format: "#%02X%02X%02X", value, value, value)
        }
        return nil
    }
}
