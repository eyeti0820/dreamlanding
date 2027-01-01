# S22 任务书:首页日历卡美化(星期样式/分割线/农历+点位/节假日红)

> 派单方:梅菲斯特(主人会话)。执行:DSH headless + **impeccable skill**(开工先读 `~/.dsh/skills/impeccable/SKILL.md`,本任务属 Operate 模式:克制、精准,勿加戏)。
> 基线:commit 7209876(S21.1 已交付)。完成后写 `docs/tasks/S22_DONE.md`。**不要 git commit**。
> 主人已拍板四项设计,本轮只做这四项,其他首页卡/详情页/纸底**零改动**。

## W1 星期头样式
- 周首行(日一二…)字体加粗(`.caption2.weight(.bold)`),颜色改为与拿铁底(#E2CFC0)适配的**深褐**,light ≈ #4A342A(可±0.02微调)
- 周六/周日两列:**中国红 #B1231C**(light 精确值,勿改);列位置按 `Calendar.current.firstWeekday` 推算,勿硬编码索引
- `DreamTheme.swift` 新增双态 token(仿 bentoLatte 的 `Color(UIColor { traits in … })` 写法+注释风格):
  - `calendarFestivalRed`: light #B1231C / dark 提亮变体(≈#E0655C,保证深棕底上可读)
  - `calendarWeekdayBrown`: light ≈#4A342A / dark 暖浅褐(≈#C9B8A8 档)

## W2 分割线
- 周首行与日期网格之间加**极细**分割线:`Rectangle().frame(height: 0.5)`,色用 bentoInkText.opacity(0.12~0.18),左右不顶满卡 padding 亦可,观感交给 impeccable 判断

## W3 日期格:数字加粗 + 农历小字 + busy 点移右上
- 数字 `.footnote.weight(.bold)`(今天仍反白,规则见 W4 优先级)
- 数字下方加**细体小字农历**(≈7.5~8pt,`.weight(.light)`,色=ink 低透明度;红日农历可随红但降透明):
  - 本地计算:`Calendar(identifier: .chinese)` + `Locale(identifier: "zh_CN")`,**不走 EventKit、不联网、无权限**
  - 日名用 dateFormatter "d" 取数字→映射表[初一…三十];**初一显示农历月名**(dateFormatter "MMMM" 给 正月/冬月/腊月,已实测)
  - DateFormatter/Calendar 实例**只建一次复用**;整月结果缓存 `[Date: String]`(startOfDay 键),月锚点变化才重算(实测整月 0.23ms,禁止每帧重算)
  - helper 以 private enum/struct 放 HomeView.swift 内(不新增文件)
- busy 点(既有 `monthBusyDays`)从数字下方移到**数字右上角**:`overlay(alignment: .topTrailing)` 3~4pt 圆点,保留 terracotta;今天 26pt 圆底场景点须 offset 到圆外沿,勿贴数字
- 格高 36 → ≈44~46,整卡自适应长高;今日圆底 26pt 保持;摘要行/标题行/badge 不动
- accessibilityLabel 追加农历文本

## W4 节假日数字中国红(内置年度数据,路线 B)
- 数据=附录 A 的 2027 官方 JSON(国办发明电〔2026〕10号,已多源核验),以**内嵌 JSON 字符串常量**放 `CalendarReader.swift`(private enum + Codable struct,启动解码一次成 `Set<Date>`;注释写明来源 URL 与"每年更新一次"维护说明;不新增文件、不动 pbxproj)
- 判定 `func isRestDay(_ date: Date) -> Bool`(startOfDay 归一):`holidays.contains(date) || (Calendar.current.isDateInWeekend(date) && !workdays.contains(date))`
  - 调休上班的周末(1/31、2/14、5/8、9/26、10/9)**不红**
  - 数据覆盖年之外:回退纯周末规则(在 DONE 里注明此局限)
- 数字颜色优先级:**今天(反白圆底) > isRestDay 红(calendarFestivalRed) > 平日 bentoInkText**;周首行周末红与日期红同 token
- 农历小字不显示节日名(元旦/除夕等),本轮只做历法日名/月名,勿加戏

## W5 构建 + 模拟器实弹验收
- 构建 0 error、warning 不新增(基线≈9 个既有);装机 iPhone 18 Pro(0403C1A2,若未 Booted 先 boot);构建模板/沙箱 workaround 沿用 S21(OTHER_SWIFT_FLAGS 传 -disable-sandbox + 独立 derivedDataPath)
- 验收截图留 `_dsh_work/shots/`:①2027年1月网格:1/1 今天圆底、1/2-1/3 红、1/31 周日但上班**不红**、平日墨色、农历小字(1/1=廿四)②周六日列头红+深褐平日头+分割线 ③busy 点在数字右上(可临时 seed 1-2 条事件,**验收后全撤+clean 重建重装**,最终二进制无 seed 字符串,S21 同款纪律)④dark 模式一张(红/褐可读性)
- 2 月规则(2/5-13 红、2/14 不红)无法在当月网格直接验:用 SwiftUI #Preview 或临时锚点验证后**还原**,DONE 里说明验证方式

## W6 文档
`docs/tasks/S22_DONE.md`:改动清单(文件+行号)、色值表、农历/节假日实现说明、构建结果、截图索引、遗留风险(含跨年数据局限)。

## 红线
- server/ SignalCollector SyncScheduler **零改动**;EventKit 只读,严禁 EK 写调用
- **不新增文件、不改 pbxproj**(全部改既有文件);不动排班卡/其他首页卡/详情页/纸底/dark 壳
- 不与 GLM 并发;构建产物/日志全落 `_dsh_work/`;不 git commit

## 附录 A:2027 节假日数据(官方核验版,内嵌用)
```json
{
 "year": 2027,
 "source": "国办发明电〔2026〕10号 https://www.gov.cn/gongbao/2026/issue_13106/202611/content_7086651.html",
 "holidays": [
  {
   "date": "2027-01-01",
   "name": "元旦"
  },
  {
   "date": "2027-01-02",
   "name": "元旦"
  },
  {
   "date": "2027-01-03",
   "name": "元旦"
  },
  {
   "date": "2027-02-05",
   "name": "春节"
  },
  {
   "date": "2027-02-06",
   "name": "春节"
  },
  {
   "date": "2027-02-07",
   "name": "春节"
  },
  {
   "date": "2027-02-08",
   "name": "春节"
  },
  {
   "date": "2027-02-09",
   "name": "春节"
  },
  {
   "date": "2027-02-10",
   "name": "春节"
  },
  {
   "date": "2027-02-11",
   "name": "春节"
  },
  {
   "date": "2027-02-12",
   "name": "春节"
  },
  {
   "date": "2027-02-13",
   "name": "春节"
  },
  {
   "date": "2027-04-03",
   "name": "清明节"
  },
  {
   "date": "2027-04-04",
   "name": "清明节"
  },
  {
   "date": "2027-04-05",
   "name": "清明节"
  },
  {
   "date": "2027-05-01",
   "name": "劳动节"
  },
  {
   "date": "2027-05-02",
   "name": "劳动节"
  },
  {
   "date": "2027-05-03",
   "name": "劳动节"
  },
  {
   "date": "2027-05-04",
   "name": "劳动节"
  },
  {
   "date": "2027-05-05",
   "name": "劳动节"
  },
  {
   "date": "2027-06-09",
   "name": "端午节"
  },
  {
   "date": "2027-09-15",
   "name": "中秋节"
  },
  {
   "date": "2027-10-01",
   "name": "国庆节"
  },
  {
   "date": "2027-10-02",
   "name": "国庆节"
  },
  {
   "date": "2027-10-03",
   "name": "国庆节"
  },
  {
   "date": "2027-10-04",
   "name": "国庆节"
  },
  {
   "date": "2027-10-05",
   "name": "国庆节"
  },
  {
   "date": "2027-10-06",
   "name": "国庆节"
  },
  {
   "date": "2027-10-07",
   "name": "国庆节"
  }
 ],
 "workdays": [
  {
   "date": "2027-01-31"
  },
  {
   "date": "2027-02-14"
  },
  {
   "date": "2027-05-08"
  },
  {
   "date": "2027-09-26"
  },
  {
   "date": "2027-10-09"
  }
 ]
}
```

## 附录 B:上游源码基准(HomeView.swift L751-884,commit 7209876)
```swift
    private var calendarBentoCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            calendarCardHeader
            calendarWeekdayHeader
            calendarMonthGrid
            Text(calendarSummaryText)
                .font(.caption2)
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.82))
                .lineLimit(1)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCard(color: DreamTheme.bentoLatte, cornerRadius: 22)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-calendar-card")
    }

    private var calendarCardHeader: some View {
        NavigationLink(value: HomeRoute.calendar) {
            HStack(spacing: 10) {
                homeIcon(systemName: "calendar", size: 34)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("日历")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Text(Self.monthTitle(calendarReader.monthAnchor))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                }
                Spacer(minLength: 8)
                Text(calendarBadgeText)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.6))
                    .clipShape(Capsule())
                    .foregroundStyle(DreamTheme.bentoInkText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-calendar-header")
    }

    private var calendarWeekdayHeader: some View {
        let calendar = Calendar.current
        let firstWeekday = calendar.firstWeekday
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        let ordered = (0..<7).map { symbols[($0 + firstWeekday - 1) % 7] }
        return LazyVGrid(columns: calendarColumns, alignment: .center, spacing: 0) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, symbol in
                Text(symbol)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.8))
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarMonthGrid: some View {
        let calendar = Calendar.current
        let monthStart = calendarReader.monthAnchor
        let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7
        let today = Date()
        return LazyVGrid(columns: calendarColumns, alignment: .center, spacing: 2) {
            ForEach(0..<(leadingBlanks + dayCount), id: \.self) { index in
                if index < leadingBlanks {
                    Color.clear
                        .frame(height: 36)
                } else {
                    let day = index - leadingBlanks + 1
                    if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                        calendarDayCell(
                            day: day,
                            date: date,
                            today: today,
                            calendar: calendar
                        )
                    }
                }
            }
        }
    }

    private var calendarColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 7)
    }

    private func calendarDayCell(day: Int, date: Date, today: Date, calendar: Calendar) -> some View {
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let isBusy = calendarReader.monthBusyDays.contains(calendar.startOfDay(for: date))
        return NavigationLink(value: HomeRoute.calendarDate(date)) {
            VStack(spacing: 2) {
                ZStack {
                    if isToday {
                        Circle()
                            .fill(DreamTheme.terracotta)
                            .frame(width: 26, height: 26)
                    }
                    Text("\(day)")
                        .font(.footnote.weight(isToday ? .bold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? Color.white : DreamTheme.bentoInkText.opacity(0.9))
                }
                .frame(width: 26, height: 26)
                Circle()
                    .fill(DreamTheme.terracotta)
                    .frame(width: 3, height: 3)
                    .opacity(isBusy ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Self.calendarDayAccessibilityLabel(day: day, isToday: isToday, isBusy: isBusy))
        .accessibilityIdentifier("home-calendar-day-\(day)")
    }

    private static func monthTitle(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month], from: date)
        return "\(comps.year ?? 2027)年\(comps.month ?? 1)月"
    }

    private static func calendarDayAccessibilityLabel(day: Int, isToday: Bool, isBusy: Bool) -> String {
        var parts = ["\(day)日"]
        if isToday { parts.append("今天") }
        if isBusy { parts.append("有日程") }
        return parts.joined(separator: "，")
    }
```
