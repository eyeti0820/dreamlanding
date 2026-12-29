# S14 任务书：生理期统一口径 / 侧边栏去取件码 / 聊天发图入口（DSH 执行版）

- 日期：2026-12-29
- 派单：主会话（小梅）研究规划 → DSH headless 执行
- 执行：DSH（--profile headless）
- 性质：server/adapter.py（纯 Python，不重启服务）+ iOS ContentView/ChatView/ChatService
- 参考：docs/tasks/S13_TASK.md（格式与 build 命令范式）、上游仓库 commit fcc8c52（仅取 compute_cycle_status 思路）

## 0. 背景与总原则

主人要三件事（本次只做 iOS + 本仓库 server，不碰 GA家园系统/Chat 服务端）：

1. **生理期状态口径升级**：把上游 fcc8c52 的 `compute_cycle_status()` 统一口径移植到 `server/adapter.py`，让 App 摘要文本与 JSON 都带"第 X 天/预测临近"级别信息。
2. **侧边抽屉去掉"取件码"第二项**：只从菜单列表移除，不做功能删除。
3. **聊天发图入口**：ChatView 输入栏加图片按钮 → 上传 → 预览托盘 → 随文本一起发送（对齐家园 web 端 M3 行为）。

铁律：
- **只改 `ios/DreamLanding/` 与 `server/adapter.py`**；不改 GA家园系统/Chat/chatapp.py、web/index.html、本仓库 app.py/storage.py。
- 不 `git add` / `git commit`（由主会话统一 commit）。
- 不重启 DreamLanding server（8795 常驻）；改完 py_compile + 纯函数冒烟即可。
- 行号是派单时快照，patch 前先重读对齐；file_patch old_content 必须从文件原样复制。
- 用 `/Applications/Xcode.app/Contents/Developer/usr/bin/git`。

## 1. 已核实现状（勿重复考古）

### 1.1 生理期（本仓库 server/adapter.py，544 行）
- L393-411：chibi 姿势逻辑里已有 in_period 判断（保持不动）。
- L481-484（`build_clean_summary` 内）：`summary_text` 仅输出 `生理期：进行中` / `最近生理期：{date}` 两态。
- L536：JSON 已含 `period_summary`（storage.get_period_summary() 形状 = `{count, latest:{start_date,end_date,...}, avg_cycle_days, predicted_next_start}`，与上游 compute_cycle_status 兼容）。
- L481 附近摘要输入里有周期信号（生理期 sig，字段 `value` 为 "on"/"off" 或布尔，见 chibi 逻辑 L393-411 的取法——照抄现有读法）。
- 上游函数已提取至 /tmp/cycle_func.txt（含 `_parse_iso_day` 助手 + `compute_cycle_status` 全文），**逐字移植**，不要自己发挥。
- 本仓库 adapter.py **没有** `_parse_iso_day`，需一并加入。`date` 已在文件内可用（有 `from datetime import date as _date` 的局部导入，顶部导入为 `from datetime import datetime, timezone`——把顶部改为 `from datetime import datetime, timezone, date` 并删掉局部别名 import，或按文件现状选择最小改法）。

### 1.2 取件码（ios/DreamLanding/ContentView.swift）
- L72：`static let primaryTabs: [DreamTab] = [.home, .parcels, .settings]` —— sideDrawer 的 ForEach 渲染这三张卡。
- 保留：`DreamTab` 枚举的 `.parcels` case、label/icon/theme 的 switch case、主内容区 `case .parcels:`（L90）——HomeView L508 `onSwitchTab?(.parcels)` 与 AppRouter L70/112 深链仍在用。
- 改动 = 仅 L72 去掉 `.parcels`。改完 grep `.parcels` 确认无编译孤儿（switch 全覆盖枚举 case，保留 case 就不报错）。

### 1.3 发图（ios/DreamLanding/Services/ChatService.swift + Views/ChatView.swift）
- **服务端协议**（GA家园系统/Chat/chatapp.py，只读参考）：
  - `POST /chat/api/upload`：multipart/form-data，字段 `char_id`(text) + `file`(binary, 文件名带 .jpg/.png/.gif/.webp/.heic 扩展名)；≤16MB；magic bytes 嗅探，HEIC 服务端转 JPEG。返回 `{"seq": Int, "media_path": "/media/in/xxx"}`。上传即在 DB 落一条 `image_in` 行（role=user, content="[图片]"）。
  - `POST /chat/api/msg`：body `{char_id, text, image_seqs:[Int]}`；text 与 image_seqs 至少其一；image_seqs 去重后 ≤3（前端先限 3），seq 必须属于本 char 的 user image_in 行；text ≤4000。
  - `POST /chat/api/att_del`：body `{char_id, seq}` → `{"deleted": Bool}` 撤回未挂载的已上传图（DB 行+文件）。
  - `GET /chat/api/poll`：不过滤 image_in 行——**上传成功后数秒内轮询会把图片行渲染进消息流**（web 端亦如此，iOS 镜像即可）。
- **ChatService.swift 现状**：L316 `ChatSendBody` 已含 `image_seqs`；L470 `sendMessage(charId:text:imageSeqs:[Int] = [])` 已支持带图发送——**无需改发送**，只需新增 upload/att_del 两个方法。L396-402：线上 API 前缀 = `/chat/api`（baseURLString + apiPrefix，multipart 用同一 apiPrefix 拼 `/api/upload`）。
- **ChatView.swift 现状**：
  - ChatRoomViewModel = `@StateObject`（L995，按聊天会话持有，导航 pop 时销毁 → deinit 可做孤儿撤回）。
  - 收图渲染已完整：isImage 消息气泡 + 大图 lightbox（L1527-1611），ChatMessage 已建模图片。
  - 发送链路 L852-915：`send(text:)` 乐观 UI → `performSend` → `ChatService.sendMessage` → renderedSeqs 去重 + sinceSeq 推进 + pollOnce。
  - 输入栏 L1423-1465：HStack{ TextField, 发送 Button }，sendDisabled = `trimmedInput.isEmpty || vm.isSending`（L1419-1421）。
  - 部署目标 iOS 17.0 → 可用 PhotosPicker（import PhotosUI）。项目尚无 PhotosUI import。

## 2. 改动①：server/adapter.py 移植 compute_cycle_status

1. 在 adapter.py 顶部 datetime 导入处补 `date`（最小改法）。
2. 在模块级（建议 chibi 逻辑函数之前）逐字加入 /tmp/cycle_func.txt 里的 `_parse_iso_day` 与 `compute_cycle_status`（上游实现，勿改逻辑；只允许改缩进位置适应本文件）。
3. `build_clean_summary` 内：
   - 构造 `cycle_sig` dict：用本文件现有读法（L393-411 同款取值）组装 `{"value": ...}`；找不到就传 `None`。
   - `period_summary` 变量取现有 L536 塞进 JSON 的那个 dict。
   - 调 `compute_cycle_status(cycle_sig, period_summary)` 得 `cycle_status`。
   - `summary_text` 的生理期行替换为 `cycle_status["summary_line"]`（保留原行的前缀风格，如原来是 `生理期：进行中` → 新行直接用 summary_line，其格式已是 `生理期：进行中/第X天` 风格；确保非生理期且有历史时用 `最近生理期：{date}`，逻辑函数内已含）。
   - JSON dict 新增 `"cycle_status": cycle_status` 键（放在 `period_summary` 旁）。
4. **不许**改 app.py、storage.py、GA家园系统任何文件；不许动 8795 进程。

验证：
```bash
cd "/Users/potato/土小豆/系统代码/DreamLanding"
python3 -m py_compile server/adapter.py && echo COMPILE_OK
python3 - <<'EOF'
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
预期：进行中→`in_period True + day_num 3`；关+历史→`in_period False, phase pre/due 视窗口, label 最近…`；无历史→全 None/false 不崩。把 4 组输出贴进交付报告。

## 3. 改动②：ContentView.swift primaryTabs

L72 改为：
```swift
static let primaryTabs: [DreamTab] = [.home, .settings]
```
仅此一行。enum/switch/深链/HomeView 卡片全部保留。验证见 §5 build。

## 4. 改动③：聊天发图（iOS 端完整链路）

### 4.1 ChatService.swift 新增（照 sendMessage 的请求/错误处理风格）

```swift
/// POST /chat/api/upload multipart(file+char_id) → {seq, media_path}
static func uploadImage(charId: String, data: Data, fileExtension: String) async throws -> ChatUploadResponse
/// POST /chat/api/att_del {char_id, seq} → {deleted}
static func deleteAttachment(charId: String, seq: Int) async throws -> Bool
```
- `ChatUploadResponse: Decodable { let seq: Int; let mediaPath: String; enum CodingKeys: String, CodingKey { case seq; case mediaPath = "media_path" } }`
- multipart 手拼 body：随机 boundary；`char_id` 文本字段；`file` 字段 filename=`img_<uuid8>.<ext>`，Content-Type 按 ext（jpg→image/jpeg, png→image/png, gif→image/gif, webp→image/webp）。请求头 `Content-Type: multipart/form-data; boundary=...`。apiPrefix 拼路径，错误映射复用现有 perform/makeRequest 风格（404/400 时读服务端 detail 提示）。

### 4.2 ChatRoomViewModel 新增状态与方法

- `struct PendingImage: Identifiable { let id: UUID; let seq: Int; let mediaPath: String; let thumbnail: UIImage? }`
- `@Published var pendingImages: [PendingImage]`、`@Published var isUploading: Bool`（上传中）。上限 3 张（第 4 张 toast"一次最多带3张图"）。
- `func handlePicked(item: PhotosPickerItem)`：`loadTransferable(type: Data.self)` 取 Data → 降采样（见 4.4）→ `isUploading=true` 上传 → 成功 append pendingImages + `await pollOnce()`（服务端已落行，立即取回渲染，对齐 web）→ 失败 toast 并丢弃。GIF（前 6 字节 "GIF8"）跳过降采样直传原图。
- `func removePending(_ id: UUID)`：本地移除 + fire-and-forget `deleteAttachment`（失败仅 toast）。
- `func withdrawOrphanImages()`：遍历 pendingImages 逐个 att_del；在 **deinit** 里以值捕获（charId + seqs）触发 `Task { ... }`（deinit 里不能引用 self 属性，捕获后调用 ChatService 静态方法）。若 deinit 时机不可靠（实测 VM 常驻），退而求其次：不改生命周期，仅在文档记录"未发送已上传图会留存为 image_in 行，可长按删除"，不许为此重构导航。
- `send(text:)` → 签名改 `send(text: String)`（不变）+ 新分支或改 `sendCurrentInput`（ChatView 侧）：允许 `text 空但 pendingImages 非空`。performSend 改带 `imageSeqs: [Int]`：
  - guard：`!text.isEmpty || !imageSeqs.isEmpty`；文本空时不插乐观文本气泡（图片行由 poll 渲染，勿手动插）。
  - 成功（response.seq>0 且非 /new）：`pendingImages.removeAll()`、对 imageSeqs 逐个 `renderedSeqs.insert`/`sinceSeq=max`；其余复用现有去重逻辑。
  - 失败：**保留 pendingImages** + restoreDraft + toast（用户可重试）。
  - `/new` 分支（isNew==true）同样清空 pendingImages。
- 现有 `sendDisabled`（L1419）改：`(trimmedInput.isEmpty && vm.pendingImages.isEmpty) || vm.isSending || vm.isUploading`。

### 4.3 ChatView UI（输入栏区）

- `import PhotosUI`（文件顶部）。
- `@State private var pickedItem: PhotosPickerItem?`；photo 按钮 = `PhotosPicker(selection: $pickedItem, matching: .images)` label `Image(systemName: "photo")`（28pt frame，ChatPalette.secondaryText 风格），`.onChange(of: pickedItem)` → `vm.handlePicked(item)` 后置 nil（允许多选连续拍）。上传中该按钮换 `ProgressView()`。
- pending 托盘：仅 `!vm.pendingImages.isEmpty` 时显示，置于 inputBar 上方：HStack(ScrollView 横向) 56×56 圆角 8 缩略图 + 右上角 X 小按钮（removePending）。
- 图片源权限：PhotosPicker 在 iOS 17 无需额外 Info.plist 授权（PHPicker 免权限）。不改 Info.plist。

### 4.4 降采样配方（ImageIO，勿用 UIImage 逐像素）

```swift
static func downscaledJPEG(_ data: Data, maxPixel: CGFloat = 1920, quality: CGFloat = 0.85) -> Data? {
    let src = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
    guard let src, let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixel
    ] as CFDictionary) else { return nil }
    let out = UIImage(cgImage: cg).jpegData(compressionQuality: quality)
    if let out, out.count > 8 * 1024 * 1024 { return UIImage(cgImage: cg).jpegData(compressionQuality: 0.6) }
    return out
}
```
放在 ChatService 或 VM 的 private helper 均可。视频/实况选 `.images` 已过滤。

## 5. 验证（全部必做，输出贴交付报告）

1. **server**：§2 的 py_compile + 4 组冒烟输出。
2. **iOS clean build**（S13 同款命令，逐字照抄）：
```bash
cd "/Users/potato/土小豆/系统代码/DreamLanding/ios" && \
/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s14 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' \
  clean build > /tmp/dl_s14_build.log 2>&1
```
要求 `** BUILD SUCCEEDED **`，warning 数不高于基线 9 条（按唯一 file:line 去重，与 S13 报告的集合对比）。
3. **静态走查**：`grep -n "\.parcels" ios/DreamLanding`（应仅剩 enum/switch/深链，无 primaryTabs）；`git diff --stat` 确认未碰 GA家园系统与 app.py/storage.py。
4. **模拟器冒烟（尽力而为）**：若 Xcode 设备窗口可用，装 app 到模拟器，进聊天页点 photo 按钮确认 PhotosPicker 弹出即可（发图全链路需真机+真实服务端，留给主人）。不可用就明说，不算失败。

## 6. 交付

写 `docs/tasks/S14_DONE.md`（格式抄 S13_DONE.md）：逐项改动 diff 位置、验证输出原文、遗留风险（如孤儿撤回时机实测结论）。**不 commit**。改动的临时文件（/tmp 不算）清理干净。

## 7. 审计钩子（供后续 DSH 审计子代理对照）

审计重点：①compute_cycle_status 与上游逐字一致性（diff /tmp/cycle_func.txt vs 新 adapter.py 段落）；②primaryTabs 单行改动未伤深链；③multipart boundary/Content-Type 正确、上传失败路径不吞错；④pendingImages 失败保留、成功清空、deinit 值捕获无 self 悬垂；⑤py_compile+build 日志真实性。

## 附录 A：上游 fcc8c52 参考源码（逐字移植基准）

```python
def compute_cycle_status(
    cycle_sig: Optional[Dict[str, Any]],
    period_summary: Optional[Dict[str, Any]],
    today: Optional[date] = None,
) -> Dict[str, Any]:
    """Single source of truth for menstrual status shared by App summary and GA."""
    cur_day = today or date.today()
    cycle_val = (
        cycle_sig.get("value")
        if isinstance(cycle_sig, dict) and cycle_sig.get("status") == "ok" and isinstance(cycle_sig.get("value"), dict)
        else {}
    )
    latest = period_summary.get("latest") if isinstance(period_summary, dict) else None
    latest = latest if isinstance(latest, dict) else None

    sig_start = _parse_iso_day(cycle_val.get("last_start"))
    rec_start = _parse_iso_day(latest.get("start_date")) if latest else None
    rec_end = _parse_iso_day(latest.get("end_date")) if latest else None

    in_period = bool(cycle_val.get("in_period"))
    if not in_period and rec_start is not None:
        if rec_end is not None:
            in_period = rec_start <= cur_day <= rec_end
        else:
            # Match HomeView PeriodCardDisplayState default menstrualLen = 5 (days 1..5 => diff 0..4)
            in_period = 0 <= (cur_day - rec_start).days < 5

    # Prefer the most recent valid start date not in the future
    candidates = [d for d in (sig_start, rec_start) if d is not None and d <= cur_day]
    ref_start: Optional[date] = max(candidates) if candidates else (rec_start or sig_start)
    last_start_str = ref_start.isoformat() if ref_start is not None else ""

    day_num: Optional[int] = None
    phase = ""
    label = ""
    summary_line = ""

    if in_period:
        phase = "menstrual"
        if ref_start is not None:
            d = (cur_day - ref_start).days + 1
            if 1 <= d <= 15:
                day_num = d
        if day_num is not None:
            label = f"月经第{day_num}天"
            summary_line = f"生理期：{label}"
        else:
            label = "进行中"
            summary_line = "生理期：进行中"
    elif last_start_str:
        label = f"最近 {last_start_str}"
        summary_line = f"最近生理期：{last_start_str}"

    return {
        "in_period": in_period,
        "phase": phase,
        "day_num": day_num,
        "start_date": last_start_str or None,
        "label": label,
        "summary_line": summary_line,
    }



def _parse_iso_day(value: Any) -> Optional[date]:
    raw = str(value or "").strip()[:10]
    if not raw:
        return None
    try:
        return date.fromisoformat(raw)
    except ValueError:
        return None


```
