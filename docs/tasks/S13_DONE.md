# S13 完成报告：定位手动档修复 + 主页「单位」chip + meBadge 诊断钩子

- 日期: 2026-12-29
- 基线: HEAD=492e158；开始前 `git status --porcelain` 已存在 S12 未提交改动（DreamTheme.swift / HomeView.swift / MomentsView.swift）与未跟踪的 S12/S13 任务书；本单未触碰 S12 改动
- 执行: DSH headless
- 结论: 三项（含选修③）全部完成；clean build **BUILD SUCCEEDED**，warning 与基线一致（9 条，均既有）；未 `git add` / 未 `git commit`

## 1. 备份

改前备份到 `_dsh_work/backup/`（`s13_` 前缀）。任务书列出的 3 个文件之外，因改动②要求必须补 `SettingsView` 的 `setManualPlaceMode` 调用点，额外备份了 SettingsView：

- `_dsh_work/backup/s13_SignalCollector.swift`
- `_dsh_work/backup/s13_HomeView.swift`
- `_dsh_work/backup/s13_MomentsView.swift`
- `_dsh_work/backup/s13_SettingsView.swift`（额外）

## 2. 改动摘要（file:line，行号为改动后）

### 任务①：定位手动档修复（`ios/DreamLanding/Services/SignalCollector.swift`）

1. **放宽 `.company` 围栏匹配** — L467-473 `manualPlaceMatch` company 分支：
   ```swift
   case .company:
       let fences = enabledSortedFences
       guard let fence = fences.first(where: { !$0.isHome && $0.category == "company" })
           ?? fences.first(where: { !$0.isHome && $0.name.contains("公司") })
           ?? fences.first(where: { !$0.isHome && $0.name.contains("单位") })
           ?? fences.first(where: { !$0.isHome }) else { return nil }
       return (Self.nonEmptyName(fence.name) ?? "单位", false, fence.latitude, fence.longitude)
   ```
   - 优先级：`category == "company"` → 名字含「公司」→ 名字含「单位」→ 兜底第一个非 home 启用围栏（均在 `!$0.isHome` 前提下）。
   - 空名兜底文案「公司」→「单位」。
   - 已核实 `manualPlaceFenceLocation`（L478-481）直接复用 `manualPlaceMatch`，无第二份匹配逻辑，自动受益。
2. **切换后即时重算标签** — L443-446 新增公开方法：
   ```swift
   /// 手动地点模式切换后即时重算地点标签（同步纯计算，不触发 IO/上报）
   func refreshPlaceLabel() {
       _ = resolvePlaceSemantic()
   }
   ```
   - `SignalCollector` 本身已是 `@MainActor`（L9），方法同步执行于主线程；未额外起 `Task`，无任务堆积。
   - 已核实 `resolvePlaceSemantic`（L420-441）无 IO/请求/上报副作用：仅读 `enabledSortedFences`、`manualPlaceMode`、`lastLocation`/`locationManager.location`（属性读取），仅写 `currentPlaceLabel`（@Published）；纯同步计算。
   - 全仓库 `setManualPlaceMode(` 调用点（grep 仅 2 处，均在调用侧补 `collector.refreshPlaceLabel()`）：
     - `ios/DreamLanding/Views/HomeView.swift:139-141`（homeQuickChip）
     - `ios/DreamLanding/Views/HomeView.swift:169-171`（新增 companyQuickChip）
     - `ios/DreamLanding/Views/SettingsView.swift:254-256`（地点识别 Picker）
   - 未让 `DreamConfigStore` import `SignalCollector`（该文件本单零改动）。
3. **手动档上报坐标优先围栏中心**：
   - `SignalCollector.swift:265-268` `collectAndReport`：
     ```swift
     let reportLocation: CLLocation? = DreamConfigStore.shared.isManualPlaceActive
         ? (manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location)
         : (lastLocation ?? locationManager.location ?? manualPlaceFenceLocation())
     ```
   - `SignalCollector.swift:805-812` `reverseGeocodeCurrent` 同型：
     ```swift
     let loc: CLLocation?
     if DreamConfigStore.shared.isManualPlaceActive {
         loc = manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location
     } else {
         loc = lastLocation ?? locationManager.location ?? manualPlaceFenceLocation()
     }
     guard let loc else { return nil }
     ```

### 任务②：主页「单位」chip（`ios/DreamLanding/Views/HomeView.swift`）

1. L132-134 新增计算属性（照抄 `isHomePlaceFixed`）：
   ```swift
   private var isCompanyPlaceFixed: Bool {
       config.manualPlaceMode == .company
   }
   ```
2. L136-164 `homeQuickChip`：注释原样保留，仅补 L141 `collector.refreshPlaceLabel()`。
3. L166-194 新增 `companyQuickChip`：结构/字号/胶囊/描边完全照抄 `homeQuickChip`；图标未选中 `building.2`、选中 `building.2.fill`（已查系统 `/System/Library/CoreServices/CoreGlyphs.bundle/.../name_availability.plist`，`building.2` 与 `building.2.fill` 均存在，2020/iOS14+）；文字「单位」；点击 `.company ↔ .auto`；点击后 `updateFencesMonitoring` + `refreshPlaceLabel()`；accessibilityLabel「单位」。
4. L207-208 `topHeader` 的 HStack 内 `homeQuickChip` 后紧挨放 `companyQuickChip`，沿用 HStack 默认间距。

### 任务③（选修，已完成）：meBadge 诊断钩子（`ios/DreamLanding/Views/MomentsView.swift`）

- L502-514 在 `meBadge` 最外层追加 `.overlay { if ProcessInfo.processInfo.environment["DL_DEBUG_BADGE"] == "1" { ... } }`：红色描边 `Rectangle().stroke(Color.red, lineWidth: 2)` + 右上黄色小字「测」（9pt bold, `.yellow`），`.allowsHitTesting(false)`。
- 不改布局（overlay 不参与尺寸）、不改原有样式、无网络逻辑；env 未设置时 if 不成立，行为与改前一致；`meBadge` 本体 L480-501 逐字未动。

## 3. 验证命令与输出

### 3.1 clean build

```
cd ios && xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s13 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build \
  > /tmp/dl_s13_build.log 2>&1
```

结果（完整日志 `/tmp/dl_s13_build.log`）：

```
** CLEAN SUCCEEDED **
** BUILD SUCCEEDED **
EXIT=0
```

- error: 0
- warning: 9 条（按唯一 file:line 去重，与 S12 基线集合一致，仅行号因本次新增行后移），**未新增**；HomeView / MomentsView 零 warning：
  - PickupCodeParser.swift:3, :58:25, :58:42
  - ShiftOCRParser.swift:3, :164:25, :164:42
  - SignalCollector.swift:556, :784（既有 `workoutTypeLabel` 隔离 / `authorized` 弃用，原 547/775）
  - SettingsView.swift:867（既有 Map 弃用，原 866）

### 3.2 改动接缝自查（grep/diff 前后 5 行）

- `diff -u _dsh_work/backup/s13_*.swift` 与当前文件对比：仅 4 个预期文件有差异（SignalCollector / HomeView / SettingsView / MomentsView），所有改动区块括号/缩进/逗号完整，`git diff --cached` 为空。
- `grep -rn "setManualPlaceMode\|refreshPlaceLabel" ios/DreamLanding --include=*.swift`：
  - 定义：`DreamConfigStore.swift:106`（未改）、`SignalCollector.swift:444`
  - 调用：`HomeView.swift:139/141`、`HomeView.swift:169/171`、`SettingsView.swift:254/256`——2 处 `setManualPlaceMode` 调用全部紧跟 `refreshPlaceLabel()`。
- 只改目标 4 个文件；`git status` 中 `DreamTheme.swift` 为开始前既有的 S12 未提交改动，本单未触碰；未碰 server/、docs/、pbxproj、Info.plist、storyboard；DreamConfigStore / DreamModels 零改动；ManualPlaceMode 未加 case。

## 4. 静态走查结论

### 场景 A：`.company` + 存在一个无 category、非 home 围栏（如 [家(home, r100), 实验室(non-home, category=nil, r150)]）

`enabledSortedFences` 排序为 [家, 实验室]。`.company` 分支逐分支口算：
1. `!isHome && category == "company"` → 实验室 category=nil，家被 isHome 排除 → **不中**
2. `!isHome && name.contains("公司")` → 「实验室」不含「公司」→ **不中**
3. `!isHome && name.contains("单位")` → 「实验室」不含「单位」→ **不中**
4. `!isHome` → 命中「实验室」（排序后第一个非 home 启用围栏）→ **命中**
返回 `("实验室", false, lat, lon)`；`resolvePlaceSemantic` 立即写 `currentPlaceLabel = "实验室"`，上报 status=`ok`、is_home=false，坐标取该围栏中心。若命中围栏名字为空/纯空白，`nonEmptyName` 为 nil，兜底文案为「单位」。多个候选时按 `enabledSortedFences` 顺序（home 优先、其后半径升序）取首个；有 `category=="company"` 的围栏即使半径更大也优先于普通非 home 围栏；含「公司」优先于含「单位」优先于兜底。

### 场景 B：`.company` + 只有 home 围栏

4 个分支全部带 `!isHome` → 全不中 → `manualPlaceMatch` 返回 nil → `manualPlaceFenceLocation` 返回 nil。
`resolvePlaceSemantic` 落入 GPS 自动判定分支：
- 有定位缓存且落在 home 围栏内（距离 ≤ max(50, radius)）→ 标签=家围栏名、isHome=true；
- 有定位缓存但不在任何围栏内 → 标签「外出中」、isHome=false；
- 完全无定位缓存（`lastLocation`/`locationManager.location` 均 nil）→ 返回 `("no_data", "未定位", false)`，且该 guard 早退不赋值 `currentPlaceLabel`（保留旧标签，既有行为，未改动）。
上报坐标因手动档激活走 `manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location`，围栏缺失时自然回退 GPS 缓存（等价原逻辑），符合「找不到对应围栏时安全回退 GPS 自动判定」的既有注释。

### 场景 C：切回 `.auto` 后标签来源

任一入口（Settings Picker / 主页在家 chip / 主页单位 chip）执行：`setManualPlaceMode(.auto)` → `updateFencesMonitoring`（手动失效，恢复围栏监控）→ `refreshPlaceLabel()` → `resolvePlaceSemantic()`：
- `manualPlaceMatch` 的 `.auto` 分支返回 nil，不采用任何手动围栏；
- 进入 GPS 自动判定：取 `lastLocation ?? locationManager.location`，在 `enabledSortedFences`（home 优先、半径升序）中顺序找第一个 `distance <= max(50, radius)` 的启用围栏 → 标签为该围栏名（家则 is_home=true）；否则「外出中」；无定位则返回 no_data/未定位（同样不覆盖旧标签）。
即切 .auto 后标签来源 = 最近一次 GPS 缓存对启用围栏的自动判定结果，不再滞留在手动档标签。注意手动档期间 `didUpdateLocations` 被静音（L915），`lastLocation` 可能是进入手动档前的缓存，切回后需等下一次 GPS 更新才会反映真实位移——属既有节律，本单未扩大改动面。

### 其他走查

- `resolvePlaceSemantic` 在 `refreshPlaceLabel()` 中同步调用一次/点击，不加 Task/定时器，无重复任务刷屏风险。
- 两个 chip 逻辑天然互斥：`.home` 时 company chip 显示未选中、点按切 `.company`；`.company` 时 home chip 注释/行为保持「点按切 `.home`」；同一 chip 再点切 `.auto`，全关即 `.auto`。
- 任务③ env 判定在渲染时求值，未设置时 overlay 内容为空视图，零布局/样式影响。

## 5. 遗留事项

- 模拟器/真机交互验收由梅菲斯特接手：
  1. 设置页切「在单位」应立刻显示单位围栏名（若单位围栏无 category/无「公司」「单位」字样也能命中）；切「在家」/「自动」也应即时刷新标签；
  2. 主页「在家」「单位」双 chip 选中态与互斥切换、排版不挤压头部；
  3. `SIMCTL_CHILD_DL_DEBUG_BADGE=1` 下朋友圈封面右下 meBadge 是否出现红框+黄「测」（出现与否都按主人意见放弃此 bug，仅作诊断）。
- 已知既有边界（未改）：无任何定位缓存时，`resolvePlaceSemantic` 的 no_data 分支不更新 `currentPlaceLabel`（标签保持旧值）。
- 构建产物 `/tmp/dl_dd_s13`，日志 `/tmp/dl_s13_build.log`。

## 6. 模拟器 UI 实测复核（梅菲斯特·主agent，2026-12-29 11:30~11:45）

设备 DL-Avatar-Test（5DE85E28），窗口截图 OCR 取证，深链 `dreamlanding://home|settings|moments` 导航。

### 6.1 前期假信号根因（排障记录，供日后复用）

注入 `dl_fences` 后 app 长期读不到、标签恒「未知」——根因是 **cfprefsd 缓存投毒**：`simctl terminate` 只杀 app 不重启 cfprefsd，其进程内缓存从无 `dl_fences`，app 冷启读 plist 实为读缓存→得 nil→`fences=[]`；期间 chip 多次点按产生的 mode 变更被 flush 后还会**回写覆盖**盘上注入内容（一度把 plist 冲到 109B、fences 清空）。
解法：`simctl shutdown` 整机 → 直写 plist → `simctl boot`（cfprefsd 冷启必读盘）→ 深链唤醒 app（此设备 `simctl launch` 持续 FBS code=4，`simctl openurl` 深链稳定可用）。

### 6.2 实测矩阵（注入围栏：家 isHome r150 + 字节大厦 category=nil r200）

| 步骤 | 操作 | 设置页「当前所在位置标签」实测 | 判定 |
|---|---|---|---|
| 1 | 冷启 app（mode=auto，无 GPS） | 「未知」 | ✅ 符合 no_data 分支 |
| 2 | 主页点「在家」chip | **「家」** | ✅ 手动档+isHome 命中 |
| 3 | 主页点「单位」chip | **「字节大厦」** | ✅ 病灶A修复实证（category=nil、名不含公司/单位也命中）|
| 4 | 再点「单位」（toggle→auto） | 保持「字节大厦」 | ✅ 已知边界（§5 第2条），非回归 |
| 5 | 落盘检查 | plist 533B，三键俱全（device_id/fences 399B/mode） | ✅ 持久化无损 |

chip 互斥切换、点击响应（像素变化 28%+）、设置页即时刷新均正常。

### 6.3 朋友圈与 meBadge

- `dreamlanding://moments` 页面可达、feed 正常渲染（黎深帖+评论，无服务器时走本地数据）、无崩溃 ✅。
- `DL_DEBUG_BADGE=1` 未能动态注入：此设备 `simctl launch` 不可用（FBS code=4），深链路径不传 env。钩子仅 3 行条件渲染（L503），静态走查已覆盖，留主人真机验。
- meBadge 本体在模拟器封面右下仍不可见——**按主人指示「修不好就算了」接受现状**，本切片未触碰其布局。

### 6.4 结论

三项改动全部通过模拟器实测（① 标签矩阵 ✅ ② 双 chip ✅ ③ 钩子静态 ✅），无新增崩溃/布局异常。待主人真机验证 GPS 自动档与 meBadge 钩子。


## 7. 独立审计结论（DSH 审计员，2026-12-29）

**PASS with warnings**（0 FATAL）。详见 `docs/tasks/S13_AUDIT_DONE.md`。
- 全项 A1-A6/B1/B3/C1-C2/S12/构建 ✅；独立 clean build BUILD SUCCEEDED、9 条 warning 全为既有。
- WARN W1：小屏/大字体下主页头部固定宽 369pt 仅余 ~1pt，标题会折行（无 lineLimit 保护）——建议下切片加自适应保护，非阻断。
- WARN W2：无定位缓存时切回「自动」，标签滞留旧手动值（no_data 早退不写 label，既有边界非回归）。
- 真机验收指引见审计报告 §3。
