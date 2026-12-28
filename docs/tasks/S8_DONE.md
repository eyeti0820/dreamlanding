# S8 完成摘要：删 SSID 定位残渣 + 新增手动地点模式（全链路：DSH 执行→亲自抽查→独立审计）

- 日期:2026-12-28 | 执行:DSH(DeepSeek harness) | 任务书:`docs/tasks/S8_TASK.md`(保持原位)
- 结论:实现 + clean build(0 error,警告不超基线且全为既有) + 亲自抽查 + 独立子 agent 只读审计 **AUDIT PASS(0 Blocker / 0 Major / 3 Minor,均不阻塞)**;已 git commit(见 git log S8 条目)
- 起因:免费 Personal Team 无 `wifi-info` entitlement → 真机构建失败;主人拍板放弃 SSID/WiFi/上游 LAN 探测全部路线,改**手动地点模式**(设置三档+首页"在家"chip,手动固定期间跳过 GPS,省电无特殊权限)

## 改动(7 文件,`+137 / -443`,均不新增文件)

1. **`DreamLanding.entitlements`**:删 `com.apple.developer.networking.wifi-info`(仅此,healthkit/app-group 保留)。**从此真机构建不再有该签名风险**。
2. **`Models/DreamModels.swift`**(+5/-47):删 `WiFiPlaceKind`、`RegisteredWiFi`;新增 `ManualPlaceMode`(auto/home/company,rawValue 持久化友好+中文 label)。
3. **`Services/DreamConfigStore.swift`**(+16/-66):删 registeredWiFis 全链路存取;init 时 `removeObject("dl_registered_wifis")` 清旧用户数据;新增 `manualPlaceMode`(键 `dl_manual_place_mode`)、`setManualPlaceMode(_:)`、`isManualPlaceActive`。
4. **`Services/SignalCollector.swift`**(+69/-140,净 -71):
   - 删:`WiFiSSIDReader`/`SSIDResumeGate`、currentWiFiSSID 刷新链、`resolvePlaceSemantic(ssid:)` 的 SSID 优先分支(签名回归无参)。
   - 新增守卫(全部以 `isManualPlaceActive` 为开关):requestLocationPermission / handleAppDidBecomeActive / updateFencesMonitoring(早退=不重算不重装,回 auto 时调用方触发全量重装) / currentCoordinate(跳一次性 GPS 拉取,**仍返回缓存**→设置页地图选点不受影响) / buildAndSendReport 上报坐标 `lastLocation ?? locationManager.location ?? manualPlaceFenceLocation()`(无缓存时用围栏中心合成) / resolvePlaceSemantic 手动命中优先 / didUpdateLocations、region enter/exit 事件静音 / reverseGeocodeCurrent 用围栏中心反查。
   - 手动档未命中围栏(如无启用的家围栏)→ 回落 GPS 自动判定(与 HEAD 同代码路径);自动档与 HEAD 逐行对照等价(审计 B4)。
5. **`Views/SettingsView.swift`**(+13/-188):删 SSID 管理 Section 约 100 行;新增"地点识别"三档分段 Picker(L250-262)+ 非 auto 状态说明;原 GPS 围栏管理 UI 保留。
6. **`Views/HomeView.swift`**(+34):顶部"在家"快捷 chip(仅此一档,home↔auto 切换,当前 company 时点按切 home——设计内);切换后调 updateFencesMonitoring。
7. **`.gitignore`**(+3):忽略 `_dsh_work/`(DSH 派单工作目录)。

## 验证

- **clean build**(任务书原命令,iOS Simulator):**BUILD SUCCEEDED** 0 error;去重 warning 6 类 ≤ 基线 9,全部既有(PickupCodeParser/ShiftOCRParser/SignalCollector 2/SettingsView Map,均在 diff hunk 外)。DSH 与审计员各自独立跑了一轮;审计员另跑 `generic/platform=iOS` 真机目标同 SUCCEEDED(佐证删 entitlement 后真机链路可编译),WidgetExtension 一并过。
- **grep 清零**:SSID/RegisteredWiFi/WiFiPlaceKind/wifi-info 等在 `ios/DreamLanding/` 下 **0 命中**;唯一残留字样 = `DreamConfigStore.swift:50` removeObject 清旧行(迁移卫生,非功能)。
- **git 终态**:恰好 7 个 M,`server/`、`Info.plist`、`pbxproj`、`docs/`、SyncScheduler 零改动,无新增未跟踪文件。

## 独立审计(全新 session,全程只读)

**AUDIT PASS** —— A 逐文件走查 / B1 三档切换→持久化→恢复围栏监控 / B2 手动档上报(place=围栏名+合成经纬度) / B3 缺围栏回退 GPS / B4 自动档与 HEAD 逐行等价 / B5 currentCoordinate 缓存链路未破坏 / C 独立编译(双目标) / D grep 清零 / E git 终态,**全项 PASS**。

3 条 Minor(记录在案,未改码):
1. `setManualPlaceMode` 显式写 UserDefaults 后 didSet 二次写同键——冗余无害,后续重构可择一。
2. 手动档开启前已有 GPS 缓存时(如在公司开"在家"),上报 place=家但 lat/lon=旧公司坐标,直至缓存失效(符合任务书"无缓存才合成"字面;消费方需强一致可后续强制围栏中心)。
3. HomeView chip 在"在单位"档点按会切到"在家"(注释明示为设计),与三档控件不冲突。

## 主人真机验收建议(对应 CHECKLIST.md 阶段 B,已改写为手动模式场景)

- ⓪ ⌘R 真机构建:预期**不再出现** wifi-info entitlement 报错(A1 风险项已随 S8 消失)。
- ① 设置页切"在家"→ 首页位置标签固定为家围栏名/「家」,状态栏无定位箭头(跳 GPS);切回"自动"→ 恢复 GPS 围栏自动判定。
- ② 首页顶部"在家"chip 点按切换,与设置页三档联动一致。
- ③ 杀 App 重开→手动档持久化(仍在"在家")。
- ④ 在单位切"在单位"→ 位置标签=公司围栏名(需已配置公司围栏,否则回落 GPS 判定)。
- ⑤ 手动固定期间往返围栏边界→位置标签不跳变(事件静音);恢复自动后围栏进出恢复上报。
