# S7 完成摘要:卡片视觉精修(去 ink 边框 + 双层立体影,全 App 统一)

- 日期:2026-12-28 | 执行:DSH(DeepSeek harness) | 任务书:`docs/tasks/S7_TASK.md`(保持原位)
- 结论:实现 + clean build + 静态确认 + 独立子 agent 只读审计 **PASS(0 Blocker / 0 Major / 0 Minor)**;未 git commit(HEAD 仍 `e46a3b1`);运行时视觉效果待主人晚上真机验收

## 改动(仅 1 个源文件,`+17 / -8`,25 行 diff)

- `ios/DreamLanding/Models/DreamTheme.swift`:
  - 新增 `DreamTheme.shadowAmbient` / `DreamTheme.shadowContact`(`DreamTheme.swift:36-46`),light/dark 色值与 `StoryView.swift:33-40` 的 `StoryPalette` 逐分量全等(直接抄色值,未 import)
  - `SketchCardModifier`(`DreamTheme.swift:349-371`):删除 `.overlay(...stroke(strokeColor, lineWidth: strokeWidth))` 描边与旧单影 `.shadow(color: Color.black.opacity(0.035), radius: 8, x: 0, y: 3)`;删除内部 `strokeColor`/`strokeWidth` 属性;在 `clipShape(RoundedRectangle(cornerRadius:style: .continuous))` 之后挂两层影:
    - `.shadow(color: DreamTheme.shadowAmbient, radius: 18, x: 0, y: 10)`
    - `.shadow(color: DreamTheme.shadowContact, radius: 3, x: 0, y: 1.5)`
  - 保留 `CrayonPaperFill` 彩铅纸纹、`PencilHatchTexture` 铅笔排线、`fillColor` 马卡龙填充、`cornerRadius`(sketchCard 默认 22 / bentoCard 默认 24,调用处显式值不变)、continuous 圆角;纸纹/排线仍在 clip 内、影在 clip 外(与 `StoryGlassCardModifier` 同挂法)
  - 描边参数取舍:`SketchCardModifier` 内部 `strokeColor`/`strokeWidth` 已清理;`bentoCard(color:cornerRadius:border:)` 的 `border` 参数保留签名兼容但不再参与绘制(静态 grep 全部 28 处 bentoCard 调用均未传 `border:`);`inkBorder` 色定义本身保留供小控件使用
- 未改动:`paperBackground` 底色、`StoryView.swift`(StoryPalette/StoryGlass 体系)、`server/`、业务逻辑/网络请求、`*.bak_*` 备份、pbxproj/entitlements/Info.plist;`ios/` 下未新增任何文件/未新增 Swift 文件;未 git commit

## 验证结果

- **clean build**:在 `ios/` 执行
  `xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination "generic/platform=iOS Simulator" -derivedDataPath /tmp/dl_dd_s7 CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build`
  → **BUILD SUCCEEDED**(exit 0,0 error);既有 warning 基线 36 行/9 条(PickupCodeParser 3、ShiftOCRParser 3、SignalCollector 2、SettingsView Map 1)未新增;`DreamTheme.swift` 0 warning
- **静态 grep**:
  - 调用处:`sketchCard(` 8 处 + `bentoCard(` 28 处 = 36 处,分布于 7 个 View 文件(HomeView/ParcelsView/PeriodsView/ShiftsView/SmartHomeView/TodosView/WeatherView),调用处 0 改动(`git diff` 仅 `DreamTheme.swift`)
  - `SketchCardModifier` 内已无 `strokeBorder`/`stroke`/`overlay`/`inkBorder` 描边;含双层 shadow 参数 `18/0/10` 与 `3/0/1.5`;旧 `opacity(0.035)` 已消失
  - `git diff -- server/` 0 行;无网络请求/POST 新增;`*.bak_*`、pbxproj、entitlements、Info.plist diff 均为 0;HEAD 仍 `e46a3b1`
- **独立子 agent 只读审计**(全新 session,未参与实现,全程只读/无网络/未 commit):对照 5 条红线 + 视觉参数逐值核对 + 调用处与逻辑无变化 + 构建日志核对 → **PASS,0 Blocker / 0 Major / 0 Minor**
  - 审计低风险提示(均非缺陷):`bentoCard.border` 保留但静默忽略(符合任务书允许的兼容方案);阴影色值按任务书手工复制(不 import StoryView,后续若 StoryView 调色需同步);真机双层影观感无法由静态/编译证明;29 处小控件 inkBorder 描边留给主人真机后裁决
- **诚实边界**:本环境无模拟器运行时,未做运行时截图,双层立体影实际观感(暖杏米白纸底 / 深色模式)待主人真机验收;本次未实弹任何 POST。

## 小控件 `.stroke(DreamTheme.inkBorder)` 清单(本次只列不改,共 29 处)

- `ios/DreamLanding/Views/PeriodsView.swift:167`(Capsule)
- `ios/DreamLanding/Views/SettingsView.swift:75`(Capsule)
- `ios/DreamLanding/Views/TodosView.swift:68,77`(Capsule)
- `ios/DreamLanding/Views/HomeView.swift:157`(Circle)、`:264`(Capsule)
- `ios/DreamLanding/Views/ParcelsView.swift:193,296,312,339,505`(Capsule;505 为 `isSelecting ? terracotta : inkBorder`)、`:381`(RoundedRectangle 16 continuous)
- `ios/DreamLanding/Views/GaiaNavigation.swift:115`(Circle)、`:150`(RoundedRectangle 18 continuous overlay)、`:193`(Capsule)、`:222`(Circle)、`:254`(RoundedRectangle 24 continuous overlay)
- `ios/DreamLanding/Views/SmartHomeView.swift:210,298,487,997`(Capsule + `inkBorder.opacity(0.6)`)、`:312`(Capsule + `opacity(onCount > 0 ? 0 : 0.6)`)、`:905`(Capsule + `opacity(item.on ? 0 : 0.6)`)、`:919`(Capsule + `opacity(!item.on ? 0 : 0.6)`)
- `ios/DreamLanding/Views/ChatView.swift:352`(Capsule)
- `ios/DreamLanding/ContentView.swift:170`(UnevenRoundedRectangle 圆角 14)、`:224,302`(Circle)、`:325`(RoundedRectangle 18 continuous,`isSelected ? inkPrimary.opacity(0.35) : inkBorder`,lineWidth `isSelected ? 1.2 : 1`)
- 非 stroke 的 `inkBorder` 引用(同样未改):`PeriodsView.swift:218`、`TodosView.swift:147`(Divider overlay)、`SmartHomeView.swift:877`(.fill 三元)、`ContentView.swift:278`(.fill)、`DreamTheme.swift:380`(bentoCard 默认参数,仅保留签名)
- 备注:`SketchIconBadge` 实际使用 `inkPrimary` 描边(`DreamTheme.swift:405,407`),不属于 inkBorder 调用点,未改动。

## 文件清单

- 修改 `ios/DreamLanding/Models/DreamTheme.swift`(+17/-8)
- 新增 `docs/tasks/S7_DONE.md`(本摘要,任务书要求文档产出,非 App 源文件)
- 修改 `progress.md`(追加 S7 段)、`task_plan.md`(追加 S7 段 + Current Phase 更新)
- 任务书 `docs/tasks/S7_TASK.md` 保持原位未改
- 未改 `server/`、`StoryView.swift`、pbxproj/entitlements/Info.plist、`*.bak_*`;未新增 Swift 文件;未 git commit

## 收尾

- `/tmp` 下 S7 自建构建产物与日志(`/tmp/dl_dd_s7`、`/tmp/s7_build.log`、`/tmp/s7_dsh.log`)已清理,工作区无调试文件残留。
