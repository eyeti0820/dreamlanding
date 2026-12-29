# S13 任务书：定位手动档修复 + 主页单位chip + meBadge诊断钩子（DSH 执行版）

日期: 2026-12-29 | 派单: 梅菲斯特(代主人) | 执行: DSH headless
性质: 三项小切片（主人 1229 上午验收 S12 后派单）。
- ① 定位手动模式三处bug修复（病灶已由梅菲斯特逐行定位，见 §1，执行时请先读代码核对）
- ② 主页「在家」chip 旁加「单位」chip（主人要求：两键独立，全关=自动）
- ③ 朋友圈 meBadge 环境变量诊断钩子（选修，15分钟做不完就跳过）

## 0. 背景（症状与主人原话）

- 主人在模拟器里把 设置→地点模式 从「在家」切到「单位」后，设置页地点标签显示「外出中」而不是「单位」；切回「在家」后标签也不立刻变。
  （主人说明：定位上报走真服务器，模拟器验不了服务端；但**地点标签是本地算的**，模拟器可验。）
- 主页顶部只有「在家」快捷chip，主人要加「单位」chip：两个chip独立开关，全关=自动。
- 朋友圈封面右下 meBadge（"小墨"+头像）S12 改 `.overlay(alignment:.bottomTrailing)` 后仍不显示。主人原话："实在修不好就算了，影响不大"。本切片**只加诊断钩子，不动布局**。

## 1. 病灶（梅菲斯特已核实，行号±10以函数名为准）

### 病灶A: manualPlaceMatch 的 .company 匹配过严
`ios/DreamLanding/Services/SignalCollector.swift` L452-465 `manualPlaceMatch` 的 company 分支:
```swift
let fences = enabledSortedFences
guard let fence = fences.first(where: { !$0.isHome && $0.category == "company" })
    ?? fences.first(where: { !$0.isHome && $0.name.contains("公司") }) else { return nil }
```
主人单位围栏 category 不是 "company"、名字也不含"公司"→ 匹配失败 → resolvePlaceSemantic 落到 GPS 分支 → 模拟器 GPS=Apple Park 不在任何围栏内 → 标签"外出中"。与主人看到的现象完全吻合。

### 病灶B: currentPlaceLabel 只在上报时才更新
`currentPlaceLabel`(L13, 已是 @Published) 只在 `resolvePlaceSemantic()` 内赋值(L421/433/437)，而它只被 `collectAndReport()`(L264) 调用。用户切了 manualPlaceMode → label 不重算 → 滞留旧值直到下次周期上报。

### 病灶C: 手动档上报坐标仍用 GPS
L266: `let reportLocation = lastLocation ?? locationManager.location ?? manualPlaceFenceLocation()` — 手动档时 GPS 优先于围栏中心，上报粗坐标=GPS真实位置，与手动语义矛盾。L797 `reverseGeocodeCurrent` 的 guard 同型。

## 2. 任务①（P1）: 定位修复

### 改动1: 放宽 .company 围栏匹配（SignalCollector.manualPlaceMatch）
company 分支按优先级取围栏，全在 `!$0.isHome` 前提下:
1. `category == "company"`（保留）
2. 名字含 "公司"（保留）
3. **新增**：名字含 "单位"
4. **新增兜底**：第一个非 home 的启用围栏
都取不到才 return nil。名字为空的兜底文案由 "公司" 改成 "单位"。
（`manualPlaceFenceLocation` 若复用 manualPlaceMatch 则自动受益；若自己另写了一份匹配，同步放宽——请核实。）

### 改动2: 切换后即时重算标签
- `SignalCollector` 新增公开方法 `refreshPlaceLabel()`：在**主线程**调用一次 `resolvePlaceSemantic()`（它是同步纯计算+赋值@Published，无IO——请先核实确实无副作用再写；SignalCollector 若非 @MainActor 就用 `Task { @MainActor in ... }` 或 DispatchQueue.main.async 包一层，简单优先，注意别在每次调用起重复任务刷屏）。
- grep 全仓库 `setManualPlaceMode(` 找齐 call sites（已知: HomeView L135 homeQuickChip、SettingsView L252 附近 picker），每个调用点补 `SignalCollector.shared...` 或现有 collector 引用方式的 `refreshPlaceLabel()`（跟着该文件里现有拿 collector 的写法走）。
- ⚠ **不要**让 DreamConfigStore import SignalCollector（会循环依赖），刷新必须写在调用侧。

### 改动3: 手动档上报坐标优先围栏中心
`collectAndReport` L266 改为：手动档（`DreamConfigStore.shared.isManualPlaceActive`，该属性已存在于 DreamConfigStore L103）时 `manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location`；自动档维持现状。L797 guard 同型理顺。

## 3. 任务②（P1）: 主页「单位」chip（Views/HomeView.swift）

- 样板: `homeQuickChip` L133-159（结构/字号/胶囊/描边样式**完全照抄**）。
- 新增 `companyQuickChip`：
  - 图标: `building.2`（选中态用 `building.2.fill`；**请先确认该 fill 变体存在于 SF Symbols**，不存在就选中态换色不换图标）。
  - 文字「单位」。
  - 选中态 = `config.manualPlaceMode == .company`（新增 `isCompanyPlaceFixed` 计算属性，grep 现有 `isHomePlaceFixed` 照抄实现）。
  - 点击: 当前 .company → 切 .auto；否则切 .company。点击后同样 `collector.updateFencesMonitoring(config.fences)` + `collector.refreshPlaceLabel()`。
- homeQuickChip 现状注释"仅切换 .home ↔ .auto"**保持不动**（.company 时点它会切 .home，天然互斥，全关=auto 已满足）。
- 摆放: grep `homeQuickChip` 的使用处（topHeader/topBar 挂载点），同容器紧挨着放，间距沿用现有。

## 4. 任务③（选修）: meBadge 诊断钩子（Views/MomentsView.swift L479 起）

- meBadge 最外层包一个条件：`ProcessInfo.processInfo.environment["DL_DEBUG_BADGE"] == "1"` 时叠加**红色描边 Rectangle + 黄色小字 "测"**（.overlay 实现随意，简单为先）。
- **不改布局/不改现有样式/不加网络逻辑**。env 未设置时编译产物行为与现在完全一致。
- 用途: 梅菲斯特之后 `SIMCTL_CHILD_DL_DEBUG_BADGE=1` 起模拟器看红框出不出——两种结果都注定放弃此bug（主人已同意），所以**15分钟内做不完直接跳过**，不要恋战。

## 5. 验证（DSH 自查；模拟器交互由梅菲斯特接手）

1. xcodebuild build（模板: `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` + 独立 `-derivedDataPath`，scheme=DreamLanding，iPhone 模拟器 destination）**必须 BUILD SUCCEEDED**。
2. 基线 warning ≈9 个，**不新增**。
3. 每处改动 grep 打印前后5行自查接缝（缩进/括号/逗号）。
4. 静态走查写进报告: 模拟「.company + 存在一个无category非home围栏」场景，口算 manualPlaceMatch 逐分支命中；「.company + 只有home围栏」场景结果；「切.auto后」标签来源。

## 6. 红线

- **不 git add / 不 git commit**（梅菲斯特统一提交）。
- 改前把 3 个文件（SignalCollector.swift / HomeView.swift / MomentsView.swift）备份到 `_dsh_work/backup/`，文件名 `s13_` 前缀。
- 不碰 server/、docs/、pbxproj、Info.plist、storyboard、其他 View。
- DreamConfigStore/DreamModels 既有接口只加不改；ManualPlaceMode 枚举不加新 case。
- dark 色值、其他页面调用、meBadge 现有样式一律不动。
- build 挂了先修自己的改动；仍失败停下报告，不要乱改别的。

## 7. 交付

- 报告写 `_dsh_work/s13_done.md`：每处改动 file:line+摘要、验证命令与输出、静态走查结论、遗留事项。
- 最终回复给摘要（≤30行）。
