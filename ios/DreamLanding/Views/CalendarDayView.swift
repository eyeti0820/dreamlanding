import SwiftUI
import UIKit

/// S21 日历详情页(只读): 配色与卡片手法沿用原待办页(纸底/樱花粉统计卡/butter 计数胶囊/奶油浅紫圆角行)
struct CalendarDayView: View {
    let date: Date
    @ObservedObject var reader = CalendarReader.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @State private var selectedEvents: [DayEvent] = []
    @State private var hasLoadedSelectedDay = false

    init(date: Date = Date()) {
        self.date = date
    }

    private var calendar: Calendar { Calendar.current }

    private var isToday: Bool {
        calendar.isDate(date, inSameDayAs: Date())
    }

    private var dayEvents: [DayEvent] {
        isToday ? reader.events : selectedEvents
    }

    private var dueReminders: [DayReminder] {
        reader.remindersDue(on: date)
    }

    private var tileSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.10) : Color.white.opacity(0.55)
    }

    private var navigationTitleText: String {
        isToday ? "日历" : Self.shortMonthDay(date)
    }

    private var isInitialLoading: Bool {
        if isToday { return !reader.hasLoadedOnce }
        return !reader.hasLoadedOnce || !hasLoadedSelectedDay
    }

    private var dayIsEmpty: Bool {
        guard reader.hasEventsAccess && reader.hasRemindersAccess else { return false }
        if isToday { return reader.events.isEmpty && reader.reminders.isEmpty }
        return selectedEvents.isEmpty && dueReminders.isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard

                if isInitialLoading {
                    loadingCard
                } else if dayIsEmpty {
                    emptyCard
                } else {
                    eventsSection
                    remindersSection
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 30)
        }
        .background(DreamTheme.paperBackground.ignoresSafeArea())
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadDay() }
        .refreshable { await loadDay() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await loadDay() }
            }
        }
        .onReceive(reader.$events) { _ in
            Task { await reloadSelectedEvents() }
        }
    }

    private func loadDay() async {
        await reader.refresh()
        selectedEvents = await reader.events(on: date)
        hasLoadedSelectedDay = true
    }

    private func reloadSelectedEvents() async {
        if isToday {
            selectedEvents = reader.events
        } else {
            selectedEvents = await reader.events(on: date)
        }
    }

    // MARK: - 顶部统计卡

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text(isToday ? "今日一览" : "当日一览")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DreamTheme.inkPrimary)
                Spacer(minLength: 8)
                Text(Self.dateLabel(date))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DreamTheme.bentoInkText)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(DreamTheme.bentoButter)
                    .clipShape(Capsule())
            }
            HStack(spacing: 10) {
                statTile(
                    icon: "calendar",
                    label: isToday ? "今日事件" : "当日事件",
                    count: dayEvents.count
                )
                statTile(
                    icon: "checklist",
                    label: "提醒",
                    count: isToday ? reader.reminders.count : dueReminders.count
                )
            }
        }
        .padding(16)
        .bentoCard(color: DreamTheme.bentoPink, cornerRadius: 22)
    }

    private func statTile(icon: String, label: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(DreamTheme.inkSecondary)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(DreamTheme.inkPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 4)
            Text("\(count)")
                .font(.caption.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(DreamTheme.bentoInkText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(DreamTheme.bentoButter)
                .clipShape(Capsule())
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tileSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 加载 / 空态

    private var loadingCard: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(DreamTheme.inkPrimary)
            Text(isToday ? "正在读取今日日程…" : "正在读取\(Self.shortMonthDay(date))日程…")
                .font(.caption)
                .foregroundStyle(DreamTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .sketchCard(cornerRadius: 22)
    }

    private var emptyCard: some View {
        VStack(spacing: 8) {
            Image(systemName: "sun.max")
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(DreamTheme.inkSecondary)
            Text(isToday ? "今天空空的，去晒晒太阳？" : "\(Self.shortMonthDay(date))空空的，去晒晒太阳？")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(DreamTheme.inkPrimary)
            Text(isToday ? "日历和提醒里都没有今日安排" : "日历和提醒里都没有当日安排")
                .font(.caption)
                .foregroundStyle(DreamTheme.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .sketchCard(cornerRadius: 22)
    }

    // MARK: - 日历事件

    private var eventsSection: some View {
        let events = dayEvents
        let scopeText = isToday ? "今日" : Self.shortMonthDay(date)
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "日历事件", count: events.count)
            if !reader.hasEventsAccess {
                unauthorizedGuide(
                    title: "日历未授权",
                    message: "开启日历权限后，可在这里只读查看\(scopeText)日程，不会修改。",
                    identifier: "calendar-day-events-settings"
                )
            } else if events.isEmpty {
                emptyLine(isToday ? "今天没有日历事件" : "这一天没有日历事件")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(events.enumerated()), id: \.offset) { index, event in
                        eventRow(event)
                        if index < events.count - 1 {
                            Divider()
                                .overlay(DreamTheme.inkBorder.opacity(0.5))
                                .padding(.leading, 12)
                        }
                    }
                }
                .background(DreamTheme.bentoCreamLilac)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(16)
        .sketchCard(cornerRadius: 22)
    }

    private func eventRow(_ event: DayEvent) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Group {
                if event.isAllDay {
                    Text("全天")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(DreamTheme.bentoButter)
                        .clipShape(Capsule())
                } else {
                    Text("\(Self.clockText(event.startDate))~\(Self.clockText(event.endDate))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(width: 82, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(DreamTheme.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                calendarMeta(title: event.calendarTitle, colorHex: event.colorHex)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - 提醒事项

    private var remindersSection: some View {
        let scopeText = isToday ? "未完成提醒" : "当日到期提醒"
        let count = isToday ? reader.reminders.count : dueReminders.count
        return VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "提醒事项", count: count)
            if !reader.hasRemindersAccess {
                unauthorizedGuide(
                    title: "提醒未授权",
                    message: "开启提醒权限后，可在这里只读查看\(scopeText)，不会修改。",
                    identifier: "calendar-day-reminders-settings"
                )
            } else if isToday {
                if reader.reminders.isEmpty {
                    emptyLine("没有未完成的提醒")
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(ReminderGroup.allCases) { group in
                            reminderGroupBlock(
                                title: group.title,
                                items: reader.reminders(in: group),
                                emptyText: "这一类暂时没有"
                            )
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    reminderGroupBlock(
                        title: "当日到期",
                        items: dueReminders,
                        emptyText: "当日没有到期提醒"
                    )
                }
            }
        }
        .padding(16)
        .sketchCard(cornerRadius: 22)
    }

    private func reminderGroupBlock(title: String, items: [DayReminder], emptyText: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(DreamTheme.inkSecondary)
                Text("\(items.count)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DreamTheme.bentoInkText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(DreamTheme.bentoButter)
                    .clipShape(Capsule())
                Spacer()
            }
            if items.isEmpty {
                Text(emptyText)
                    .font(.caption2)
                    .foregroundStyle(DreamTheme.inkSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { index, reminder in
                        reminderRow(reminder)
                        if index < items.count - 1 {
                            Divider()
                                .overlay(DreamTheme.inkBorder.opacity(0.5))
                                .padding(.leading, 12)
                        }
                    }
                }
                .background(DreamTheme.bentoCreamLilac)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    private func reminderRow(_ reminder: DayReminder) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bell")
                .font(.caption.weight(.semibold))
                .foregroundStyle(DreamTheme.inkSecondary)
                .frame(width: 16, height: 16)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(reminder.title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if let time = reminder.timeText {
                        Text(time)
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(DreamTheme.inkSecondary)
                    }
                }
                calendarMeta(title: reminder.calendarTitle, colorHex: reminder.colorHex)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - 共用小组件

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(DreamTheme.inkPrimary)
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(DreamTheme.bentoInkText)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(DreamTheme.bentoButter)
                .clipShape(Capsule())
            Spacer()
        }
    }

    private func calendarMeta(title: String, colorHex: String?) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(Self.color(fromHex: colorHex))
                .frame(width: 7, height: 7)
            Text(title)
                .font(.caption2)
                .foregroundStyle(DreamTheme.inkSecondary)
                .lineLimit(1)
        }
    }

    private func emptyLine(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(DreamTheme.inkSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
    }

    private func unauthorizedGuide(title: String, message: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DreamTheme.inkSecondary)
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DreamTheme.inkPrimary)
            }
            Text(message)
                .font(.caption)
                .foregroundStyle(DreamTheme.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                openSystemSettings()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "gearshape")
                        .font(.caption.weight(.semibold))
                    Text("去系统设置开启")
                        .font(.caption.weight(.bold))
                }
                .foregroundStyle(DreamTheme.pillDarkFg)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(DreamTheme.pillDarkBg)
                .clipShape(Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(identifier)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(DreamTheme.softSurface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func openSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        openURL(url)
    }

    // MARK: - 文案/色值辅助

    private static func clockText(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private static func dateLabel(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.month, .day, .weekday], from: date)
        let weekdays = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]
        let index = max(0, min(6, (comps.weekday ?? 1) - 1))
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日 \(weekdays[index])"
    }

    private static func shortMonthDay(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.month, .day], from: date)
        return "\(comps.month ?? 1)月\(comps.day ?? 1)日"
    }

    /// 解析 EKCalendar 色值;缺失/非法时回退到既有 inkSecondary 色板
    private static func color(fromHex hex: String?) -> Color {
        guard let hex else { return DreamTheme.inkSecondary }
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else {
            return DreamTheme.inkSecondary
        }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0
        )
    }
}
