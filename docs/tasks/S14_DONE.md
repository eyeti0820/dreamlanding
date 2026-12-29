# S14 完成报告：生理期统一口径 / 侧边栏去取件码 / 聊天发图入口

- 日期: 2026-12-29
- 基线: HEAD=094ed5a；开始前 `git status --porcelain` 仅有未跟踪的 `docs/tasks/S14_TASK.md`
- 执行: DSH headless
- 结论: 三项改动全部完成；`py_compile` 通过、4 组冒烟输出符合上游函数行为；iOS clean build **BUILD SUCCEEDED**，warning 与 S13 基线集合完全一致（9 条，均既有，零新增）；未 `git add` / 未 `git commit`；未触碰 GA家园系统 / `app.py` / `storage.py`，未重启 8795 服务

## 1. 备份

改前备份到 `/tmp/dl_s14_backup/`（临时目录，不在仓库内，按任务书 `/tmp` 不算需清理文件）：

- `/tmp/dl_s14_backup/adapter.py`
- `/tmp/dl_s14_backup/ContentView.swift`
- `/tmp/dl_s14_backup/ChatService.swift`
- `/tmp/dl_s14_backup/ChatView.swift`

仓库内无遗留临时文件（`find . -name __pycache__ -o -name '*.pyc'` 为空）。

## 2. 改动摘要（file:line，行号为改动后）

### 改动①：`server/adapter.py` 移植上游 `compute_cycle_status`

1. **顶部导入补 `date`** — L5：
   ```python
   from datetime import datetime, timezone, date
   ```
   同步删除 `build_clean_summary` 内原来的局部 `from datetime import date as _date`，3 处 `_date` 改用顶部 `date`（L477-482）。
2. **逐字移植上游函数** — L294 `compute_cycle_status`、L358 `_parse_iso_day`（放在 `suggest_chibi_pose` 之前）：
   - 与 `/tmp/cycle_func.txt` 原文做逐字比对：`VERBATIM_MATCH= True`（仅去掉末尾空行/调整位置，逻辑、注释、空行、docstring 均未改）。
3. **`build_clean_summary` 接入**：
   - L490-495：
     ```python
     # 统一生理期口径（与 GA 共用上游 compute_cycle_status；无有效信号则传 None）
     cycle_status_sig = (
         {"status": "ok", "value": cycle_val}
         if cycle_sig.get("status") == "ok" and isinstance(cycle_val, dict)
         else None
     )
     cycle_status = compute_cycle_status(cycle_status_sig, period_summary)
     ```
     `cycle_sig` / `cycle_val` 沿用 L467-468（原 L396-397）现有读法；`period_summary` 为原 L536（现 L614）塞进 JSON 的同一个 dict。按上游入参形状保留 `status="ok"` 门控（上游函数内部也会检查 `.get("status") == "ok"`），找不到有效 dict 信号时传 `None`。
   - L562-563 摘要文本生理期行替换为：
     ```python
     if cycle_status["summary_line"]:
         lines.append(cycle_status["summary_line"])
     ```
     即生理期中输出 `生理期：月经第N天` / `生理期：进行中`，非生理期且有历史输出 `最近生理期：{date}`（均由上游 `summary_line` 直接提供）。
   - L615 JSON dict 新增 `"cycle_status": cycle_status,`（紧邻 `"period_summary"`）。
   - chibi 姿势的既有 `in_period` 判断（L467-486）保持原有逻辑与行为不动。

### 改动②：`ios/DreamLanding/ContentView.swift` 侧边栏去「取件码」

- L72 单行改动：
  ```swift
  static let primaryTabs: [DreamTab] = [.home, .settings]
  ```
- `DreamTab.parcels` case、label/icon/theme switch、主内容区 `case .parcels:`（L90）、`HomeView.swift:508` 的 `onSwitchTab?(.parcels)`、`AppRouter.swift:70/112` 深链全部保留未动。

### 改动③：iOS 聊天发图链路（`ChatService.swift` + `ChatView.swift`）

#### 3.1 `ios/DreamLanding/Services/ChatService.swift`

1. **新模型/请求体**：
   - L313 `ChatUploadResponse: Decodable { seq, mediaPath(="media_path") }`
   - `ChatErrorBody` 增加可选 `detail`（兼容服务端 `error` 与 FastAPI `detail`）
   - 新增私有 `ChatAttDelBody`（`char_id`/`seq`）与 `ChatAttDelResponse`（`deleted`）
2. **新方法**（L512 / L551）：
   - `uploadImage(charId:data:fileExtension:)`：手工拼 multipart/form-data，随机 boundary `----DLBoundary<uuid无横线>`；文本字段 `char_id`；文件字段 `file`，filename=`img_<uuid8>.<ext>`，Content-Type 按扩展名映射（jpg/jpeg→image/jpeg、png→image/png、gif→image/gif、webp→image/webp、heic→image/heic，默认 application/octet-stream）；请求头 `Content-Type: multipart/form-data; boundary=...`（由 `perform` 的 `contentType` 参数传入）。请求加 `Accept: application/json`；响应走 `decode`，非 2xx 抛 `ChatServiceError.httpStatus(code, errorMessage)`。
   - `deleteAttachment(charId:seq:)`：JSON body `{char_id, seq}` POST `/att_del`，返回 `{deleted}`。
3. **网络底层**（L581-619）：
   - `perform` 新增 `contentType: String? = nil` 参数，默认仍 `application/json`，既有调用零改动。
   - `errorMessage` 先读 `error`，为空再读 `detail`，再兜底原始响应文本（404/400 错误提示不吞）。

#### 3.2 `ios/DreamLanding/Views/ChatView.swift`（ViewModel）

1. **导入与模型**：顶部新增 `import PhotosUI`、`import ImageIO`（L2-3）；文件级 `struct PendingImage: Identifiable`（L527）：`id: UUID / seq: Int / mediaPath: String / thumbnail: UIImage?`。
2. **状态**（L553-554）：`@Published private(set) var pendingImages: [PendingImage] = []`、`@Published private(set) var isUploading = false`（保持该类既有 `private(set)` 风格）。
3. **`handlePicked(item:)`**（L864）：
   - 入口 `pendingImages.count < 3` 检查，否则 toast「一次最多带3张图」；`isUploading` 防并发，`defer` 复位。
   - `loadTransferable(type: Data.self)` 取 Data；读取失败 toast「读取图片失败」丢弃。
   - GIF 判断 `original.prefix(4) == Data("GIF8".utf8)` 跳过降采样直传原图（ext=gif）；其余调用下方降采样配方转 JPEG（ext=jpg），失败 toast「图片处理失败」丢弃。
   - `ChatService.uploadImage` 成功后二次检查上限 3（超限则 att_del 撤回刚上传的孤儿图并 toast），否则用 `UIImage` + `preparingThumbnail(112×112)` 生成缩略图、append `pendingImages`，随后 `await pollOnce()` 立即取回服务端已落库的 `image_in` 行渲染。
   - 上传异常 toast「上传失败：...」并丢弃；不写入 pending。
4. **`removePending(_:)`**（L929）：本地移除对应项，后台 fire-and-forget `ChatService.deleteAttachment`，失败仅 toast「撤回图片失败：...」。
5. **`withdrawOrphanImages()` / deinit**（L943-963）：
   - `withdrawOrphanImages()` 值捕获 `seqs` 后清空 pending，交给 `nonisolated static deleteOrphanImages(charId:seqs:)` 逐个 att_del。
   - `isolated deinit` 中先取 `char = digest.charId`、`seqs = pendingImages.map(\.seq)` 两个值，再调用静态 `deleteOrphanImages`；异步 `Task` 闭包只捕获 `charId` 与 `seqs`，**不捕获 self**（无悬垂引用）。用 `isolated deinit` 是因为该类为 `@MainActor`，编译器要求 deinit 隔离到 MainActor 才能读取 `pendingImages`；实测编译零警告。
6. **降采样配方**（L965）：逐字采用任务书给的 ImageIO 配方 `downscaledJPEG(_:maxPixel:quality:)`，输出 >8MB 时回退 quality 0.6；未用 UIImage 逐像素缩放。
7. **发送链路**（L979-1069）：
   - `send(text:)` 签名不变；先取 `imageSeqs = pendingImages.map(\.seq)`，guard 改为 `!text.isEmpty || !imageSeqs.isEmpty`；文本为空时不追加乐观文本气泡，文本非空仍走原乐观气泡。
   - `performSend(text:imageSeqs:optimisticSeq:)`：入口 guard `!text.isEmpty || !imageSeqs.isEmpty`；`ChatService.sendMessage(charId:text:imageSeqs:)` 带图发送。
   - `/new` 分支（`response.isNew == true`）：撤掉乐观气泡（若存在）、**清空 pendingImages**、`pollOnce()`。
   - 成功（`realSeq > 0` 且非 `/new`）：**清空 pendingImages**；对 `imageSeqs` 逐个 `renderedSeqs.insert(seq)` + `sinceSeq = max(sinceSeq, seq)`；文本乐观气泡仍按原 `renderedSeqs`/rebind 去重逻辑落地。
   - 失败（含 `realSeq <= 0` 与 catch）：**保留 pendingImages**、移除乐观气泡、`restoreDraft = text`、toast「发送失败：...」，用户可直接重试。
   - 图片行不手动插消息，完全由上传后的 `pollOnce()` / 后续轮询渲染（对齐 web）。

#### 3.3 `ios/DreamLanding/Views/ChatView.swift`（View 输入栏）

1. **状态**：L1148 新增 `@State private var pickedItem: PhotosPickerItem?`。
2. **布局**：body 的 VStack 在 `messageArea` 与 `inputBar` 之间插入 `pendingTray`（L1173）。
3. **`sendDisabled`**（L1569）：改为 `(trimmedInput.isEmpty && vm.pendingImages.isEmpty) || vm.isSending || vm.isUploading`。
4. **`pendingTray`**（L1574）：仅 `!vm.pendingImages.isEmpty` 时显示；横向 ScrollView + HStack，56×56 圆角 8 缩略图（无缩略图时占位图），右上角小圆形 X 按钮调用 `vm.removePending(pending.id)`；`accessibilityIdentifier("chat-pending-tray")` / 每张 `chat-pending-remove-<seq>`。
5. **输入栏**（L1631）：
   - PhotosPicker 位于输入框左侧，`matching: .images`；label 非上传中为 `Image(systemName: "photo")`（28×28 frame，`ChatPalette.secondaryText`），上传中切换 `ProgressView()`；同时 `.disabled(uploading)`（用局部 `let uploading = vm.isUploading` 传入，避免 Sendable 闭包 warning）。
   - `.onChange(of: pickedItem)`：捕获新 item 后在 `Task { @MainActor in ... }` 调 `await vm.handlePicked(item:)`，之后置 `pickedItem = nil`（可连续选图）。
   - `accessibilityIdentifier("chat-photo")` / label「发送图片」。
   - 未改 Info.plist（iOS 17 PhotosPicker/PHPicker 免权限）。
6. **`sendCurrentInput`**（L1700）：guard `(!text.isEmpty || !vm.pendingImages.isEmpty), !vm.isSending, !vm.isUploading`；允许空文本仅发图，仍调用 `vm.send(text:)`。

## 3. 验证命令与输出

### 3.1 server：py_compile + 4 组冒烟

> 环境说明：本机系统 `python3` 为 Xcode 自带 Python 3.9，直接运行任务书原命令时，`py_compile` 试图写 `~/Library/Caches/com.apple.python/...` 被沙箱拒绝（PermissionError），`spec_from_file_location` 也未自动把 `server/` 加入 `sys.path`（`ModuleNotFoundError: sleep_tracker`）。因此以环境变量做最小适配（`PYTHONPYCACHEPREFIX=/tmp/dl_pycache` 将字节码缓存改到 `/tmp`；`PYTHONPATH=server PYTHONDONTWRITEBYTECODE=1` 补模块搜索路径且不在仓库生 `__pycache__`），代码与验证逻辑未改。

```bash
cd "/Users/potato/土小豆/系统代码/DreamLanding"
PYTHONPYCACHEPREFIX=/tmp/dl_pycache python3 -m py_compile server/adapter.py && echo COMPILE_OK
PYTHONPATH=server PYTHONDONTWRITEBYTECODE=1 python3 - <<'EOF'
import importlib.util, datetime
spec = importlib.util.spec_from_file_location("adapter", "server/adapter.py")
m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
ps = {"count":2,"latest":{"start_date":"2026-12-25","end_date":"2026-12-30"},"avg_cycle_days":28,"predicted_next_start":"2027-01-22"}
print(m.compute_cycle_status({"value":"on"}, ps, datetime.date(2026,12,27)))
print(m.compute_cycle_status(None, ps, datetime.date(2026,12,27)))
print(m.compute_cycle_status({"value":"off"}, ps, datetime.date(2027,1,20)))  # 预测临近窗口
print(m.compute_cycle_status(None, {"count":0}, datetime.date(2026,12,27)))
EOF
```

输出原文：

```
COMPILE_OK
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': '2026-12-25', 'label': '最近 2026-12-25', 'summary_line': '最近生理期：2026-12-25'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': None, 'label': '', 'summary_line': ''}
```

补充说明：第 3 组为「off + 历史」，上游函数输出 `in_period=False`、`phase=""`、`label="最近 2026-12-25"`、`summary_line="最近生理期：2026-12-25"`（上游函数本身没有 pre/due 分支，按任务书「逐字移植、不改逻辑」执行，故如实保留原行为）；第 4 组无历史全空/不崩。另对 `build_clean_summary` 用假 storage 做了纯函数冒烟：有效信号/仅历史/无历史三种输入均正确写入 `cycle_status` JSON 与 `summary_text`（例如 `生理期：月经第5天`、无历史时 `summary_text` 仍为空）。

逐字一致性校验输出：

```
VERBATIM_MATCH= True
```

### 3.2 iOS clean build（S13 同款命令）

```bash
cd "/Users/potato/土小豆/系统代码/DreamLanding/ios" && \
/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s14 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' \
  clean build > /tmp/dl_s14_build.log 2>&1
```

结果（完整日志 `/tmp/dl_s14_build.log`）：

```
** CLEAN SUCCEEDED **
** BUILD SUCCEEDED **
EXIT=0
```

- error: 0
- warning: 9 条（按唯一 `file:line:col` 去重，与 S13 基线集合完全一致，**零新增**；ChatService.swift / ChatView.swift / ContentView.swift 均零 warning）：
  - `PickupCodeParser.swift:3:1`、`:58:25`、`:58:42`
  - `ShiftOCRParser.swift:3:1`、`:164:25`、`:164:42`
  - `SignalCollector.swift:556:33`、`:784:51`
  - `SettingsView.swift:867:21`

说明：首轮 clean build 曾因 `deinit` 访问 `@MainActor` 属性报错（`pendingImages` nonisolated reference）及 PhotosPicker 闭包引用 `vm.isUploading` 产生 1 条新 warning；已分别以 `isolated deinit`（deinit 内先值捕获 charId/seqs 再交给静态函数）和局部 `let uploading` 修复，随后重跑上述完整 clean build 成功且 warning 回到基线 9 条。

### 3.3 静态走查

`grep -rn "\.parcels" ios/DreamLanding` 输出原文：

```
ios/DreamLanding/Views/HomeView.swift:508:                onSwitchTab?(.parcels)
ios/DreamLanding/ContentView.swift:17:        case .parcels: return "取件码"
ios/DreamLanding/ContentView.swift:29:        case .parcels: return "快递取件码看板"
ios/DreamLanding/ContentView.swift:41:        case .parcels: return "shippingbox.fill"
ios/DreamLanding/ContentView.swift:53:        case .parcels: return DreamTheme.bentoButter
ios/DreamLanding/ContentView.swift:90:                case .parcels:
ios/DreamLanding/Services/AppRouter.swift:70:            open(.tab(.parcels))
ios/DreamLanding/Services/AppRouter.swift:112:            return .tab(.parcels)
ios/DreamLanding/Services/SignalCollector.swift.bak_1227_notif:787:                NotificationCenter.default.post(name: .dreamNavigateToTab, object: DreamTab.parcels)
```

- `ContentView.swift:72` 的 `primaryTabs` 已无 `.parcels`；剩余源码命中均为 enum label/icon/theme、主内容 switch、`HomeView` 卡片回调与 `AppRouter` 深链；最后一条 `.bak_1227_notif` 是既有备份文件（未改未删）。

`git diff --stat` 输出原文：

```
 ios/DreamLanding/ContentView.swift          |   2 +-
 ios/DreamLanding/Services/ChatService.swift |  85 +++++++-
 ios/DreamLanding/Views/ChatView.swift       | 293 +++++++++++++++++++++++++---
 server/adapter.py                           |  99 +++++++++-
 4 files changed, 433 insertions(+), 46 deletions(-)
```

`git status --short`：

```
 M ios/DreamLanding/ContentView.swift
 M ios/DreamLanding/Services/ChatService.swift
 M ios/DreamLanding/Views/ChatView.swift
 M server/adapter.py
?? docs/tasks/S14_TASK.md
```

`git diff --cached --stat` 为空（未 `git add`）；未触碰 `GA家园系统/`、`server/app.py`、`server/storage.py`；8795 服务进程未重启/未变更。

### 3.4 模拟器冒烟（尽力而为，未完成交互项）

1. 尝试 `ios_sim_boot` 启动 iPhone 17 模拟器时插件报错：`serve-sim exited before streaming (code 127): env: node: No such file or directory`（node 实际在 `~/.nvm/versions/node/v24.16.0/bin/node`，不在该工具启动环境的 PATH 中，故 live stream 不可用）。
2. 改用 `xcrun simctl` 手动完成可达部分：模拟器成功 boot、安装 `/tmp/dl_dd_s14/.../DreamLanding.app`、`simctl launch com.potato.dl2027` 成功；`ios_sim_find_text` 抓取到主页 OCR 文本（含「DreamLanding」「在家」「单位」等），确认新构建可启动渲染。
3. `xcrun simctl openurl` 触发 `dreamlanding://chat?char_id=lishen` 后出现系统确认弹窗「在“DreamLanding”中打开？(取消/打开)」；由于 `ios_sim_tap_text` / `ios_sim_tap_element` 依赖已被 node 缺失阻断的 serve-sim 流，无法在模拟器中点击「打开」进入聊天页并确认 PhotosPicker 弹层。随后已关闭该模拟器。
4. 结论：PhotosPicker 流程已通过编译与代码走查；交互式模拟器点按 smoke 受环境限制未完成，按任务书「不可用就明说，不算失败」，留待主人真机/有 node PATH 的环境补点一次。

## 4. 遗留风险与待主人验收

1. **真机全链路发图待验**：上传/挂载/助手回复依赖真实 Chat 服务端（本次遵守 S3 纪律未对写端点做任何实弹请求）；需真机验证：选图 → 降采样/GIF 直传 → 托盘缩略图 → 仅图发送与图文同发 → 轮询渲染 `image_in` / 助手回复、超出 3 张 toast、移除托盘 att_del、失败保留待发。
2. **deinit 孤儿撤回时机**：已实现 `isolated deinit` + 值捕获（无 self 悬垂）与 `withdrawOrphanImages()`；但模拟器交互节流未实测 pop 销毁时机。若某些导航栈/系统挂起场景下 VM 未及时 deinit，未发送的已上传图会以 `image_in` 行留存服务端（数据不丢；服务端有 `/chat/api/msg_del`，但当前 iOS 聊天行暂无长按删除 UI，后续如需可补清理入口）。
3. **上传后立即 poll 的极端竞态**：按任务书成功发送时会把 `imageSeqs` 记入 `renderedSeqs` 并推进 `sinceSeq`，依赖 `handlePicked` 成功后的立即 `pollOnce()` 已把 `image_in` 行渲染进消息流；若上传成功但该次 poll 恰因网络失败，则图片行在本次会话可能直到重进历史才显示（服务端数据仍在，不影响发送成功）。属低概率边界，已在真机验收时留意。
4. **临时文件**：仅 `/tmp/dl_s14_backup/`、`/tmp/dl_dd_s14`、`/tmp/dl_s14_build.log`、`/tmp/dl_pycache` 等 `/tmp` 下产物；仓库内无临时文件。

## 5. 审计钩子对照

- ① `compute_cycle_status` 与 `/tmp/cycle_func.txt` 逐字一致：`VERBATIM_MATCH= True`；`_parse_iso_day` 已一并加入，顶部 `date` 导入到位，摘要/JSON 已接统一口径。
- ② `primaryTabs` 仅 L72 单行去掉 `.parcels`；enum/switch/深链/HomeView 均保留（见 §3.3 grep）。
- ③ multipart boundary/Content-Type/字段名正确；非 2xx 错误经 `perform` 抛出并优先读取服务端 `error`/`detail`，`handlePicked` 不吞错（toast）；GIF 直传、其余 ImageIO 降采样；上限 3 张。
- ④ `pendingImages` 发送失败保留、成功与 `/new` 清空；deinit 使用值捕获 `charId` + `seqs` 调静态方法，闭包不含 self。
- ⑤ `py_compile`/冒烟输出、clean build 日志（`/tmp/dl_s14_build.log`，含 `** CLEAN SUCCEEDED **` / `** BUILD SUCCEEDED **` / `EXIT=0`）均为最终改动后真实运行结果；未 commit。
