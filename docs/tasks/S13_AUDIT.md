# S13 独立审计任务书（DSH 审计员版）

日期: 2026-12-29 | 派单: 梅菲斯特(代主人) | 执行: DSH headless (审计角色)
性质: 独立审计。代码由另一 DSH 会话编写、梅菲斯特已做模拟器 UI 实测复核（见 _dsh_work/s13_done.md §6）。**你未参与编写，以怀疑姿态复核。**

## 0. 输入

- 审计对象: `git diff` 全部未提交改动（S12 视觉微调 + S13 三项）+ 未跟踪的 docs/tasks/S12_TASK.md、S13_TASK.md
- 需求基准: docs/tasks/S13_TASK.md（三项改动要求）+ _dsh_work/s13_done.md（执行者自述）
- 仓库根: 当前 cwd

## 1. 逐项验收（S13 三项，行号±15 以函数名为准）

### A. SignalCollector.swift（任务①）
- A1: `manualPlaceMatch` company 分支匹配链是否按任务书放宽: category=="company" → 名字含"公司" → **名字含"单位"** → **兜底第一个非home启用围栏**；空名兜底文案改"单位"。
- A2: `manualPlaceFenceLocation` 是否复用同一匹配（或同步放宽）——若两处逻辑分叉，标 WARN。
- A3: `refreshPlaceLabel()` 是否存在、主线程安全（@MainActor 或 Task{}/main.async 包裹）、无重复起任务风险（同步纯计算，别在调用点循环里每次 spawn 新 Task 刷屏）。
- A4: grep 全仓库 `setManualPlaceMode(` 与 chip 点击点，每个调用点是否都补了 `refreshPlaceLabel()`（已知 HomeView homeQuickChip/companyQuickChip、SettingsView picker）。
- A5: `collectAndReport` 手动档上报坐标顺序: `manualPlaceFenceLocation() ?? lastLocation ?? locationManager.location`（自动档维持原状）；L797 `reverseGeocodeCurrent` guard 同型。
- A6: ⚠ 循环依赖: DreamConfigStore 不得 import SignalCollector。

### B. HomeView.swift（任务②）
- B1: 「在家」「单位」双 chip：互斥选中态、全关=auto 的三态语义（点已选中项切回 auto? 核对实际交互实现）。
- B2: 头部排版不受挤压（chip 行高度/间距，静态走查布局代码）。
- B3: chip 状态与 DreamConfigStore 持久化（dl_manual_place_mode）写入一致。

### C. MomentsView.swift（任务③诊断钩子）
- C1: `DL_DEBUG_BADGE` env 判定只在渲染时求值、未设置时零布局影响（空 overlay）。
- C2: 红框+「测」标记只画在 meBadge 位置（ZStack bottomTrailing），不碰其他元素。

## 2. S12 回归检查（同一 diff 内）

- git diff 里 HomeView/MomentsView/SettingsView 的非 S13 部分（S12 视觉: 阴影加深/底色调整），确认无逻辑误伤（只应改颜色/阴影/间距常量）。

## 3. 构建复验

- xcodebuild 模板照 S1-S7 workaround: `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` + 独立 `-derivedDataPath /tmp/dl_dd_s13_audit`，目标 iOS 模拟器。
- 结果记录 BUILD OK / FAIL + 新警告数（对比执行者自述"~9 条既有"）。构建环境挂了就记录原因并继续静态审计，不算你失败。

## 4. 红线

- **只读代码，不修任何文件**（唯一可写: _dsh_work/s13_audit_done.md 与构建日志）。
- 不 git add/commit/checkout，不碰模拟器（DeviceHub 占用中）。
- 发现问题逐条列 [FATAL/WARN/INFO]+文件:行号+复现路径；不要泛泛而谈。

## 5. 产出

写 `_dsh_work/s13_audit_done.md`：
1. 逐项 A1-C2/S12/构建 结论表（✅/❌/WARN+一句话证据）
2. FATAL/WARN 汇总（无则明写"无"）
3. 总结论: PASS / PASS with warnings / FAIL，一句话给主人的真机验收提示。
