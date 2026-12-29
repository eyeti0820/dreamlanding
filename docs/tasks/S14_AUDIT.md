# S14 独立审计报告

- 日期：2026-12-29
- 角色：独立审计员（未参与 S14 实现；只读源码复核，不修改任何源码、不 `git add`/`git commit`、不重启服务）
- 审计基准：`docs/tasks/S14_TASK.md`（含附录 A 上游源码）与 `docs/tasks/S14_DONE.md`（仅作自述，不轻信）
- 仓库基线：HEAD `094ed5a`；改动文件 4 个（`server/adapter.py`、`ContentView.swift`、`ChatService.swift`、`ChatView.swift`）
- 唯一写入：本报告 `docs/tasks/S14_AUDIT.md`

## 结论总览

| # | 审计项 | 结论 |
|---|--------|------|
| 1 | `compute_cycle_status` / `_parse_iso_day` 与 `/tmp/cycle_func.txt` 逐字一致 | **PASS** |
| 2 | `ContentView.swift` 仅 `primaryTabs` 单行改动，`.parcels` 枚举/布局/深链/HomeView 回调未动 | **PASS** |
| 3 | `ChatService.uploadImage` multipart 字段/文件名/MIME 与 `/api/upload`、`/api/att_del` 契约逐字段一致 | **PASS** |
| 4 | `ChatView.swift` 发图链路：上传后 poll 渲染 / removePending 撤回 / isolated deinit 值捕获 / 成功 renderedSeqs 去重 / 失败保留 pending | **PASS** |
| 5 | 独立重跑 `py_compile` 与 4 组冒烟，输出与报告一致 | **PASS** |
| 6 | `/tmp/dl_s14_build.log` 尾部 `BUILD SUCCEEDED`，唯一 file:line warning ≤ 9 | **PASS** |
| 7 | `git status --porcelain` 仅 4 个 M + 2 个 `??` 文档，无 staged、无仓库内临时文件 | **PASS** |

**最终结论：PASS（7/7 项通过，0 FAIL）。** 无阻断问题；文末列出不影响判定的观察项与真机待验提示。

---

## 1. 生理期函数逐字一致性

**PASS（VERBATIM）**

从 `server/adapter.py` 提取 `def compute_cycle_status(` 起至 `def suggest_chibi_pose(` 之前的整段（含两个函数），与 `/tmp/cycle_func.txt` 全文比对：

```text
RAW_EQUAL(strip trailing newlines)= True
VERBATIM_MATCH= True
EXACT_INCLUDING_TRAILING_NEWLINES= False
```

差异仅出现在函数块末尾的空行数：adapter 中 `_parse_iso_day` 的 `return None` 后为 `\n\n\n`（与下一个顶层 `def` 之间保留 2 个空行），`/tmp/cycle_func.txt` 文件尾为 `\n\n`（1 个空行后 EOF）。两个函数的正文、docstring、注释、内部空行、缩进均逐字节一致，非逻辑差异。

证据摘录：

- `server/adapter.py:5`：`from datetime import datetime, timezone, date`
- `server/adapter.py:294-354`：`compute_cycle_status` 全文（首行 `def compute_cycle_status(`，末行 `}`）
- `server/adapter.py:358-365`：`_parse_iso_day` 全文（与上游一致，`except ValueError: return None`）
- 原局部 `from datetime import date as _date` 已删除，3 处 `_date.` 改为 `date.`（`git diff` 确认）；无其他借 `date` 名改动
- 接入点：`server/adapter.py:489-495` 构造 `cycle_status_sig` 并调用 `compute_cycle_status(cycle_status_sig, period_summary)`；`:562-563` 摘要行改为 `cycle_status["summary_line"]`；`:615` JSON 新增 `"cycle_status": cycle_status`（紧邻 `"period_summary"`）

冒烟输出（独立重跑，见第 5 项）：

```text
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': '2026-12-25', 'label': '最近 2026-12-25', 'summary_line': '最近生理期：2026-12-25'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': None, 'label': '', 'summary_line': ''}
```

说明：任务书正文预期中的 "pre/due 窗口" 分支在附录 A 上游函数中并不存在；执行方按"逐字移植、不改逻辑"保留了上游真实行为，符合以附录 A 为基准的要求，不算偏差。

---

## 2. ContentView.swift 单行改动与 `.parcels` 未动项

**PASS**

`git diff -- ios/DreamLanding/ContentView.swift` 全文仅一个 hunk、一行替换：

```diff
@@ -69,7 +69,7 @@ enum DreamTab: String, CaseIterable, Identifiable {
         }
     }
 
-    static let primaryTabs: [DreamTab] = [.home, .parcels, .settings]
+    static let primaryTabs: [DreamTab] = [.home, .settings]
     static let gaiaTabs: [DreamTab] = [.moments, .stories, .chat, .meet]
 }
```

`git diff --name-only` 不含 `AppRouter.swift`、`HomeView.swift`（两份文件零改动）。`grep -rn "\.parcels" ios/DreamLanding --include="*.swift"` 仅剩：

```text
ios/DreamLanding/Views/HomeView.swift:508:                onSwitchTab?(.parcels)
ios/DreamLanding/ContentView.swift:17:        case .parcels: return "取件码"
ios/DreamLanding/ContentView.swift:29:        case .parcels: return "快递取件码看板"
ios/DreamLanding/ContentView.swift:41:        case .parcels: return "shippingbox.fill"
ios/DreamLanding/ContentView.swift:53:        case .parcels: return DreamTheme.bentoButter
ios/DreamLanding/ContentView.swift:90:                case .parcels:
ios/DreamLanding/Services/AppRouter.swift:70:            open(.tab(.parcels))
ios/DreamLanding/Services/AppRouter.swift:112:            return .tab(.parcels)
```

另：`SignalCollector.swift.bak_1227_notif` 属既有被 `.gitignore` 忽略的旧备份（`*.bak_1227_*`），不是本次改动。枚举 case、title/subtitle/icon/theme switch、主内容区 `case .parcels:`、`HomeView:508` 卡片回调、`AppRouter:70/112` 深链全部保留，符合任务书。

---

## 3. ChatService 上传/撤回 multipart 契约逐字段核对

**PASS**

客户端实现位于 `ios/DreamLanding/Services/ChatService.swift`：`ChatUploadResponse` L313、`ChatAttDelBody` L328、`ChatAttDelResponse` L338、`uploadImage` L512、`deleteAttachment` L551、`perform` L581、`errorMessage` L616。服务端基准为 `GA家园系统/Chat/chatapp.py`：`/api/upload` L2018、`/api/att_del` L2077（该文件 mtime 2026-12-29 20:26:42，早于 S14 任务书 22:03，未在本次被改动）。

| 契约点 | 客户端事实 | 服务端事实 | 结论 |
|---|---|---|---|
| 上传 URL | `apiPrefix = baseURLString + "/api"`，`path: "/upload"`，与既有 `/msg`、`/poll` 同一前缀（线上 `/chat/api/upload`） | `@app.post("/api/upload")`（`/chat` 前缀剥除后即 `/api/upload`） | 一致 |
| 请求方法/Body | `POST`，`multipart/form-data; boundary=\(boundary)`；`boundary = "----DLBoundary" + UUID 去横线`；标准 `--boundary\r\n`、`Content-Disposition`、`\r\n\r\n`、`\r\n--boundary--\r\n` 拼接 | `request.form()` 解析 multipart/form-data | 一致 |
| 文本字段 | `name="char_id"`，值为 `charId` | `form.get("char_id")`，校验 `char in CHARS` | 一致 |
| 文件字段 | `name="file"`，`filename="img_<uuid8>.<safeExt>"` | `form.get("file")`；按 filename 后缀取 ext，仅接受 `jpg/jpeg/png/webp/gif/heic`，否则回落 `jpg` | 一致（客户端 `safeExt` 为空时回落 `jpg`） |
| 文件 MIME | `jpg/jpeg→image/jpeg`、`png→image/png`、`gif→image/gif`、`webp→image/webp`、`heic→image/heic`，默认 `application/octet-stream` | 服务端按 magic bytes 嗅探（JPEG/PNG/RIFF/GIF8/ftyp），不依赖客户端 MIME；HEIC 用 sips 转 JPEG | 一致且更严格 |
| 上传响应 | 解码 `{seq: Int, media_path: String}`（`CodingKeys.mediaPath = "media_path"`） | 返回 `{"seq": seq, "media_path": url}` | 一致 |
| 撤回 URL/Body | `POST /att_del`，JSON `{char_id, seq}`（`ChatAttDelBody` 的 CodingKeys） | `@app.post("/api/att_del")` 读 `body["char_id"]` 与 `body["seq"]` | 一致 |
| 撤回响应 | 解码 `{deleted: Bool}` 返回 `Bool` | 返回 `{"deleted": ok}` | 一致 |
| 错误提示 | 非 2xx 抛 `httpStatus(code, errorMessage)`；先读 `error`，再读 `detail`，再兜底原始响应文本前 300 字节；`perform` 带 `Accept: application/json` | `_err()` 返回 `{"error": message}` + 4xx 状态码（FastAPI 默认错误为 `detail`，客户端也兼容） | 一致，未吞错 |

补充：`ChatView.handlePicked` 的 `catch` 会 toast `上传失败：...` 并丢弃，不把失败图写入 `pendingImages`。

---

## 4. ChatView 发图链路

**PASS**

- **上传后 `pollOnce` 渲染**：`ChatView.swift:914-922` 先 append `pendingImages`，随后 `await pollOnce()`。`pollOnce`（L804-857）按 `sinceSeq` 拉取 `/poll`，`applyPoll` 过滤 `isVisibleInChat` 后把未见过的消息插入 `messages`、写入 `renderedSeqs` 并推进 `sinceSeq`；`ChatMessage.isImage`（`ChatService.swift:178`）包含 `image_in`，气泡渲染分支在 `ChatView.swift:1760/1784`。因此上传即落库的 `image_in` 行会在本次 poll 中渲染。与 web 端行为一致（web 也通过轮询渲染已上传 `image_in` 行）。
- **`removePending` 撤回**：`ChatView.swift:929-940` 从 `pendingImages` 本地移除对应项，`Task { [weak self] ... }` fire-and-forget 调用 `ChatService.deleteAttachment(charId:seq:)`；失败仅 toast `撤回图片失败：...`。`[weak self]` 避免强持有。
- **`isolated deinit` 值捕获无 self 悬垂**：`ChatView.swift:959-963` 在 `isolated deinit` 中先取两个值 `let char = digest.charId`、`let seqs = pendingImages.map(\.seq)`，再调用 `nonisolated static deleteOrphanImages(charId:seqs:)`（L950-957）；静态方法里的 `Task` 闭包只捕获参数 `charId: String` 与 `seqs: [Int]`，不引用 `self`。`withdrawOrphanImages()`（L943-948）同型。构建日志确认该 Swift 语法编译通过（`ChatView.swift` 无 warning/error）。
- **发送成功 `renderedSeqs` 去重插入**：`send(text:)`（L979-1004）先快照 `imageSeqs = pendingImages.map(\.seq)`，guard 改为 `!text.isEmpty || !imageSeqs.isEmpty`；文本为空时不追加乐观文本气泡。`performSend`（L1006-1063）传入 `imageSeqs` 调用既有 `ChatService.sendMessage(charId:text:imageSeqs:)`。成功（`realSeq > 0` 且非 `/new`）时 L1031-1035：`pendingImages.removeAll()`，并对每个 `seq in imageSeqs` 执行 `renderedSeqs.insert(seq)` 与 `sinceSeq = max(sinceSeq, seq)`；随后文本乐观气泡仍走原有 `renderedSeqs.contains(realSeq)` / `rebinding` 去重逻辑（L1038-1048）。`/new` 分支（L1012-1019）同样清空 `pendingImages` 并 poll。
- **失败保留 pending**：`realSeq <= 0` 分支（L1023-1029）与 `catch` 分支（L1055-1062）均未清空 `pendingImages`，只撤乐观文本气泡、`restoreDraft = text` 并 toast `发送失败：...`，用户可重试。全文件无失败路径误清 `pendingImages`。
- **UI 入口**：`sendDisabled`（L1569）为 `(trimmedInput.isEmpty && vm.pendingImages.isEmpty) || vm.isSending || vm.isUploading`；`sendCurrentInput`（L1700-1705）同样放行"仅图无文"并拦截上传中/发送中；`PhotosPicker` 位于输入栏左侧（L1634 起），`matching: .images`，上传中显示 `ProgressView` 且 `.disabled(uploading)`，`onChange` 调 `handlePicked` 后置 nil；`pendingTray`（L1574 起）仅在非空时显示，56×56 缩略图 + 右上角 X 调 `removePending`。上限 3 张在入口与上传成功后二次校验，超限调 `att_del` 撤回刚上传的孤儿图。`downscaledJPEG`（L965-975）逐字采用任务书 ImageIO 配方（仅增加 `private`）。

---

## 5. 独立重跑 py_compile 与 4 组冒烟

**PASS**（输出原文）

命令（工作目录 `DreamLanding`）：

```bash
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

```text
COMPILE_OK
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': True, 'phase': 'menstrual', 'day_num': 3, 'start_date': '2026-12-25', 'label': '月经第3天', 'summary_line': '生理期：月经第3天'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': '2026-12-25', 'label': '最近 2026-12-25', 'summary_line': '最近生理期：2026-12-25'}
{'in_period': False, 'phase': '', 'day_num': None, 'start_date': None, 'label': '', 'summary_line': ''}
```

与 `S14_DONE.md §3.1` 声称的输出逐字符一致。字节码缓存写入 `/tmp/dl_pycache`，且设置 `PYTHONDONTWRITEBYTECODE=1`，复核后仓库内无 `__pycache__` / `.pyc`。

---

## 6. 构建日志核验

**PASS**

`/tmp/dl_s14_build.log`（mtime 2026-12-29 22:11:38）头部命令与任务书 §5.2 一致（`-derivedDataPath /tmp/dl_dd_s14 ... clean build`，`OTHER_SWIFT_FLAGS=$(inherited) -disable-sandbox`），日志包含 `ChatView.swift`、`ChatService.swift`、`ContentView.swift` 的实际 `SwiftCompile` 记录；改动文件 mtime 最晚为 `ChatView.swift` 22:11:15，构建起始 22:11:21，日志晚于最终改动。

尾部标记：

```text
16:** CLEAN SUCCEEDED **
1389:** BUILD SUCCEEDED **

...
** BUILD SUCCEEDED **

EXIT=0
```

- `error:` 计数：`0`
- warning 统计：按唯一 `file:line:col` 为 **9** 条（按唯一 `file:line` 为 **7** 条，均 ≤ 9），全部为既有文件：
  - `PickupCodeParser.swift:3:1`、`:58:25`、`:58:42`
  - `ShiftOCRParser.swift:3:1`、`:164:25`、`:164:42`
  - `SignalCollector.swift:556:33`、`:784:51`
  - `SettingsView.swift:867:21`
- 与 `S13_DONE.md` 记录的 warning 集合逐项一致；`ContentView.swift` / `ChatService.swift` / `ChatView.swift` 零 warning。

---

## 7. git 状态与仓库内临时文件

**PASS**

审计开始时（写入本报告前）`git status --porcelain` 原文：

```text
 M ios/DreamLanding/ContentView.swift
 M ios/DreamLanding/Services/ChatService.swift
 M ios/DreamLanding/Views/ChatView.swift
 M server/adapter.py
?? docs/tasks/S14_DONE.md
?? docs/tasks/S14_TASK.md
```

- 4 个 M 全部为任务书允许改动的 4 个文件；2 个 `??` 为 `S14_TASK.md`、`S14_DONE.md` 文档。
- `git diff --cached --stat` 为空，`git diff --cached --name-only` 为空：无 staged、未 `git add` / `git commit`。
- 仓库内 `find . -name '__pycache__' -o -name '*.pyc'` 为空；无 S14 产生的 `.tmp` 等临时文件。既有被忽略的 `.DS_Store`、`*.bak_1227_*` 旧备份与 `server/data/*.db`（运行中的 8795 服务写入、被 `.gitignore` 忽略）不属于本次 S14 产物。
- 未触碰禁区文件：`server/app.py`（mtime 2026-12-27 12:14:35）、`server/storage.py`（2026-12-27 00:27:35）无改动；`GA家园系统/Chat/chatapp.py`（mtime 2026-12-29 20:26:42）早于 S14 任务开始。
- 写入本报告后 `git status --porcelain` 将多出预期中的 `?? docs/tasks/S14_AUDIT.md`（4 个 M + 3 个 `??` 文档），无其他变化。

---

## 观察项（非 FAIL，不影响判定）

1. **上游函数本身无 pre/due 分支**：任务书 §2 预期文字提到"phase pre/due 视窗口"，但附录 A 上游源码没有该分支；执行方以附录 A 逐字移植为准，行为正确，仅任务书文字与上游源码存在描述差异。
2. **上传后 poll 失败的本地显示边界**：`handlePicked` 依赖上传成功后立即 `pollOnce()` 把 `image_in` 行拉入消息流；若该次 poll 恰好网络失败，图片行在本次会话可能直到重进历史才显示（服务端数据不丢，发送仍成功）。`S14_DONE.md §4.3` 已如实记录。
3. **`removePending` 只清托盘与撤回服务端行**：已完成 `pollOnce` 渲染的本地图片气泡不会立即从 `messages` 移除（web 端 `dropAtt` 同样只调 `att_del` 并清 pending，行为一致）；属既有对齐设计。
4. **发送在途并发选图**：发送请求在途时 PhotosPicker 仍可选图并 append 到 `pendingImages`，成功返回后的 `pendingImages.removeAll()` 会一并清掉新图托盘项（任务书明确要求成功时 `removeAll`，属规范内实现；极低概率交互边界）。
5. **真机全链路未实测**：`S14_DONE.md §3.4` 已说明模拟器受 node PATH 限制未点开 PhotosPicker，上传/挂载/撤回全链路待真机真实服务端验收；任务书允许"不可用就明说，不算失败"。

## 审计声明

本次审计仅读取源码、git 元数据、`/tmp/cycle_func.txt` 与 `/tmp/dl_s14_build.log`，在 `/tmp` 下执行只读冒烟与字节码编译；未修改任何源码，未 `git add`/`git commit`，未重启或触碰 8795 服务；唯一写入文件为本报告。
