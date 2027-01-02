# S25 独立审计报告：键盘「完成」工具条移除 + 见面模式长按删本地

- 审计日期：2027-01-03
- 审计对象：基线 `8ee8c46`（S24）工作区改动；执行者自述 `docs/tasks/S25_DONE.md`
- 审计方式：全程只读代码/diff/构建日志/截图 + 独立 `derivedDataPath` 重建 + 对既有截图做独立 OCR 复核；未启动/操作模拟器实弹、未修改任何既有仓库文件、未 git commit。仅新增本报告；审计临时目录 `_dsh_work/audit_dd/` 已按任务书删除。构建与 OCR 临时产物全部落在该目录，未触碰执行者的 `s25_build.log` / `s25_shots/`。

## 1. 红线核查 ✅

- `git status --short`：源码改动仅 `M ios/DreamLanding/Views/{ChatView,GroupChatView,MeetView}.swift`；未跟踪仅 `docs/tasks/S25_{TASK,DONE,AUDIT_TASK}.md`（文书，非源码）；`_dsh_work/` 位于 `.gitignore:51`，不进入版本库。
- `git diff --stat HEAD`：`3 files changed, 85 insertions(+), 24 deletions(-)`；`git diff --numstat HEAD`：`ChatView.swift 0/8`、`GroupChatView.swift 0/8`、`MeetView.swift 85/8`。
- 禁改路径逐一为空（`git diff HEAD --stat -- <path>` 字节数 0）：`server/`、`ios/DreamLanding.xcodeproj/`、`ios/DreamLanding/Services/`、`ios/DreamLanding/Models/`、`ios/DreamLanding/ContentView.swift`、`ios/DreamLanding/DreamLandingApp.swift`、`ios/DreamLanding/Info.plist`；`ios/DreamLanding/Services/ChatService.swift` 零 diff（`ChatDeleteStore` 本体一行未动）。
- `ios/DreamLanding/Views/` 下 diff 仅上述三文件；`git diff HEAD --summary` 无模式/重命名变更；`git diff HEAD --check` exit 0（无空白/冲突标记）。
- 全 diff 无任何网络写接口/服务器删除调用新增；删除仅落到既有 `ChatDeleteStore.add`（本地 `UserDefaults`）。

## 2. W1 正确性 ✅

- 两处工具条均已整块删除，且 diff 仅该 8 行块：`ChatView.swift` 旧 `1292-1299`（现 `1291 .animation` 后直接 `1292 }` 收口）、`GroupChatView.swift` 旧 `1096-1103`（现 `1095 .animation` 后 `1096 }` 收口）。
- 全 Views 目录 grep `ToolbarItemGroup(placement: .keyboard)` 与 `Button("完成")` 均 0 命中（`NO_MATCH`）。
- S23 手势与焦点逻辑完整保留、未被 diff 触碰：
  - 私聊：`ChatView.swift:1424 .scrollDismissesKeyboard(.interactively)`、`:1479-1480 .simultaneousGesture(TapGesture().onEnded { inputFocused = false })`、`:1757 .focused($inputFocused)`、状态 `:1217`。
  - 群聊：`GroupChatView.swift:1259 .scrollDismissesKeyboard(.interactively)`、`:1333-1334 .simultaneousGesture(...)`、`:1630 isFocused: $inputFocused`、状态 `:1019`。
- diff 除两处删除外无越界删改；构建 0 warning 于两文件（见 §8）。

## 3. W2 数据层正确性 ✅（含 1 处低概率竞态 MINOR-1）

- `MeetRoomViewModel.deleteMessage(seq:)`（`MeetView.swift:2027-2041`）与私聊版（`ChatView.swift:1107-1122`）逐行为镜：`seq > 0` 依次 `ChatDeleteStore.add(charId:seq:)` → `messages.removeAll` → `renderedSeqs.remove` → `freshSeqsThisSession.remove` → `errorBySeq.removeValue` → `retryingSeqs.remove` → `retryGuardPollID.removeValue` → `CacheStore.saveMeetMessages(messages, charId:)`；Meet 无 `staggerSeqs`（grep 无该字段），按任务书跳过 `staggerSeqs.remove` 属预期。`seq <= 0`（`:2028-2032`）仅 `messages.removeAll` 后 return，不入隐藏表，与参考版一致。
- 三处过滤点齐全：
  - a) init 缓存秒显 `MeetView.swift:1512-1527`：对 `CacheStore.loadMeetMessages` 结果 `ChatDeleteStore.filtering`，`messages`/`renderedSeqs`/`errorBySeq` 均基于过滤后的 `visible`；`sinceSeq = cached.last?.seq`（`:1521`）仍取原始缓存水位。
  - b) `loadLatestHistory` 云端合并 `MeetView.swift:1782-1806`：合并 `bySeq` 后于 `:1791-1797` 统一 `ChatDeleteStore.filtering` 再 `.suffix(latestWindowLimit)`（过滤在截断前，删行不占窗口名额）；`sinceSeq` 仍由云端原始 `latestRawMax` 推进（`:1751-1752`）。
  - c) `applyPoll` fresh 增量 `MeetView.swift:1932-1936`：对 `response.msgs` 的 meet 可见行先 `ChatDeleteStore.filtering` 再算 `fresh`；`sinceSeq` 仍按 `response.msgs` 原始最大 seq 推进（`:1949-1951`），不因过滤下降。
- 额外复活面已封堵：历史翻页 `loadEarlier` 也应用同一 `deleted` 集合（`MeetView.swift:1839`、循环命中条件 `:1864-1868`、最终过滤 `:1875-1880`）。`messages` 其他写入路径逐一核对：`sortMessages`（`:2072-2080`）仅重排既有行；发送乐观/落地（`:1974`、`:1986-2019`）不引入已删服务端行；重启入口 `init` 与云端窗口、poll 均过滤，故「杀 App 重进不复活」静态成立。
- **MINOR-1（低概率会话内复活竞态）**：`loadEarlier` 在首个 `await` 之前就快照了 `deleted`（`:1839`），随后 `fetchHistory` 挂起（`:1844`）；若用户恰在请求在途时删除一条**已显示且 seq 小于 `firstRawSeq`** 的行（缓存旧行可满足，代码注释 `:1862-1863` 明示缓存行会落在翻页区间），`deleteMessage` 已把该 seq 从 `renderedSeqs` 移除（`:2035`），而过滤仍用旧快照 `deleted` 且 `!renderedSeqs.contains` 又为真（`:1875-1880`），该行会被重新 insert 回 `messages`。窗口很窄（需删除动作与翻页请求重叠），不落库、重进房间/重启即被 `ChatDeleteStore` 重新隐藏，且不触碰服务器；建议如私聊 `ChatView.swift:814-815` 那样在 `await` 之后再读取 `deleted`（或过滤时重读）即可消除。非 BLOCKER/MAJOR。
- 附带小观察（非复活/非正确性）：`loadEarlier` 若累计结果全为已删/已渲染行而 `visible.isEmpty`，会直接 return 且不改 `hasMoreHistory`（`:1881`），可能重复发起翻页；仅性能层面，无数据错误。

## 4. W2 UI 层正确性 ✅

- 状态：`@State deleteTarget: ChatMessage?`、`@State deleteFeedback = 0`（`MeetView.swift:2118-2119`）。
- 确认弹窗：`:2179-2195` `confirmationDialog("删除这条消息？", isPresented: Binding(get: deleteTarget != nil, set: 关闭置 nil), presenting: deleteTarget)`；`Button("删除", role: .destructive)`、`Button("取消", role: .cancel)`；message 为 `Text("仅从本地移除")`（与附录 A4/ChatView 参考文案一致）；body 收口 `.sensoryFeedback(.success, trigger: deleteFeedback)`（`:2195`）。
- `performDelete(_:)`（`:2756-2761`）：`vm.deleteMessage(seq:)` → `vm.showToast("已从本地移除")` → `deleteFeedback += 1` → `deleteTarget = nil`；MeetView 无语音播放态，未加 `audio.stop` 符合任务书。
- `MeetMessageRow`（`:2777-2803`）保留原字段仅追加尾参 `onRequestDelete: (ChatMessage) -> Void`（`:2782`，与附录 A11 现签名一致）；全仓仅 `MeetView.swift:2405-2411` 一处调用且已传 `{ deleteTarget = $0 }`，无其他调用/预览被破坏，构建通过（参数未设默认值但无其它调用方，非缺陷）。`deleteMenu`（`:2784-2792`）为 `Button(role: .destructive)` + `Label("删除", systemImage: "trash")`。
- 菜单仅挂内容气泡：`userContent.contextMenu { deleteMenu }`（`:2810`）、`assistantContent.contextMenu { deleteMenu }`（`:2845`）；系统横幅走 `if message.isSystem { MeetSystemBand(...) }` 分支（`:2401-2403`），不经 `MeetMessageRow`、未挂菜单。
- 与 S24 收键盘手势共存：`messageArea` 的 `.contentShape(Rectangle())` + `.simultaneousGesture(TapGesture().onEnded { inputFocused = false })`（`:2497-2500`）与 `.scrollDismissesKeyboard(.interactively)`（`:2447`）原样保留（diff 未触碰）；`contextMenu` 挂在气泡子视图，与容器 `simultaneousGesture` 为 S23/S24 已验证同构写法的并存关系，且执行者 W2 实弹截图证实长按菜单正常弹出。

## 5. 无交叉污染 ✅

- 同 charId 共享 `ChatDeleteStore`（`ChatService.swift:692-756`，键 `dl_chat_deleted_seqs_<charId>`），两视角行集由服务层可见性判定天然互斥：
  - `isVisibleInChat`（`ChatService.swift:197-205`）：`meta.mode == "meet"`、`meta.hasModeEvt`、内容以「—— 意识同步」开头一律 false。
  - `isVisibleInMeet`（`ChatService.swift:1097-1103`）：仅当 `hasModeEvt`、`mode == "meet"` 或内容以「—— 意识同步」开头时为 true。
  - 交集为空：任何 meet 可见行（含 mode_evt 横幅与意识同步系统行）均被 chat 侧排除；任何 chat 可见行也不满足 meet 侧三个条件。因此删 meet 行不会隐藏 chat 行，反之亦然；横幅不存在跨视角交集（chat 侧根本不显示）。群聊另用独立键 `GroupChatService.groupId = "group"`（`GroupChatService.swift:10`），与角色 charId 无碰撞。
- 静态推演未发现行集交集场景；共享存储语义即「该 seq 消息本地隐藏」，在互斥前提下无副作用。

## 6. DONE 如实性 ✅（证据覆盖度见 MINOR-2）

- 行号/行数逐项复核与真实 diff 一致：`deleteMessage :2027`、init 过滤 `:1514`、loadLatest 合并 `:1790` 附近、applyPoll `:1932` 附近、loadEarlier `:1839/:1875`、状态 `:2118-2119`、弹窗 `:2179`、`performDelete :2756`、`onRequestDelete :2782`、userContent `:2810`、assistantContent `:2845`、调用点 `:2410`；`git diff --stat` 3 文件 85+/24- 与 DONE 表格（0/8、0/8、85/8）完全一致。
- 构建证据属实：`_dsh_work/s25_build.log` 实存（204,184 bytes），`** BUILD SUCCEEDED **`、`error:` 0 行、`warning:` 19 行，构建路径 `_dsh_work/dd`，该目录确已删除；与独立重建逐条一致（见 §8）。
- 截图证据真实非空：`_dsh_work/s25_shots/` 实存 7 张，均为 1206×2622 RGBA 有效 PNG、大小 0.98–2.63 MB、MD5 两两不同。独立 OCR（Vision，zh-Hans+en-US）复核 DONE 表格描述：
  - `s25_w2_meet_before.png`：OCR 28 项，含目标气泡「想要抱你去房间休息…」；
  - `s25_w2_meet_menu.png`：命中「删除」菜单项且目标气泡仍在；
  - `s25_w2_meet_confirm.png`：命中「删除这条消息？」「仅从本地移除」「删除」；
  - `s25_w2_meet_deleted_toast.png`：OCR 27 项，目标文本消失，顶部识别为「夏以昼己从本地移除」（与 DONE 对 toast 重叠的说明一致）；
  - `s25_w2_meet_after_delete.png` / `s25_w2_meet_relaunch.png`：均 27 项、目标文本 0 命中，重启后不复活；
  - `s25_a1_private_kb_up.png`：OCR 含键盘字母区且无「完成」，与 W1 描述一致。
- 清理记录属实：executor 的 `_dsh_work/dd` 及临时文件已不在；`_dsh_work/` 仅保留 `s25_build.log` 与 `s25_shots/`（以及本次审计 harness 生成的 `s25_audit.log` 与审计临时目录，后者已删除）；根目录 `s25_run.log`/`s25_cont.log` 未动。保留截图/构建日志与 S25_TASK 验收 4「全删」字面有出入，但 DONE 已明确披露为取证保留、且位于 gitignore 的 `_dsh_work/`，不影响源码/红线。
- **MINOR-2（W1 动态证据覆盖不足）**：验收 3a 要求私聊+群聊键盘上沿无「完成」且点空白收键盘；现存动态证据仅 1 张私聊键盘弹起截图，缺群聊截图与「点空白收起」后态截图。DONE 如实披露「前序会话 W1 证据；未重做」，未虚假声称；静态 diff 显示群聊工具条原为死码、三界面手势代码原样未动，回归风险低。

## 7. 残留核查 ✅

- 新增 diff 无 `print(`/`debugPrint`/`os_log`/`NSLog`/`#if DEBUG`/`seed`/`TODO`/`FIXME`/注释噪音（`git diff HEAD | grep -E '^\+.*(print\(|#if DEBUG|seed|TODO|FIXME)'` 无命中）；新增注释均为解释过滤水位/菜单语义的有效注释。
- `git diff HEAD --check` 通过；无新文件被加入源码树（未跟踪仅 S25 文书）。
- `_dsh_work/` 属 gitignore；`git status --porcelain=v1 --untracked-files=all` 除三份文书与三处 `M` 外无其他未跟踪文件。

## 8. 构建复核 ✅

- 独立命令（产物/日志落 `_dsh_work/audit_dd/`）：
  `xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -derivedDataPath _dsh_work/audit_dd OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`
- 结果：exit 0，`** BUILD SUCCEEDED **`，**0 error / 19 warning 行**。
- warning 对比：与执行者 `_dsh_work/s25_build.log` 的 warning 行做路径归一化后 `diff` 完全为空；9 条既有诊断与基线 `docs/tasks/S23_AUDIT.md:54-55` 一致（`PickupCodeParser.swift`×3、`ShiftOCRParser.swift`×3、`SignalCollector.swift`×2、`SettingsView.swift`×1，另 Widget signed-stripping 1 行内拼接 10 条）；`ChatView.swift`、`GroupChatView.swift`、`MeetView.swift` 均 **0 warning**，无新增 warning。
- `xcrun swiftc -parse` 三目标文件 exit 0。
- 审计完成后已删除 `_dsh_work/audit_dd/`（已确认真实路径为审计目录并删除）。

## 问题分级

- **BLOCKER**：无
- **MAJOR**：无
- **MINOR**：
  1. `MeetView.loadEarlier` 的 `deleted` 快照早于 `await`（`MeetView.swift:1839` vs `:1844`），删除动作恰与翻页在途重叠时，可能把一条旧缓存已删除行在本次会话内重新插回（`:1875-1880`）；不落持久层、重进房间/重启即恢复隐藏，不影响服务器，概率低。建议对齐 `ChatView.swift:814-815` 在 fetch 后再读取隐藏集。
  2. W1 动态证据仅私聊键盘弹起 1 张，缺群聊与点空白收键盘后态截图；DONE 已如实披露，静态代码显示群聊工具条为死码且 S23 手势未动，风险低。

VERDICT: PASS_WITH_RISKS
