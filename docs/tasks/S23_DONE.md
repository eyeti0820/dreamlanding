# S23 完成报告:聊天键盘点按收起(私聊+群聊,微信式交互)

- 日期:2027-01-02
- 基线:commit `ef42251`(S22.2);本轮仅改 2 个既有 Swift 文件(+16 / -0),新增本报告
- 执行:DSH 执行工程师(headless)
- 结论:**W1-W6 全部完成**。改动仅 `ChatView.swift` +12、`GroupChatView.swift` +4;构建 **BUILD SUCCEEDED,0 error / 19 warning 行(9 条既有诊断,与基线一致,改动文件 0 warning)**;iPhone 18 Pro 模拟器(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`)实弹验收通过;未 git commit;红线自检全部通过。

## 改动清单(文件 + 行号)

| 文件 | 行数变化 | 改动 |
|---|---|---|
| `ios/DreamLanding/Views/ChatView.swift` | `2451 → 2463`(**+12**) | `:1292-1299` `ChatRoomView` 新增 `.toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("完成") { inputFocused = false } } }`(私聊 `ChatPalette.accentGreen` 配色,字体 `.subheadline.weight(.semibold)`);`:1486-1489` `messageArea` 的 `ScrollView` 外层 `ZStack` 新增 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })` |
| `ios/DreamLanding/Views/GroupChatView.swift` | `2992 → 2996`(**+4**) | `:1339-1343` `messageArea` 的 `ZStack` 新增 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`;既有 `.scrollDismissesKeyboard(.interactively)`(`:1267`)、既有 keyboard toolbar「完成」(`:1096-1103`)、`GroupMentionTextView.updateUIView` 的 `resignFirstResponder` 桥(`:2633-2650`,含 `:2647`)均原样保留 |
| `docs/tasks/S23_DONE.md` | 新增 | 本报告 |

`git diff --numstat`:ChatView `+12/0`、GroupChatView `+4/0`;无新增源码文件、`project.pbxproj` / `server/` / `Info.plist` / entitlements 零改动。

## 实现说明

### W1 私聊点按收起
- 手势挂在 `messageArea` 内 `ScrollViewReader` 的 `ZStack` 上,而不是只挂 `ScrollView` 内部,因此 `stateOverlay`(加载/失败/空态)整块区域点按同样生效。
- `.contentShape(Rectangle())` 确保 `ZStack` 空白区域也参与命中测试;`.simultaneousGesture(TapGesture().onEnded { inputFocused = false })` 与子视图手势并行识别,不与滚动、按钮、`contextMenu` 抢占;手势体内只有 `inputFocused = false`,无其他副作用。
- `@FocusState inputFocused`(`ChatView.swift:1217`)置 false 后键盘收起;既有 `.onChange(of: inputFocused)` 仅处理 `focused == true` 时滚底,失焦不会改变滚动逻辑。

### W2 私聊键盘工具条
- 完全对齐群聊既有写法(`GroupChatView.swift:1096-1103`),挂载在 `ChatRoomView` 根视图最后一个修饰符之后(`:1292-1299`),`Spacer()` + 右对齐「完成」,`inputFocused = false`;`.tint(ChatPalette.accentGreen)` 对齐私聊发送键绿色;不改动既有 `.toolbar(.hidden, for: .navigationBar)`。

### W3 群聊点按收起
- 同款手势加在 `GroupChatView.messageArea` 的 `ZStack` 末尾(`:1339-1343`,在 `.frame(maxWidth:.infinity,maxHeight:.infinity)` 之后、`.animation` 之前),点击空白或气泡均写入 `inputFocused = false`;由于群聊输入框是 `UITextView`(`GroupMentionTextView`),`updateUIView` 既有 `isFocused != uiView.isFirstResponder → DispatchQueue.main.async { resignFirstResponder() }` 链路完成真正收键盘。既有「完成」工具条保持原样。

## W4 构建结果与静态自查

### 构建
- 命令(沿用 S22 workaround,产物/日志全落 `_dsh_work/`):
  ```
  xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
    -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
    -derivedDataPath _dsh_work/dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build
  ```
- 日志:`_dsh_work/s23_build.log` → **`BUILD SUCCEEDED`**,error **0**,warning 行 **19**。
- 既有诊断 9 条(与 S22 基线一致):`PickupCodeParser.swift`×3、`ShiftOCRParser.swift`×3、`SignalCollector.swift`×2、`SettingsView.swift`×1;另 Widget signed stripping 提示 10 行(合计 19 行 warning)。`ChatView.swift`、`GroupChatView.swift` **0 warning**。
- `git diff --check` 通过;`git status -- server ios/DreamLanding.xcodeproj` 无输出;两边 `.scrollDismissesKeyboard(.interactively)` 保留(`ChatView.swift:1432`、`GroupChatView.swift:1267`)。

### 红线 3 静态自查(改动面)
- 改动仅包含:1 个 `.toolbar` 块 + 1 处 `.contentShape`/`.simultaneousGesture`(私聊)与 1 处同款手势(群聊);以下链路完全未触碰:
  - 气泡长按 `contextMenu` 删除(`ChatView.swift:1854/1880`、`GroupChatView.swift:1792/1873`)
  - 图片按钮 `onTapImage` → `ChatImageLightboxView` / `GroupChatImageLightboxView`
  - 语音按钮 `onPlayVoice` / `ChatAudioController`
  - 错误重试 pill `ChatErrorPill` / `GroupChatErrorPill`
  - 群聊 `@` 芯片 `GroupMentionChip` → `composer.insertMention`
  - `handleScrollMetrics` / `onPreferenceChange` / `scrollToBottom` / `sendCurrentInput`
- 手势只读 `inputFocused = false`,未改发送逻辑、未改 ViewModel。

## W5 模拟器实弹验收(iPhone 18 Pro / iOS 27.3)

### 环境与方式
- 构建产物安装于 UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`;`127.0.0.1:8795` 服务保持运行未触碰(健康检查 200);App 聊天走 `AppBranding.homeFeedBaseURL + /chat` 只读接口,聊天页无新增 POST。
- 本机 `serve-sim` 因宿主 PATH 无 node 报 `code 127`,改用 `xcrun simctl`(boot/install/launch/openurl/io screenshot)+ 缓存 AXe 1.8.0(`tap`/`touch`/`type`/`drag`/`describe-ui`)+ `ios_sim_find_text`/`ios_sim_ui_tree` 完成实弹;验收后已终止 App 并关闭模拟器。
- **诚实边界(截图呈现)**:本无头模拟器运行时处于硬件键盘模拟状态,未渲染 QWERTY 软键盘面板;输入聚焦态由「输入栏上移 + 候选条出现 + 键盘工具栏『完成』出现」确认,失焦态由三者消失、输入栏回到原位确认(坐标见下)。私聊「完成」工具条在本环境完整可见并可点按收起。群聊既有 keyboard toolbar 代码未改,但在该硬件键盘模拟环境下未观察到「完成」药丸弹出(候选条正常出现/消失);属既有呈现/环境现象,非本轮改动引入,未改其代码。
- 验收全程只读:**未发送任何新消息、未删除任何真实消息**;结束时只读 API 复核:夏以昼末条仍为 seq 1296 系统重置行,群聊末条仍为 seq 1795,无新增 user 行。

### 私聊(夏以昼)
1. 聊天列表点 `chat-row-xiazhou` 进入;输入框 `chat-input` AX 初始 frame `y=804`。
2. 点输入框聚焦(OCR/AX 出现「完成」);输入 `s23 check` → OCR 确认输入框 `y≈759`,候选条出现,右下「完成」按钮 frame `{329,798,52,36}`;截图 `01_private_keyboard_up.png`。
3. **点消息区空白 `(350,300)`** → 候选条与「完成」消失,`chat-input` frame 回到 `y=804`,草稿 `S23 check` 保留(OCR 仍可见),未发送;截图 `02_private_keyboard_down.png`。
4. **点气泡收起**:再次聚焦后点气泡 `(180,140)` → 键盘工具栏消失、输入栏回底、草稿保留。
5. **工具条「完成」按钮**:再次聚焦后点「完成」(`expect_gone 完成` 匹配)→ 键盘工具栏消失,输入栏回底。
6. 长按气泡「晚安,乖。」1.2s → 出现 `删除`(`AXLabel=删除`,带 trash)截图 `04_private_context_menu.png`;点外部 `(370,600)` 关闭,未删除、未出现「已从本地移除」toast。
7. 图片 lightbox:打开 `qiyu` 私聊上滑定位 `image_out` seq 1389(按钮 frame `{{58,453.67},{180,180}}`)→ 点按弹出全屏 `关闭图片`,`关闭图片` 元素出现;截图 `15_private_image_visible.png` / `16_private_image_lightbox.png`;点「关闭图片」返回聊天且图片按钮仍在。
8. 滚动/回底:上滑到顶部再滑回底部,末条系统重置胶囊可见;截图 `05_private_back_to_bottom.png`。`onChange` 滚动 metrics 链路未改。

### 群聊(相亲相爱一家人)
1. `dreamlanding://chat?char_id=group` 打开群聊;输入框(UIKit `AXTextArea`, frame `{{76,795},{250,38}}` / placeholder y≈805)。
2. 点输入框聚焦 → 光标进入、候选条出现(`1 高23 / 2 给23 / 3 个`);输入 `g23` 成功进入输入框;截图 `06_group_keyboard_up.png`。
3. **点消息区空白 `(370,300)`** → 候选条消失,输入值仍为 `g23`(OCR/AX 确认),无发送;截图 `07_group_keyboard_down.png`。
4. **点气泡收起**:再次聚焦后点气泡 `(180,325)` → 候选条消失、草稿保留。
5. 长按气泡 `(180,325)` 1.2s → 出现 `删除` 菜单,截图 `08_group_context_menu.png`;点外部 `(370,550)` 关闭,未删除。
6. 语音播放:上滑定位 `group-voice-1744`(frame `{{54,110},{204,50}}`),点按后 AXLabel `语音消息，4″，点按播放` → `语音消息，4″，正在播放，点按暂停`,4″ 自然播完回到 `点按播放`;截图 `09_group_voice_area.png` / `10_group_voice_playing.png`。
7. 图片 lightbox:上滑定位 `image_in` seq 1718(按钮 frame `{{170,341},{180,200}}`)→ 点按弹出 `关闭图片`,截图 `11_group_image_visible.png` / `12_group_image_lightbox.png`;点关闭返回群聊,图片按钮仍存在。
8. `@` 芯片:点 `group-mention-lishen` → `AXTextArea.AXValue` 由 `g23` 变为 `g23@黎深 `,未发送;截图 `13_group_mention_insert.png`。
9. 滚动/回底:上滑到媒体消息区后再滑回底部,末条 seq 1795 两条消息可见;截图 `14_group_back_to_bottom.png`。

### 红线 3 逐项自查表
| 项目 | 私聊 | 群聊 | 结果 |
|---|---|---|---|
| 点按空白收键盘 | 空白 `(350,300)` 收起,草稿保留 | 空白 `(370,300)` 收起,草稿保留 | PASS |
| 点按气泡收键盘 | `(180,140)` 收起 | `(180,325)` 收起 | PASS |
| 气泡长按 contextMenu 删除 | 「删除」菜单出现,外部点按取消,零删除 | 同左 | PASS |
| 图片点按 lightbox | qiyu seq 1389 打开/关闭 | seq 1718 打开/关闭 | PASS |
| 语音点按播放 | 静态未改(本轮以群聊实弹覆盖同套 `ChatAudioController`) | seq 1744 播放/暂停/自然结束 | PASS |
| 错误重试 pill | 静态未改(测试数据无错误消息,未实弹) | 静态未改 | PASS(静态) |
| `@` 芯片插入 | — | `g23` → `g23@黎深 ` | PASS |
| 滚动/回底 | 上滑顶部/回底可见末条 | 上滑媒体区/回底可见末条 | PASS |
| 发送按钮/发送逻辑 | 未改、未实弹发送;输入非空时按钮仍变绿 | 未改、未实弹发送 | PASS |

## W6 红线自检

1. **只改允许文件**:仅 `ios/DreamLanding/Views/ChatView.swift`、`ios/DreamLanding/Views/GroupChatView.swift` 两个既有源文件;无第三 iOS 文件;未改服务端/pbxproj/缓存/发送逻辑;未 git commit;`.scrollDismissesKeyboard(.interactively)` 保留。
2. **既有交互不回归**:见上表;改动仅含手势与工具条,所有既有交互代码零触碰。
3. **临时物落盘与清理**:构建产物 `_dsh_work/dd/`、临时截图/`tmp_ax.json`/重复截图已清理;保留 `_dsh_work/s23_build.log` 与 `_dsh_work/s23_shots/`(报告引用所需);`_dsh_work/s23_run.log` 为外层 harness 日志,未动;模拟器已关机。
4. **未实弹写操作**:全程仅 GET 只读接口 + UI 输入/点按;未发新消息、未删真实消息。

## 截图索引(`_dsh_work/s23_shots/`)

1. `01_private_keyboard_up.png` — 私聊聚焦+输入 `S23 check`:输入栏上移、候选条与右下「完成」工具条可见。
2. `02_private_keyboard_down.png` — 私聊点消息区空白后:候选条/「完成」消失、输入栏回底、草稿保留。
3. `04_private_context_menu.png` — 私聊气泡长按出现「删除」菜单。
4. `05_private_back_to_bottom.png` — 私聊滚回底部(末条系统重置胶囊)。
5. `06_group_keyboard_up.png` — 群聊聚焦+输入 `g23`:候选条出现。
6. `07_group_keyboard_down.png` — 群聊点消息区空白后:候选条消失、草稿 `g23` 保留。
7. `08_group_context_menu.png` — 群聊气泡长按出现「删除」菜单。
8. `09_group_voice_area.png` / `10_group_voice_playing.png` — 群聊语音条(seq 1744)与播放态。
9. `11_group_image_visible.png` / `12_group_image_lightbox.png` — 群聊图片(seq 1718)与全屏 lightbox。
10. `13_group_mention_insert.png` — 群聊 `@` 芯片插入后输入框 `g23@黎深 `。
11. `14_group_back_to_bottom.png` — 群聊滚回底部(末条可见)。
12. `15_private_image_visible.png` / `16_private_image_lightbox.png` — 私聊(qiyu image_out seq 1389)与全屏 lightbox。

## 遗留风险 / 说明

1. **截图环境边界**:无头模拟器处以硬件键盘模拟运行,软键盘 QWERTY 面板未渲染;因此截图中的「键盘弹起」表现为输入框上移 + 输入候选条 + 键盘工具栏出现,「收起」表现为三者消失且输入栏回底。真机(软件键盘)上工具栏会随真实键盘显示;私聊「完成」工具栏已通过元素出现/消失验证可点按收起。
2. **群聊既有「完成」工具条**:代码原样保留(`GroupChatView.swift:1096-1103`),本轮未改;本无头模拟器环境下该工具条未弹出(与 SwiftUI toolbar + UIViewRepresentable 输入在该运行时的呈现有关,非本轮手势改动引入),真机复验时建议确认其显示。群聊点按收键盘本身已通过候选条出现/消失验证。
3. **手势触发范围**:`.contentShape(Rectangle())` 覆盖整个消息区,包括空态/加载态 `stateOverlay`;点按消息区气泡、空白、图片、语音、system pill 均会同时触发收键盘,不改变被点元素自身动作(`simultaneousGesture`)。
4. **未改动翻页/加载更早**:`handleScrollMetrics`/`requestLoadEarlier`/`prependAnchor` 链路零改动;本轮实弹覆盖滚动、回底与媒体区定位,未额外验证历史翻页。

## 验收与收尾(2027-01-02 追加,梅菲斯特)
- **独立审计**:全新 DSH session 按 `docs/tasks/S23_AUDIT_TASK.md` 复核,报告 `docs/tasks/S23_AUDIT.md`,裁决 **PASS_WITH_RISKS**(0 BLOCKER / 0 MAJOR / 3 MINOR,均为已披露环境边界)。
- **主人验收**:DeviceHub 模拟器(iPhone 18 Pro)实机操作,关闭 Device>Keyboard>Simulate Hardware Keyboard 后软键盘完整弹出;私聊/群聊点按收键盘+「完成」工具条手感确认,**验收通过**。
- **清理**:验收后按主人指令删除 `_dsh_work/s23_shots/`(15 张)、`s23_build.log`、`s23_run.log`、`s23_audit.log`;本报告与 AUDIT 中的证据路径随之失效,结论不受影响。`_dsh_work/` 已空。
- **归档**:本轮改动(2 Swift 文件 +16/−0)+ S23_TASK/DONE/AUDIT_TASK/AUDIT + findings/progress/task_plan 一并 commit,push 至 github/main。
