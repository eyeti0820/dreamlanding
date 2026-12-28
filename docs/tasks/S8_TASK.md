# S8 任务书：删 SSID 定位残渣 + 新增手动地点模式（DreamLanding iOS）

日期:2026-12-28 | 派单:梅菲斯特(代主人) | 执行:DSH headless
性质:定位方案切换切片;主人拍板后执行;真机验收待主人进行
(本文件=派单原稿存档,执行时任务书全文见此;完成后状态见 `S8_DONE.md`)

## 0. 背景与主人拍板
- 免费 Personal Team 账号无法使用 `com.apple.developer.networking.wifi-info` entitlement(真机构建直接失败;付费 99 刀不可能,自己开发自己用)。
- 主人拍板(2026-12-28):
  1. **不加**本地通知/提醒类的"忘关开关"提示;
  2. 手动地点开关**两处入口**:设置页三档(自动/在家/在单位)+ HomeView 顶部**仅"在家"**快捷 chip(公司只去设置页切,不搞复杂);
  3. **彻底不跟**上游 NWPathMonitor+网关指纹/LAN 探测路线(安全第一),连 SSID 识别链路一起连根移除。
- 方案:手动固定期间跳过 GPS 识别(省电、无特殊权限依赖),关掉开关恢复原 GPS 围栏自动判定;`server/` 零改动。

## 1. 仓库事实(派单时已核实)
- 工程:`ios/DreamLanding.xcodeproj`(Xcode 已打开,验证以 xcodebuild CLI 为准)
- 涉改文件(全部已注册,**不新增文件、不动 pbxproj**):
  1. `ios/DreamLanding/DreamLanding.entitlements`
  2. `ios/DreamLanding/Models/DreamModels.swift`
  3. `ios/DreamLanding/Services/DreamConfigStore.swift`
  4. `ios/DreamLanding/Services/SignalCollector.swift`
  5. `ios/DreamLanding/Views/SettingsView.swift`
  6. `ios/DreamLanding/Views/HomeView.swift`
- 位置判定现状:`SignalCollector.resolvePlaceSemantic(ssid:)` 返回 `(status: String, name: String, isHome: Bool)`;SSID 优先分支原 468-488 行,GPS 围栏分支原 490-501 行。
- 围栏模型 `FencePlace`:`isHome`、`category`、`name`、`latitude/longitude/radiusMeters/enabled`。
- 勿碰:`server/` 全目录、`Info.plist`、`*.bak_*`、`dreamlanding_sop(作者).md`、`docs/`、`_dsh_work/`。

## 2. 改动 A:删除 SSID 残渣
- **A1 entitlements**:仅删 `wifi-info` 键值对,healthkit / application-groups 保留。
- **A2 DreamModels**:删 `WiFiPlaceKind` + `RegisteredWiFi`(含 Codable),原位置换 ManualPlaceMode。
- **A3 DreamConfigStore**:删 registeredWiFis 全链路(@Published/加载/LossyRegisteredWiFi/normalizedSSID/registerWiFi/removeWiFi/wifiKind/saveRegisteredWiFis 及存储键);init 时 removeObject 清一次旧键。
- **A4 SignalCollector**:删 currentWiFiSSID/refreshCurrentWiFiSSID/canReadWiFiSSID/网络与授权回调里的刷新调用/`WiFiSSIDReader`+`SSIDResumeGate` 整段;`resolvePlaceSemantic(ssid:)` 回归**单一无参**。
- **A5 SettingsView**:删 SSID 展示/刷新/已登记列表/手动登记表单/辅助函数段,原地换手动模式 UI。

## 3. 改动 B:手动地点模式(新功能)
- **B1 DreamModels**:`enum ManualPlaceMode: String, Codable, CaseIterable, Identifiable { auto/home/company }` + 中文 label(自动/在家/在单位)。
- **B2 DreamConfigStore**:`@Published manualPlaceMode`,UserDefaults 键 `"dl_manual_place_mode"`,`setManualPlaceMode(_:)`,便捷 `isManualPlaceActive`。
- **B3 SignalCollector**:
  1. `resolvePlaceSemantic()` 顶部( GPS 分支之前)加手动分支:home→启用家围栏("ok",围栏名, true);company→公司围栏(沿用 category=="company" 或非家且名含"公司"规则);**找不到对应围栏→落 GPS 自动判定兜底**;返回签名不变,命中时更新 currentPlaceLabel。
  2. 跳过 GPS 拉取:buildAndSendReport 上报前一次性 requestLocation(原 287 行)与 handleAppDidBecomeActive 等触发点加 isManualPlaceActive 守卫;上报信号位置 lastLocation 为空时**用对应围栏中心坐标合成**。
  3. 围栏/显著位置变化事件静音:region enter/exit 与 SLCS 重采集手动模式早退;恢复 auto 自然回原行为;上报节律(SyncScheduler)不变。
  4. 不加任何本地通知/提醒。
- **B4 SettingsView**:"地点识别"分段 Picker(三档),非 auto 显示状态说明,原 GPS 围栏管理 UI 保留。
- **B5 HomeView**:顶部"在家"快捷 chip(仅此一档;点按=home↔auto 切换,当前 company 也允许点切 home),贴合 DreamTheme 现有 chip 设计语言,不新增颜色。

## 4. 验证(全部要过)
1. clean build(iOS Simulator/generic,`-disable-sandbox`,CODE_SIGNING_ALLOWED=NO)→ BUILD SUCCEEDED,0 error,不新增 warning(基线 9 条:PickupCodeParser 3/ShiftOCRParser 3/SignalCollector 2/SettingsView 1)。
2. grep 清零:SSID/RegisteredWiFi/registeredWiFis/WiFiPlaceKind/normalizedSSID/wifi-info/NEHotspot/SSIDResumeGate 在 ios/DreamLanding 下 0 hits。
3. 红线:`git diff --stat -- server/` 空;`git status --porcelain` 无新增未跟踪文件(_dsh_work 已 gitignore)。
4. 行为走查自证:手动分支/GPS 跳过守卫/region 静音守卫/两处 UI 落点行号逐条列。

## 5. 红线(违反即失败)
- server/ 零改动;Info.plist/pbxproj 零改动;不增删 Swift 文件;entitlements 只删 wifi-info。
- 不 git commit / 不 git add;改前备份 6 文件到 `_dsh_work/backup/`。

## 6. 交付
- 报告写 `_dsh_work/s8_done.md`(每文件摘要+行数+新符号+验证输出+走查表+备份清单+遗留问题)。
- 派单方随后:亲自抽查 → 独立子 agent 只读审计 → 回写 docs(CHECKLIST B 段+本目录 DONE)→ 清理 → 统一 commit。
