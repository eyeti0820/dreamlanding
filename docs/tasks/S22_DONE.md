# S22 完成报告:首页日历卡美化(星期样式/分割线/农历+点位/节假日红)

- 日期: 2027-01-01
- 基线: commit `7209876`(S21.1 已交付);本轮仅改 3 个既有 Swift 文件,新增本报告
- 执行: DSH 执行工程师(加载 impeccable skill 按 Operate 模式克制把关);上一会话已落盘 W1-W4,本轮续跑核对 `git diff` 无缺漏后完成 W5 构建/实弹验收与 W6 文档;未 git commit
- 结论: **W1-W6 全部完成**。改动仅 `DreamTheme.swift` / `CalendarReader.swift` / `HomeView.swift`(+262 / -20);最终 clean build **0 error / 9 条既有诊断(19 行 warning,与基线一致,改动文件 0 新 warning)**;iPhone 18 Pro 模拟器(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`,浅色 + 深色 + 临时 2 月锚点)实弹验收通过;未使用 seed,最终 clean 重建重装后二进制无 seed/临时锚点字符串;红线全部通过。

## 改动清单(文件 + 行号)

> 均为既有文件,无新增源码文件、未改 `project.pbxproj`;相对 HEAD(`7209876`)行数变化如下。

| 文件 | 行数变化 | 改动 |
|---|---|---|
| `ios/DreamLanding/Models/DreamTheme.swift` | `550 → 562`(**+12**) | `:134-138` 新增 `calendarFestivalRed` 双态 token;`:140-144` 新增 `calendarWeekdayBrown` 双态 token |
| `ios/DreamLanding/Services/CalendarReader.swift` | `445 → 556`(**+111**) | `:57-153` 内嵌 2027 官方节假日 JSON + `CalendarHolidayData`(private enum + Codable);`:210-212` 启动预解码一次;`:254-263` 新增 `isRestDay(_:)` |
| `ios/DreamLanding/Views/HomeView.swift` | `1462 → 1581`(**+139 / -20**) | `:751-760` 分割线;`:802-824` 星期头;`:826-853` 网格传农历;`:859-919` 日期格(bold 数字/农历/busy 点位/46pt 行高);`:926-937` a11y 追加农历;`:939-1003` private `LunarCalendarHelper` |
| `docs/tasks/S22_DONE.md` | 新增 | 本报告 |

`git diff --numstat`:DreamTheme `+12/0`、CalendarReader `+111/0`、HomeView `+139/-20`。无新增文件入 `ios/`,无 pbxproj / Info.plist 改动。

## W1 星期头样式与色值表

- 星期头(`HomeView.swift:802-824`):`.caption2.weight(.bold)`;按 `Calendar.current.firstWeekday` 动态旋转「日一二三四五六」,`weekday = (offset + firstWeekday - 1) % 7 + 1`,`weekday == 1 || weekday == 7` 判周末,不硬编码列索引。
- 周末两列 → `calendarFestivalRed`;周一至周五 → `calendarWeekdayBrown`。
- 双态 token(`DreamTheme.swift:134-144`)沿用 `Color(UIColor { traits in ... })` 写法与注释风格:

| Token / 元素 | Light | Dark | 用途 |
|---|---|---|---|
| `calendarFestivalRed` | **#B1231C**(0.694 / 0.137 / 0.110,精确) | **#E0655C**(0.878 / 0.396 / 0.361) | 周六/日列头、节假日/休息日数字、红日农历(降透明) |
| `calendarWeekdayBrown` | **#4A342A**(0.290 / 0.204 / 0.165) | **#C9B8A8**(0.788 / 0.722 / 0.659) | 周一至周五列头 |
| 分割线 | `bentoInkText.opacity(0.15)` | 同左(随 `bentoInkText` 双态) | 周首行与日期网格之间,0.5pt |
| 农历小字(平日) | `bentoInkText.opacity(0.58)` | 同左(随 `bentoInkText` 双态) | 数字下方 8pt `.weight(.light)` |
| 农历小字(休息日) | `calendarFestivalRed.opacity(0.82)` | 同左 | 随红但降透明 |
| 数字(平日) | `bentoInkText`(≈#24201D) | `bentoInkText`(≈#F5F0E6) | `.footnote.weight(.bold)` |
| 今天 | 白字 + `terracotta` 26pt 圆底(既有 #C87D6A) | 同左 | 优先级最高,不随红 |
| busy 点 | `terracotta` 3.5pt | 同左 | 数字右上角,今天 offset 到圆外沿 |

实弹像素核验:浅色最终截图卡内精确命中 `#B1231C` 3869 px、`#4A342A` 1087 px;深色精确命中 `#E0655C` 3520 px、`#C9B8A8` 1024 px,与 token 无漂移。对比度(相对实际渲染卡底):浅色褐字 ≈9.24:1、红字 ≈5.36:1;深色褐字 ≈6.20:1、红字 ≈3.51:1(11pt 粗体列头/13pt 粗体数字,深底可读)。

## W2 分割线

- `HomeView.swift:754-760`:周首行与网格包进 `VStack(spacing: 4)`,中间 `Rectangle().fill(DreamTheme.bentoInkText.opacity(0.15)).frame(height: 0.5)`。
- 线宽随卡 padding 内缩(卡 x=16,内容 x=30..372pt,342pt 宽),不顶满卡边;实测 3x 截图为约 1.5px 单行、整宽均匀压暗(card 底均值约 228 → 204),视觉克制。
- impeccable 观感:0.5pt / 0.15 透明度在拿铁纸纹上足够轻,不引入第二条"假边框";4pt 上下间距与周首行/网格节奏一致。

## W3 日期格:数字加粗 + 农历小字 + busy 点移右上

- `HomeView.swift:859-919`:
  - 格高 36 → **46pt**(`calendarDayCellHeight`),网格 6 行 + 5×2pt 间距 = 286pt;卡片 AX frame 由 370×339.3pt 自适应长高为 **370×400pt**(+60.7pt),今日圆底仍 26pt。
  - 数字 `.footnote.weight(.bold)` + `.monospacedDigit()`;颜色按优先级 **今天白字 > isRestDay 红 > 平日 `bentoInkText`**。
  - 数字右上角 `overlay(alignment: .topTrailing)` 3.5pt `terracotta` 圆点;非今日 offset `(2.5, -2.5)`,今日 offset `(3.5, -3.5)` 落在 26pt 圆底外沿、不贴数字;非 busy 用 `.opacity(0)` 保留布局。
  - 数字下方 8pt `.weight(.light)` 农历,`lineLimit(1)` + `minimumScaleFactor(0.8)`;平日 ink 0.58,红日红 0.82。
  - `accessibilityLabel` 追加「农历…」,如「1日，今天，有日程，农历廿四」「31日，有日程，农历廿四」「4日，农历廿七」。
- 农历实现(`HomeView.swift:939-1003`,private enum 置于 `HomeView.swift` 内,不新增文件):
  - 本地计算:`Calendar(identifier: .chinese)` + `Locale(identifier: "zh_CN")` + `.current` 时区;不走 EventKit、不联网、无权限。
  - `dayFormatter` 格式 `"d"` 取农历日数字 → 1 基映射 `[初一…三十]`;初一(`day == 1`)改用 `monthFormatter` 格式 `"MMMM"` 显示月名(实测「腊月」「正月」)。
  - `chineseCalendar`、`dayFormatter`、`monthFormatter` 三个 `static let` 只建一次复用;`monthNames(forMonthAt:calendar:)` 整月结果缓存为 `[Date: String]`(`startOfDay` 键),以 `monthAnchor` 为缓存键,月锚点不变直接返回,变化才重算(整月 28-31 天一次计算,不在每帧重算)。
  - 实弹:2027-01-01 = **廿四**;01-08 = **腊月**(腊月初一);02-06 = **正月**(正月初一)。

## W4 节假日数字中国红(内置 2027 年度数据,路线 B)

- `CalendarReader.swift:57-153`:内嵌任务书附录 A 的 2027 官方 JSON(private enum `CalendarHolidayData` + Codable struct),顶层注释写明来源 `国办发明电〔2026〕10号 https://www.gov.cn/gongbao/2026/issue_13106/202611/content_7086651.html` 与「每年国务院办公厅发布次年安排后更新一次 year/holidays/workdays」维护说明;不新增文件、不动 pbxproj。
- `CalendarReader.swift:130-152`:首次访问时 `JSONDecoder` 解码一次,按 `yyyy-MM-dd` + `en_US_POSIX` + `.current` 时区解析,全部 `Calendar.current.startOfDay` 归一为 `Set<Date>`;`:210-212` 在 `CalendarReader.init` 预热 `CalendarHolidayData.holidays`,避免首帧同步解码。
- `CalendarReader.swift:254-263`:
  ```swift
  func isRestDay(_ date: Date) -> Bool {
      let calendar = Calendar.current
      let day = calendar.startOfDay(for: date)
      return CalendarHolidayData.holidays.contains(day)
          || (calendar.isDateInWeekend(day) && !CalendarHolidayData.workdays.contains(day))
  }
  ```
- 覆盖 2027 全年 29 个节假日 + 5 个调休上班日(1/31、2/14、5/8、9/26、10/9);调休周末不红;数据覆盖年之外无命中,自动回退纯周末规则。农历小字不显示节日名,仅历法日名/月名。
- 实弹 1 月:1/1 今天白字圆底、1/2 与 1/3 红、1/9-10/16-17/23-24/30 周末红;1/31 周日但为调休上班日,数字实测墨色 `(36, 32, 29)` **不红**,农历「廿四」也保持墨色低透明。

## W5 构建结果与模拟器实弹验收

### 构建
- 命令(沿用 S21 workaround,产物/日志全落 `_dsh_work/`):
  ```
  xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
    -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  xcodebuild ... 同上 ... clean build
  ```
- W5 构建 `_dsh_work/s22_build_w5.log` → **`BUILD SUCCEEDED`**,error **0**,warning 行 **19**。
- 最终 clean build `_dsh_work/s22_build_final.log` → **`BUILD SUCCEEDED`**,error **0**,独立诊断为 **9 条既有 warning**(`PickupCodeParser`×3、`ShiftOCRParser`×3、`SignalCollector`×2、`SettingsView`×1;加 Widget signed strip 提示共 19 行),与 S21.1 基线一致;修改的 3 文件 **0 warning**。
- 最终 clean build 后重新安装并启动(`xcrun simctl install/launch`),重拍最终截图 `01/04` 并重建裁切图;`strings DreamLanding.debug.dylib` 对 `S22_SEED / DL_SEED_CALENDAR / S21_SEED / anchorComponents / refreshAnchorComponents` 均 **0 命中**;源码 grep 上述标记与 `#if DEBUG` 均 **NONE**。
- 权限:`xcrun simctl privacy <UDID> grant calendar com.potato.dl2027` 与 `grant reminders com.potato.dl2027` 均成功。

### 模拟器实弹(iPhone 18 Pro,iOS 27.3)
- **1 月浅色**(截图 `01` / `06`):标题「日历 2027年1月 / 9 项」;周首行「日 一 二 三 四 五 六」,日/六红、一至五深褐、下有极细分割线;1/1 周五为唯一今天(terracotta 26pt 圆 + 白色粗体 1);1/2-1/3 红;1/31 周日上班不红;1/8 显示「腊月」;每格下方 8pt 农历小字齐整;卡高 400pt、日期格 46pt。
- **星期头与分割线**(截图 `02`,2x 裁切):列头红 `#B1231C` / 褐 `#4A342A`,分割线跨度内容宽 342pt,不抢戏。
- **busy 点**(截图 `03` / `03b`):实测 1/2/3/5/20/31 日出现 `terracotta` 3.5pt 圆点(2x 裁切,位于数字右上角),1/1 点落于今日圆外沿右上;4 日无点;像素簇测得各点约 3.5pt 且均在数字右上。点来源为模拟器既有系统节假日日历事件(S21.1 已存在),**本轮未加任何 seed 代码**;AX 同步读回 `1日，今天，有日程，农历廿四`、`2日，有日程，农历廿五`、`31日，有日程，农历廿四` 等。
- **深色模式**(截图 `04` / `07`):红 `#E0655C`、褐 `#C9B8A8` 精确命中,深棕拿铁底上列头/节假日/农历均可读,今日圆与 busy 点保持暖色不脏;切回浅色正常。
- **2 月规则验证(临时锚点,已还原)**:临时将 `CalendarReader.init` 与 `refresh()` 的月锚点均指向 2027-02(仅验证用,未改数据逻辑)→ 增量构建安装 → 截图 `05_feb_anchor_verify.png`:2027年2月网格中 **2/5-2/13 全红**(2/5 廿九、2/6 正月),**2/14 周日但调休上班为墨色不红**(初九),2/8-12 工作日红、2/15-19 工作日墨色;验证后恢复源文件,`shasum` 与改动前一致(`9355043a…`),再做最终 clean build/重装,最终截图回到 2027年1月。
- **UI 观感判断(impeccable Operate 模式)**:四项均在既有拿铁纸纹卡内完成,克制不加装饰;信息层级为「今日圆底 > 休息日红字 > 平日墨字」,月历网格节奏统一,分割线只做分区;农历小字退到第三层级不抢数字;深色态红/褐对比与浅色态一致可读。未加戏改动标题行、badge、摘要行及其他首页卡。
- **红线断言**:`server/`、`SignalCollector.swift`、`SyncScheduler.swift`、`project.pbxproj` 零改动;仅 3 个既有 Swift 文件变化;EventKit 只读,日历相关无任何 `.save/.remove/.commit` 写调用(全仓命中的仅为既有 HealthKit 保存与本地笔记保存,均未触碰);未 git commit。

## 截图索引(`_dsh_work/shots/`)

1. `01_jan_grid_light.png` — 最终 clean 构建:首页滚动至日历卡的 2027年1月浅色全屏截图(今日 1/1 圆底、1/2-1/3 红、1/31 不红、农历小字、busy 点、9 项 badge)。
2. `02_weekday_header_divider.png` — 浅色 2x 裁切:标题行 + 周日/周六红列头 + 深褐平日列头 + 极细分割线。
3. `03_busy_dots_topright.png` — 浅色 2x 裁切:1/1 圆外沿点与 1/2 数字右上角点、初二农历、9 日无点对比。
4. `03b_busy_dots_topright_bottom.png` — 浅色 2x 裁切:3/5/20/31 日数字右上点与 31 日调休不红、农历小字。
5. `04_dark_mode.png` — 最终 clean 构建:深色模式日历卡全屏截图(`#E0655C` / `#C9B8A8`)。
6. `05_feb_anchor_verify.png` — 临时 2 月锚点验证(2/5-13 红、2/14 调休不红、2/6 正月;源文件已还原并 clean 重建)。
7. `06_jan_card_light.png` — 浅色日历卡整卡裁切(370×400pt)。
8. `07_jan_card_dark.png` — 深色日历卡整卡裁切。

## 遗留风险 / 说明

1. **跨年数据局限**:节假日/调休仅内嵌 2027 年(附录 A 官方数据);2028 年及以后 `isRestDay` 回退纯周末规则,调休周末不会被识别、法定节假日不会标红。每年国务院办公厅发布次年放假安排后需更新 `CalendarReader.swift:84-126` 的内嵌 JSON(year/holidays/workdays)并重测;来源 URL 与维护说明已写在 `:57-61`。
2. **农历小字可读性**:任务书指定 8pt `.weight(.light)` + 低透明度;实测浅色平日农历对比度约 3.78:1、红日农历约 4.11:1,深色红日农历约 2.83:1,略低于 WCAG AA 4.5:1 小字阈值(深色中国红 token 自身约 3.51:1,为任务书指定 `#E0655C`)。农历为辅助信息且已写入 AX label;若后续需更严格无障碍,可提高农历 opacity 或放大字号,但会偏离本轮"小字低透明"观感。
3. **2 月规则验证方式**:本轮非 2 月,采用临时锚点构建验证后还原;最终工作区与最终二进制仅含当前月逻辑,已通过源文件 hash 与 clean 重建核验,但未在真实 2 月日期下实拍。
4. **静态缓存并发假设**:`LunarCalendarHelper` 的月缓存为静态可变变量,当前在 SwiftUI 主线程 body 中读取且工程设置下 0 warning;若未来切 Swift 6 严格并发检查,建议为 helper 加 `@MainActor` 或改用锁/actor。
5. **busy 点数据来源**:验收用模拟器既有系统节假日日历事件(1/2、1/3、1/5、1/20、1/31),未在本轮执行 seed 或清理;最终源码/二进制无 seed 残留。触控方向仍为原 `NavigationLink` 整格热区(46pt 高,满足 44pt 最小推荐高度)。
6. **卡片增高带来的页面下移**:格高 36→46 后卡片由 339.3pt 增至 400pt,首页可滚动内容整体下移约 61pt;摘要行仍按原 `lineLimit(1)` 截断,属既有行为未改。
