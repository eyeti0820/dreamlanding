# S13 独立审计报告

- 日期: 2026-12-29
- 角色: 独立审计（未参与编写，怀疑姿态逐项复核）
- 审计对象: `git diff` 全部未提交改动（HEAD=`492e158`，5 个文件，+104/−22）+ 未跟踪 `docs/tasks/S12_TASK.md`、`docs/tasks/S13_TASK.md`、`docs/tasks/S13_AUDIT.md`
- 方式: 只读静态复核 + 独立 clean build（新 derivedData）；未修改任何仓库源码（仅写本报告）、未 `git add/commit/checkout`、未操作模拟器/DeviceHub
- 仓库状态复核: `git diff --cached` 为空；`git diff --check` 无空白/冲突问题；`server/`、`*.xcodeproj`、`Info.plist`、`*.storyboard` 均无 diff；改动仅 DreamTheme / SignalCollector / HomeView / MomentsView / SettingsView 5 文件

## 1. 逐项结论表

| 项 | 结论 | 一句话证据 |
|---|---|---|
| A1 | ✅ | `SignalCollector.swift:467-473` company 分支匹配链严格为 `category=="company"` → 名含「公司」→ 名含「单位」→ 首个 `!isHome` 启用围栏（均取自 `enabledSortedFences`），空名兜底文案 L473 已改「单位」。 |
| A2 | ✅ | `manualPlaceFenceLocation`（`SignalCollector.swift:478-481`）直接复用 `manualPlaceMatch`，无第二份匹配逻辑，不存在分叉。 |
| A3 | ✅ | `SignalCollector` 类 `@MainActor`（L9）；`refreshPlaceLabel()`（L444-446）同步调用一次 `resolvePlaceSemantic()`（L420-441 仅读围栏/定位、写 `currentPlaceLabel` @Published，无 IO/网络/上报副作用），未 spawn Task/定时器，无刷屏风险。 |
| A4 | ✅ | 全仓库 `setManualPlaceMode(` 仅定义 `DreamConfigStore.swift:106` + 3 处调用，3/3 均已紧跟 `refreshPlaceLabel()`：`HomeView.swift:139-141`、`HomeView.swift:169-171`、`SettingsView.swift:254-256`（无遗漏调用点）。 |
| A5 | ✅ | `buildAndSendReport`（任务书称 `collectAndReport`）`SignalCollector.swift:266-268`：手动档 `manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location`，自动档保持原式；`reverseGeocodeCurrent` L806-812 同型分支 + `guard let loc`。 |
| A6 | ✅ | `DreamConfigStore.swift:1-2` 仅 `import Foundation` / `WidgetKit`，文件内无 `SignalCollector` 引用，本 diff 对 DreamConfigStore 零改动（无循环依赖）。 |
| B1 | ✅ | 三态互斥成立：`isHomePlaceFixed`/`isCompanyPlaceFixed`（`HomeView.swift:128-134`），home chip L139 `.home↔.auto`（`.company` 时点按切 `.home`），company chip L169 `.company↔.auto`，两 chip 全未选中即 `.auto`；点已选中项切回 `.auto`。 |
| B2 | WARN | chip 胶囊尺寸/内距/图标字号与 `homeQuickChip` 一致、单行高度正常；但 `topHeader` 静态理想宽 369pt（标题 179 + 两 chip 60/58 + 刷新钮 40 + 4×8 间距），iPhone 17 Pro 内容宽 402−32=370pt 仅剩约 1pt；≤393pt 屏宽或放大字体时标题折行、头部高度 47→77pt（无 `lineLimit` / `minimumScaleFactor` / `layoutPriority` 保护）。详见 W1。 |
| B3 | ✅ | 两 chip 状态来自 `@ObservedObject config.manualPlaceMode`（`HomeView.swift:4,129,133`）；点击走 `setManualPlaceMode` → `@Published manualPlaceMode` didSet 写 `dl_manual_place_mode`（`DreamConfigStore.swift:26-28,106-109`），与 Settings Picker 同一持久化键，写入/读取一致。 |
| C1 | ✅ | `MomentsView.swift:502-514` env 判定写在 ViewBuilder 内，渲染时求值；未设置时 `if` 不成立、overlay 为空视图，不参与尺寸/布局（meBadge 尺寸与改前一致）。 |
| C2 | ✅ | 诊断 overlay 仅挂在 `meBadge`（L502）上：`ZStack(alignment:.topTrailing)` 内 `Rectangle().stroke(Color.red, lineWidth: 2)` + 9pt 黄字「测」，`.allowsHitTesting(false)`，未触碰封面其他元素；meBadge 本体 L480-501 未改。 |
| S12 | ✅ | 实际 S12_TASK 为「主页彩卡纸边 rim + meBadge 改 overlay」：`DreamTheme.swift:366,382-398,410` 新增 `paperRim` 默认 false 且仅在 true 时绘制；HomeView 10/10 处 `bentoCard` 加 `rim: true`、其他 View 0 处；`MomentsView.swift:406-410` 按指定修法把 meBadge 移入 `.clipped()` 后的 `.overlay(alignment:.bottomTrailing)`；无颜色/阴影数值或业务逻辑误伤。注：审计书 §2 所称「阴影加深/底色调整」与 S12_TASK 实际内容不符，以任务书为准，diff 中无此类改动（INFO I2）。 |
| 构建 | ✅ | 独立 clean build **BUILD SUCCEEDED**，0 error；warning 去重后 9 条，全部为既有 warning（file:line 与执行者自述一致，新增行零 warning）。命令与日志见下。 |

### 构建复验记录

```
cd ios && xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s13_audit \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```

- 结果: `** CLEAN SUCCEEDED **` / `** BUILD SUCCEEDED **`，EXIT=0
- 日志: `/tmp/dl_s13_audit_build.log`（2054 行）
- warning（按唯一 file:line 去重共 9 条，无新增）:
  - `PickupCodeParser.swift:3:1`、`:58:25`、`:58:42`
  - `ShiftOCRParser.swift:3:1`、`:164:25`、`:164:42`
  - `SignalCollector.swift:556:33`（既有 `workoutTypeLabel` 隔离）、`:784:51`（既有 `authorized` 弃用）
  - `SettingsView.swift:867:21`（既有 Map 弃用；S13 仅在其上方 +1 行，原 866 行号顺移）
- 新增/改动行（HomeView chip、MomentsView 调试 overlay、SignalCollector 新逻辑）均零 warning。

## 2. FATAL / WARN 汇总

### FATAL

无。

### WARN

**W1 [WARN] B2 头部排版小屏/大字体余量为 0，标题会被挤压折行**
- 位置: `ios/DreamLanding/Views/HomeView.swift:196-232`（`topHeader`；chip 定义 L136-194，页面左右内距 L86 `.padding(.horizontal, 16)`）
- 证据（静态量测，SwiftUI 同字体显式尺寸在宿主实测）: 标题 VStack 理想宽 179pt（「DreamLanding」26pt bold rounded 178-179pt）、`homeQuickChip` 60×26pt、`companyQuickChip` 58×27pt、刷新按钮 40pt、HStack 默认 8pt 间距 ×4 = 32pt，合计固定理想宽 **369pt**。iPhone 17 Pro（DL-Avatar-Test 设备类型，402pt）内容宽 `402−32 = 370pt`，仅余约 **1pt**；若图标/字体平台度量有 1-2pt 偏差即触界。
- 复现路径: 375pt 宽设备（iPhone SE 3 / 13 mini，均在 iOS 17 目标支持范围）或 393pt 设备，或任意设备调大动态字体（问候语 `.caption` 随 Dynamic Type 缩放）：内容宽 343/361pt < 369pt，SwiftUI 压缩左侧标题 VStack，「DreamLanding」折成两行，`topHeader` 高度实测由 47pt 涨到 **77pt**（+30pt），头部明显被挤压；代码无 `lineLimit`、`minimumScaleFactor`、`layoutPriority` 或让 chip 换行的保护。
- 备注: 主测 iPhone 17 Pro 402pt 下静态可勉强单行通过，与梅菲斯特 §6 实测不冲突，但属真实边界风险，建议下轮收紧透明间距/title 自适应或小屏验证。

**W2 [WARN] 无定位缓存时切回「自动」，地点标签仍滞留旧手动值（refresh 未闭环）**
- 位置: `ios/DreamLanding/Services/SignalCollector.swift:429-431`（`resolvePlaceSemantic` 无定位早退不赋值）、`:444-446`（`refreshPlaceLabel`）、`:915-917`（手动档 `didUpdateLocations` 提前 return，`lastLocation` 不更新）
- 说明: `refreshPlaceLabel()` 已按任务书同步执行，但 `resolvePlaceSemantic()` 在 `.auto` 且 `lastLocation ?? locationManager.location` 均为 nil 时直接 `return ("no_data", "未定位", false)`，不写 `currentPlaceLabel`；手动档期间 GPS 回调又被 L915 静音，缓存不刷新。因此「切回自动即时刷新」仅在有定位缓存时生效，无缓存时旧手动标签保留；有缓存时也可能先显示进入手动档前的旧位置，直到下一次 GPS 回来。
- 复现路径: 模拟器/真机仅配 [家 + 任意非 home 围栏]、无定位缓存（或拒绝定位），点主页「单位」→ 标签变「单位/围栏名」→ 再点「单位」（或 Settings 切「自动」）→ `mode=auto` 但标签仍为旧「单位/围栏名」不消失。执行者 §6.2 步骤 4 实测「保持字节大厦」并已在 `s13_done.md §5` 披露，属既有 no_data 早退行为、非本次回归，但这是主人「切回自动标签即时刷新」诉求在无 GPS 场景的残留缺口，特此列 WARN（非阻断）。

### INFO

- **I1**: 审计书/执行者自述把 `SignalCollector.swift:266` 所在函数称为 `collectAndReport`，实际符号名为 `buildAndSendReport`（L251）；改动位置与顺序正确，仅命名出入；全仓库无 `collectAndReport` 符号。
- **I2**: 审计书 §2 称 S12 为「阴影加深/底色调整」，但未跟踪的 `docs/tasks/S12_TASK.md` 定义 S12 为「纸边 rim + meBadge overlay 修复」；对照 diff 严格符合 S12_TASK，未改任何颜色/阴影常量（S11 阴影加深已在 HEAD `492e158`）。
- **I3**: 备份核对通过：`_dsh_work/backup/s13_*.swift` 与当前文件 diff 仅含 4 文件（SignalCollector/HomeView/MomentsView/SettingsView）的 S13 预期改动；`s12_HomeView` 53163B（10:32）→ `s13_HomeView` 53273B（11:13）差值正好为 10 处 `, rim: true`（10×11B），增量链干净；s13 备份（11:13:17）早于四处文件改动（11:13:24-11:13:31）。
- **I4**: 按红线本审计未重跑模拟器 UI（DeviceHub 占用）；`s13_done.md §6` 的模拟器矩阵仅作参考，GPS 自动档/真机定位与 meBadge 调试钩子仍需真机验收。
- **I5**: `building.2` / `building.2.fill` 已独立核对 `/System/Library/CoreServices/CoreGlyphs.bundle/Contents/Resources/name_availability.plist`：均存在，标注 2020（iOS 14+），S13 目标 iOS 17 安全。

## 3. 总结论

**PASS with warnings**（0 FATAL；2 条非阻断 WARN：小屏/大字体头部空间仅剩约 1pt 会折行、无 GPS 缓存时切回自动标签滞留旧值；构建独立复验 BUILD SUCCEEDED 且 9 条 warning 全为既有，三项改动与 S12 均按任务书落地、无越界修改）。

真机验收一句话：**真机先在设置/主页来回切「在家 / 单位 / 自动」，确认标签即时变化且无 category、无「公司」字样的围栏也能被「单位」命中（再看服务端上报坐标是否来自围栏中心），顺带在小屏或放大字体下瞄一眼头部标题是否折行，最后用 `DL_DEBUG_BADGE=1` 冷启一次确认朋友圈封面右下 meBadge 红框「测」即可。**
