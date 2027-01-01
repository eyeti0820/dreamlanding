# S22 独立审计报告:首页日历卡美化

- 被审对象:`docs/tasks/S22_DONE.md`、工作区相对基线 `7209876` 的改动
- 审计范围:`docs/tasks/S22_TASK.md` W1-W6 与红线、附录 A 节假日数据、附录 B 基线源码
- 审计方式:只读代码与 diff;独立 Swift/Python 复算节假日、农历、对比度;独立 clean `xcodebuild`;独立安装构建产物到 iPhone 18 Pro 模拟器复核截图与 AX
- 审计结论:**PASS_WITH_RISKS**(7 项必查全部通过,无红线违规、0 error;存在深色红色对比度与年度数据等非阻断风险,详见 §8)
- 审计结束时 HEAD 仍为 `7209876`,未 git commit;源码零改动,仅新增本报告

## 1. 必查项总览

| # | 必查项 | 结论 | 关键证据 |
|---|---|---|---|
| ① | 节假日 JSON 与附录 A 逐条一致(29 休 / 5 班) | ✅ 通过 | 解析附录 A 与 `CalendarReader.swift:84-127` 内嵌 JSON,`dict` 完全相等;29+5 条、无重复、无交集 |
| ② | `isRestDay` 逻辑与颜色优先级 | ✅ 通过 | `CalendarReader.swift:258-263` 公式逐字符合;`HomeView.swift:871-873` 今天 > 红 > 墨;实机 1/31、2/14 不红 |
| ③ | 农历 helper 正确性 | ✅ 通过 | 独立 Swift 复算 2027-01-01=廿四、2027-02-06=正月;2027 全年 365 天 0 失配;月名 12/1 个起始日全对 |
| ④ | 双态色 token 与 dark 对比度 | ⚠️ 通过(有风险) | 色值精确命中;深色红字 `#E0655C` 在渲染卡底约 3.23:1~3.51:1,低于 WCAG AA 4.5:1 |
| ⑤ | 红线(只读 EK/无新增/不改 pbxproj/server 零改动/无临时代码) | ✅ 通过 | 仅 3 个既有 Swift 文件改动;pbxproj/server/SignalCollector/SyncScheduler 零 diff;无 EK 写调用;源码与二进制无 seed/临时锚点 |
| ⑥ | 独立重跑 `xcodebuild` 0 error | ✅ 通过 | fresh derivedDataPath clean build `BUILD SUCCEEDED`;0 error;9 条既有诊断,改动文件 0 warning |
| ⑦ | 抽查 `_dsh_work/shots` 与实物一致 | ✅ 通过 | 逐张核对 01/02/03/03b/04/05;独立装机复拍浅/深色与 AX 一致 |

## 2. 改动范围与红线核验

- `git diff --numstat 7209876`:`DreamTheme.swift +12/-0`、`CalendarReader.swift +111/-0`、`HomeView.swift +139/-20`,合计 `+262/-20`,与 DONE 声明一致;`git diff --check` 无空白错误。
- 工作区仅 3 个已跟踪源码文件被修改;未跟踪新增仅 `docs/tasks/S22_TASK.md`(任务输入)与 `docs/tasks/S22_DONE.md`(交付报告);`ios/`、`server/` 下无新增源码/资源文件。
- `git diff --quiet 7209876 -- server ios/DreamLanding.xcodeproj/project.pbxproj ios/DreamLanding/Info.plist ios/DreamLanding/Services/SignalCollector.swift ios/DreamLanding/Services/SyncScheduler.swift` 为空:上述路径全部零改动。
- EventKit 只读:`CalendarReader.swift:203` 持有 `EKEventStore`,仅调用授权查询/请求(`:217-218,307-316`)、`predicateForEvents`/`events(matching:)`(`:345-346`)、`predicateForIncompleteReminders`/`fetchReminders`(`:476-478`);全文件无 `store.save/remove/commit`。`SignalCollector.swift` 未改动(其 `healthStore.save` 为既有 HealthKit 保存,不在 EK)。
- 临时代码残留:源码 grep `S22_SEED|DL_SEED_CALENDAR|S21_SEED|anchorComponents|refreshAnchorComponents|#if DEBUG` 均 0 命中;`monthAnchor` 仅在 `CalendarReader.swift:214-216`(init,`Date()` 当月)与 `:295`(refresh,`now` 当月)赋值,无硬编码 2 月锚点。fresh build 的 `DreamLanding.debug.dylib` strings 对上述 seed/锚点标记 0 命中。

## 3. ① 节假日 JSON 与附录 A 核对

用 Python 分别解析 `S22_TASK.md` 附录 A JSON 与 `CalendarReader.swift:84-127` 多行字符串:两者结构、字段、顺序完全相等。

- 节假日 **29** 条:元旦 01-01~01-03(3);春节 02-05~02-13(9);清明节 04-03~04-05(3);劳动节 05-01~05-05(5);端午节 06-09(1);中秋节 09-15(1);国庆节 10-01~10-07(7)。日期与 `name` 均与附录 A 逐条一致。
- 调休上班 **5** 条:2027-01-31(周日)、2027-02-14(周日)、2027-05-08(周六)、2027-09-26(周日)、2027-10-09(周六)。均落在周末,与节假日集合无交集,无重复日期。
- 注释含来源与维护说明:`CalendarReader.swift:57-61` 写明国办发明电〔2026〕10号、gov.cn URL 与"每年…更新一次"维护要求;`:130-152` 使用 `JSONDecoder` + `en_US_POSIX` + `yyyy-MM-dd` + `.current` 解析后全部 `startOfDay` 归一,`:210-212` init 预热一次。`year/source` 被解码但未参与逻辑,不影响判定。

## 4. ② `isRestDay` 逻辑与颜色优先级

- `CalendarReader.swift:258-263` 实现与任务书公式一致:
  `holidays.contains(day) || (Calendar.current.isDateInWeekend(day) && !workdays.contains(day))`,入参 `startOfDay` 归一。
- 独立 Swift 复算关键日期:2027-01-02/01-03 休、01-04 班、01-30 休、**01-31 周日调休班不红**、02-05/02-13 休、**02-14 周日调休班不红**、05-08/09-26/10-09 均不红、2028-01-01(周六)按回退规则为休、2028-01-03(周一)为班。调休周末被 `!workdays.contains` 正确排除。
- 颜色优先级:`HomeView.swift:871-873` 为 `isToday ? .white : (isRest ? calendarFestivalRed : bentoInkText)`,视觉与实机一致:1/1 今天且为节假日仍白字+terracotta 圆底,1/2-1/3 红,1/31 墨色。
- 农历小字颜色 `HomeView.swift:874-876`:休息日红 `.opacity(0.82)`,平日 ink `.opacity(0.58)`;今日圆底场景下农历仍按 `isRest` 取红(1/1 显示红调"廿四"),符合"红日农历可随红但降透明",任务仅对数字规定今天优先级。
- 年外回退已在 `CalendarReader.swift:59-61,256-257,262` 与 `S22_DONE.md:113` 注明;2028 起只按周末判定。

## 5. ③ 农历 helper 独立复算

- 实现位置 `HomeView.swift:941-1003`(private enum 位于 `HomeView.swift` 内,未新增文件)。`Calendar(identifier: .chinese)`、`Locale("zh_CN")`、`.current` 时区;`dayFormatter "d"` + 1 基映射 `[初一…三十]`;`day == 1` 改用 `monthFormatter "MMMM"`;三个实例均为 `static let`;整月结果缓存 `[Date: String]` 以 `startOfDay` 为键、以 `monthStart` 为缓存锚点(`:973-992`),不在逐帧重算。
- 独立 Swift 脚本复算(Asia/Shanghai,与模拟器一致):
  - 2027-01-01 → `d=24` → **廿四**;2027-01-08 → 腊月初一 → **腊月**(不是"冬月");2027-02-05 → 廿九;2027-02-06 → 正月初一 → **正月**;2027-02-14 → 初九。
  - 2027-01-01~12-31 全年 365 天与 `Calendar(.chinese)` 组件逐日对照,0 失配;年内 13 个农历月初一全部正确显示 `腊月/正月/二月/…/十月/冬月`,无 `Int()` 解析失败回退。
- 模拟器 AX 复核(独立构建装机后):`1日，今天，有日程，农历廿四`、`2日，有日程，农历廿五`、`8日，农历腊月`、`31日，有日程，农历廿四` 等与代码一致。
- 文档小瑕疵:`S22_DONE.md:58` 写"01-08 = 腊月(冬月初一)",实际是**腊月初一**(代码与截图均显示"腊月");仅报告笔误,不影响实现。

## 6. ④ 双态 token 与对比度

- `DreamTheme.swift:134-138` `calendarFestivalRed`:light `(0.694,0.137,0.110)` = `#B1231C`(精确),dark `(0.878,0.396,0.361)` = `#E0655C`;`:140-144` `calendarWeekdayBrown`:light `(0.290,0.204,0.165)` = `#4A342A`,dark `(0.788,0.722,0.659)` = `#C9B8A8`。写法沿用 `Color(UIColor { traits in ... })` 与同文件既有注释风格。
- 像素核验:最终截图 `01/06` 精确命中 `#B1231C` **3798** px、`#4A342A` **1024** px;`04/07` 精确命中 `#E0655C` **3520** px、`#C9B8A8` **1024** px。我的独立 fresh 构建装机实拍结果完全相同(浅色 3798/1024,深色 3520/1024)。
  - 注:`S22_DONE.md:38` 称浅色命中 3869/1087 px,与最终截图及独立复拍均不一致(多报 71/63 px,约 1.8%/6%);深色数字一致。属报告精度问题,不影响视觉验收结论。
- 对比度(WCAG 相对亮度,独立计算;背景取实际渲染卡面像素):

| 组合 | 取样底色 | 对比度 | 判定 |
|---|---|---|---|
| light 褐 `#4A342A` / 卡底 | `#EFE4D9`(命中像素)/ 中位 `#ECDFD3` | **9.24:1 / 8.85:1** | AA 通过 |
| light 红 `#B1231C` / 卡底 | 同上 | **5.36:1 / 5.14:1** | AA 通过 |
| dark 褐 `#C9B8A8` / 卡底 | `#3C3631`(DONE 取样)/ 中位 `#433B35` | **6.18:1 / 5.69:1** | AA 通过 |
| dark 红 `#E0655C` / 卡底 | 同上 | **3.51:1 / 3.23:1** | **低于 AA 4.5:1**(小字) |
| light 农历 ink .58 | `#EFE4D9` / 中位 | 3.76:1 / 3.71:1 | 低于 AA(辅助小字) |
| light 农历 red .82 | `#EFE4D9` / 中位 | 4.11:1 / 3.97:1 | 红日接近/略低于 AA |
| dark 农历 red .82 | `#3C3631` / 中位 | **2.83:1 / 2.64:1** | 低于 AA |

- 结论:颜色实现与任务指定值一致,DONE 的对比度数字可在其取样底色上复现;但深色红字(11pt caption2 粗体列头、13pt footnote 粗体数字)处于 3.2~3.5:1,未达 WCAG AA 小字 4.5:1;深色红日农历更低(约 2.6~2.8:1)。任务书指定深色红 ≈`#E0655C`,DONE 风险清单 `:114` 已披露,判为**非阻断风险**而非规格违背。

## 7. ⑤⑥⑦ 构建、模拟器与截图复核

### 构建(独立重跑)
- 命令(独立 derivedDataPath,未复用 S22 的 `_dsh_work/dd`):
  ```
  xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
    -derivedDataPath _dsh_work/s22_audit_dd \
    OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
  ```
- 结果:`** BUILD SUCCEEDED **`,**error 0**;日志 `_dsh_work/s22_audit_build.log`。warning 19 行 = 9 条既有诊断(PickupCodeParser×3、ShiftOCRParser×3、SignalCollector×2、SettingsView×1,均位于未改动文件)+ Widget `not stripping binary because it is signed` 提示;`DreamTheme.swift`/`CalendarReader.swift`/`HomeView.swift` **0 warning**。

### 模拟器与截图
- iPhone 18 Pro(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`)为 Booted;独立构建产物安装、启动成功。
- 交付截图 `_dsh_work/shots/` 8 张齐全;抽查 01/02/03/03b/04/05/06/07:
  - 01/06:2027年1月、1/1 terracotta 圆+白字+圆外沿 busy 点、1/2-1/3 红、1/31 周日墨色且带点、1/8"腊月"、农历小字齐整、9 项 badge;独立 fresh build 复拍(浅色)像素命中与 01 一致。
  - 02:日/六列头红、一~五深褐、下方 0.5pt 浅分割线、标题行未改。
  - 03/03b:busy 点在数字右上角(1/1 在圆外沿),1/2/3/5/20/31 有点、9 无点,31 不红。
  - 04/07:深色模式红/褐 token 精确命中,布局与浅色一致。
  - 05:临时 2 月锚点验证图显示 2027年2月,2/5-2/13 全红、2/14 周日墨色不红、2/6"正月";当前源码无锚点覆盖,fresh build 启动即为 2027年1月,证明临时改动已还原。
- AX(fresh build,AXe `describe-ui`):`home-calendar-card`、`home-calendar-header` 存在;日期标签含 `1日，今天，有日程，农历廿四`、`2日，有日程，农历廿五`、`8日，农历腊月`、`31日，有日程，农历廿四` 等,满足 a11y 追加农历要求。
- 7 月/8 月等其它月份的 29/5 规则未逐月实拍,但由 JSON 精确一致 + 公式 + 独立 Swift 复算覆盖;2 月规则已由截图 05 与独立逻辑复算双重验证。

## 8. 问题与风险清单

| 级别 | 问题 | 证据 | 影响/建议 |
|---|---|---|---|
| **风险(中)** | dark 红 token 对比度低于 WCAG AA 小字阈值 | `DreamTheme.swift:134-138`;实际渲染卡底 3.23:1~3.51:1;`S22_DONE.md:38,114` | 任务指定 `#E0655C` 近似值,DONE 已披露;若后续强调无障碍,可略提亮 dark 红或增大列头/数字字号 |
| **风险(低)** | 农历小字对比度低(light 约 3.7:1、dark 红日约 2.6~2.8:1) | `HomeView.swift:874-876,899-903`;`S22_DONE.md:114` | 8pt light + 低透明度是任务指定观感;信息为辅助且已入 AX,可接受;后续可微调 opacity |
| **风险(低)** | 节假日数据仅覆盖 2027,跨年后回退纯周末 | `CalendarReader.swift:57-61,256-262`;`S22_DONE.md:113` | 2028 起法定节假日/调休周末不会标红;需每年按注释更新内嵌 JSON |
| **风险(低)** | 2 月规则通过临时锚点构建验证,未在真实 2 月日期实拍 | `S22_DONE.md:96,115`;源码无锚点残留(`CalendarReader.swift:214-216,295`) | 源码与最终二进制已还原并由独立构建确认;属可接受的验证方式局限 |
| **风险(低)** | `LunarCalendarHelper` 静态可变缓存未标 `@MainActor` | `HomeView.swift:973-974`;`S22_DONE.md:116` | 当前 Swift 模式 0 warning、仅在主线程 body 访问;切 Swift 6 严格并发时需处理 |
| **文档(轻微)** | DONE 称 2027-01-08 为"腊月(冬月初一)" | `S22_DONE.md:58` | 实为**腊月初一**;代码/截图/独立复算均正确,建议改报告文字 |
| **文档(轻微)** | DONE 浅色像素命中数 3869/1087 与最终截图不符;对比度未注明取样底色 | `S22_DONE.md:38`;最终截图/独立复拍均为 3798/1024 | 深色数字 3520/1024 一致;对比度数值基于 `#EFE4D9`/`#3C3631` 取样,卡面中位底色下略低;建议报告注明取样点 |

## 9. 最终结论

**PASS_WITH_RISKS**

- W1-W6 功能与文档全部落实且与任务书一致:星期头双态色/动态周首、0.5pt 分割线、数字加粗 + 农历小字 + busy 点右上、2027 官方 29 休 5 班数据与 `isRestDay`、今天 > 红 > 墨优先级、a11y 追加农历、本月缓存复用。
- 红线全部通过:仅改 3 个既有 Swift 文件;pbxproj/server/SignalCollector/SyncScheduler 零改动;EventKit 只读;无 seed/临时锚点残留;未 git commit。
- 独立 clean build 0 error;独立装机复拍与交付截图、AX 一致;农历与节假日逻辑经独立脚本复核无误。
- 扣分项仅为非阻断风险与报告精度问题:深色红字 3.2~3.5:1 低于 WCAG AA、农历小字对比度偏低、年度数据需维护、DONE 两处笔误/数字不一致。建议交付时可接受,但应在后续迭代关注深色可读性与年度数据更新。
