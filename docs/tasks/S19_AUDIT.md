# S19 独立审计报告:群聊文本气泡按句拆分 + 房间UI紧凑化

- 审计时间: 2026-12-31 14:49–14:56 CST
- 基线: `HEAD=0a118391dc6a196c0fb391c42da0ceb16365b4d7`(S18 长按删除,仅本地)
- 审计对象: `docs/tasks/S19_TASK.md` 执行结果,`ios/DreamLanding/Views/GroupChatView.swift` 工作区改动,`docs/tasks/S19_DONE.md` 及三件套回写
- 环境: Xcode 27.3 (27C47) / Swift 6.4.4 / macOS 27.2.1;iPhone 18 Pro 模拟器 iOS 27.3 (`0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`,已启动,浅色)
- 结论: **7/7 项 PASS,0 FAIL;红线通过,建议通过终验**。观察项见文末,不阻塞。

> 审计纪律:未参与 S19 实现;审计期间未改任何源码/文档(仅新建本报告),未执行 `git add/commit`,未访问/重启后端,未重启模拟器容器或重装 App;模拟器仅做只读 AX/OCR/截图核对与纵向滚动,未点击发送/删除/重置/芯片/选图;审计用 `/tmp/dl_s19_audit*` 临时物已清理。以下结论均来自本次独立复核,不采信执行报告自述。

## 总表

| # | 审计项 | 结果 | 一句话证据 |
|---|---|---|---|
| 1 | 红线(diff/写端点/commit/临时物) | **PASS** | 唯一源码改动 `GroupChatView.swift`;禁改路径与 pbxproj 0 diff;未 commit;写端点无调用记录;临时物已清,3 截图/log 保留 |
| 2 | W1 拆句函数独立复测 | **PASS** | 抽真实源码 + 真实 `MeetBubbleParser` 独立编译,自写 **51/51** 断言全过;旁白 `（……。）` 无孤立 `）` 气泡 |
| 3 | W2/W3 结构 | **PASS** | pending `seq<=0`、图片/语音均在拆句前守卫;子泡间距 4/part 间 8;seed 同消息与跨消息实测无碰撞;contextMenu/头像/昵称/时间戳仅一次 |
| 4 | W4 布局 | **PASS** | 源码 + AX:顶栏无「6 位成员」、空闲无副标题空位;「全体」末位且 6 个 identifier 不变;底 chrome 94pt;触控目标全 ≥44pt |
| 5 | 回归(构建/警告/MeetBubbleParser) | **PASS** | 标准 flag clean build exit 0 / 0 error / **36 行**警告基线 / `GroupChatView` **0 warning**;`MeetBubbleParser` 0 diff |
| 6 | 真数据只读复核 | **PASS** | 真实缓存 1677–1686;AX 验证 1678/1679/1684/1685 各 2 节点、1686 3 节点、1680 单节点;3 张浅色截图实看一致 |
| 7 | 文档一致性 | **PASS** | +156/-82、36 行警告、pt 数值、3 截图与实测一致;findings §11/progress/task_plan 已同步(细节观察见文末) |

## 1. 红线(逐项 PASS)

- **改动范围**:`git diff --name-only HEAD` = `docs/tasks/S19_TASK.md`、`findings_群聊.md`、`ios/DreamLanding/Views/GroupChatView.swift`、`progress_群聊.md`、`task_plan_群聊.md`;未跟踪仅 `docs/tasks/S19_DONE.md`。**非文档的唯一改动文件即 `GroupChatView.swift`**;`git diff --numstat` 为 **+156/-82**(与 DONE 一致)。
- **禁改路径 0 diff**:基于全仓 diff 结果,`server/`、`MeetView.swift`、`ChatService.swift`(含 L1014 `MeetBubbleParser`)、`ContentView`/`HomeView`/`DreamLandingApp`/`SyncScheduler`/`NotificationCoordinator`/`NotificationService`/`ChatListView`/`ChatView`、`project.pbxproj` 均无改动;无新增源码文件;`MeetBubbleParser` 实际定义在 `ChatService.swift`(非任务书写的 MeetView.swift),该文件与 MeetView.swift 均 0 diff。
- **无 commit / 无 staged**:`HEAD` 仍为 `0a11839`,`git rev-list 0a11839..HEAD --count = 0`,`git diff --cached` 为空,reflog 最新提交仍为 S18。
- **无写端点调用(代码+日志)**:
  - 源码 diff 全部落在 W1–W4 纯逻辑/视图 hunk,新增代码无 `URLSession`/`sendMessage`/`reset`/`upload`/POST 调用;既有发送/重置代码未改。
  - `s19_dsh.log` 全文检索 `/api/msg`、`/api/upload`、`/new`、`POST`、`curl` 等:仅见“禁止/不调用”的策略性推理,无实际写调用记录;模拟器相关操作仅安装/启动/导航/滚动/横向拖芯片/截图。
  - 旁证:模拟器当前群缓存仍为 **10 条真实消息 seq 1677–1686**,`dl_chat_deleted_seqs_group="[1687,1688]"` 保留,无新 seq、无 reset 痕迹;截图输入框保持占位「说点什么…」。
- **临时物**:`/tmp/dl_s19_test`、`/tmp/dl_dd_s19`、`/tmp/dl_dd_s19_verify`、`/tmp/dl_s19_build*.log`、`/tmp/dl_s19_tree.json` 均已不存在;`/tmp/dl_s19_shots/` 仅 3 张 PNG;`s19_dsh.log` 保留(log 被 `.gitignore` 忽略);仓库内无临时脚本/产物。
- **说明**:`docs/tasks/S19_TASK.md` 的修改是派单任务书更新(48 行 diff),`progress_群聊.md` 含派单记录,均为预期文档变更,不是实现方改源码。

## 2. W1 拆句纯函数独立复测(PASS)

- 从工作区**真实源码**抽取 `GroupChatView.swift` 的 `GroupSentenceSplit`(L74–126),并抽取 `ChatService.swift` 真实 `MeetBubbleParser`(L1014–1093),加 `import Foundation` 后与自写测试用 `xcrun swiftc` 独立编译运行(不引用任何实现方测试文件)。
- 结果:**`AUDIT_SPLIT_ASSERTIONS passed=51 failed=0`**;覆盖要求中的全部类别,包含:
  - 全角 `。！？`、半角 `!?`、连续标点(`!!!`/`？！`/`Wait?!`/纯标点)、无标点整段、空串/纯空白。
  - 引号跟随:`」`/`』`/ASCII `"`/弯引号 `”`/`’`、连续标点+引号、非句末引号不误切。
  - 换行 `\n`、标点后换行、`\r\n`、空行/纯空白段丢弃、全角空格 `　` trim、多行标点。
  - 不误切:省略号 `……`、小数点 `3.14`、其他标点、emoji 尾、混合中英文。
  - 括号跟随:全角 `）`、半角 `)`、连续标点后括号、空括号、嵌套引号括号;并做去空白拼接保真校验。
- **旁白专项(真实 `MeetBubbleParser`)**:
  - `MeetBubbleParser.parse("（……。）")` → `.narration` 文本 `"（……。）"`;
  - `GroupSentenceSplit.split("（……。）")` → **`["（……。）"]`**,不是 `["（……。", "）"]`;断言段列表中不存在单独的 `"）"`/`")"`,无孤立右括号气泡。
  - 混合旁白 `（他停下来。然后回头。）\n台词一句。台词二句！`:旁白拆为 `["（他停下来。", "然后回头。）"]`(右括号跟随末句,无丢失/孤立),台词拆为 2 泡。
- 规则实现与任务书一致:VStack 层面实现方的 `）)` 收尾字符扩展属于合理防孤立修补,已在 `findings §11` 说明。句末标点后若紧跟中文逗号(如 `「好！」，下一句`),逗号会落入下一段;规则本身未规定归并逗号,真实历史未触发,记为极低优先级观察。

## 3. W2/W3 结构(PASS)

- **pending 守卫**:`userContent` L1735 `message.seq <= 0 ? [fallback] : sentences(fallback)`;`assistantContent` L1831 同样守卫。乐观消息仅由 `send(text:)` 创建且 `role="user"`(L682–698),user pending 严格整条单泡,不因拆句闪变;assistant 侧为防御性守卫(若存在也不做句内拆;既有 `MeetBubbleParser` 分行行为未变)。
- **图片/语音不拆**:`userContent` L1720 `isImage` → L1722 `isVoice` → else 文本;`assistantContent` L1814 `isImage` → L1816 `isVoice` → else 文本。分支均在拆句前返回,`imageContent`/`voiceContent` 原实现未改。
- **拆泡结构**:
  - assistant:`parts` 外层 `VStack(spacing: 8)` 未改;`.say`/`.narration` 各自 `VStack(spacing: 4)` 内按 `sentences` 多子泡;`.say` 每子泡仍用 `GroupCrayonBubble`,`.narration` 仍为玻璃斜体 `groupGlass`;`.say` 子泡 seed 传入 `subIndex`。
  - 小墨:`VStack(alignment: .trailing, spacing: 4)` 右侧堆叠,每个子泡沿用原奶油白样式、圆角/阴影/内边距;`maxBubbleWidth` 保持。
  - AX 实测间距印证:1684/1685/1686 子泡间为 4pt(文本节点高 + 20pt 气泡内边距后间距 4);1679 因 `MeetBubbleParser` 换行分为两个 part,part 间 8pt。
- **seed 防串扰**:`seed(seq:index:subIndex:)` 将 `(index,subIndex)` 按 32+32 打包,与奇数常量相乘后再加 seq 基数。
  - 数值复核:同一 seq 的 `index 0..5 × subIndex 0..5` 全互异;seq 1500..1800 × index 0..7 × subIndex 0..7 共 **19,264** 个种子 **0 碰撞**;真实 seq 1677..1686 范围 200 个组合全互异。
  - `GroupFreshArrival` 仍只挂在整行 `GroupMessageRow`(L1698),一次入场动画;`seed` 调用点仅 L1854 一处。
- **contextMenu 与删除**:user 侧 `.contextMenu { deleteMenu }` 仍包整个 `userContent`(L1706,即全部子泡);assistant 侧仍包 `nameTag + assistantContent` 整块(L1785);`deleteMenu` 与 `onRequestDelete`/`performDelete` 逻辑无 diff,删除仍按整条消息 seq。
- **头像/昵称/时间戳一次**:头像在 `userRow`/`assistantRow` 外层一次;`nameTag` 在 `assistantContent` 外一次;时间胶囊由 `messageArea` L1172 每消息一次;AX/截图均只出现一次。

## 4. W4 布局(PASS)

- **顶栏**:
  - 源码 L1077–1160:仅 `Text("相亲相爱一家人")`;原 `headerSubtitle`/`headerSubtitleIsTyping` 删除;`headerTypingText` 返回 `GroupChatDisplayLogic.typingText(from: vm.typingNames)`;L1087 `if let typing = headerTypingText` 才创建副标题 `Text`,空闲时无 Text、无空占位。
  - 源码 grep `6 位成员`(全 `ios/DreamLanding` 0 命中);AX/OCR 当前页仅标题;安装的 `DreamLanding.debug.dylib`(mtime 14:42:49,晚于源码 14:38:55)中 `6 位成员` 0 命中且含 `GroupSentenceSplit`/`group-mention-all`。
  - 头像 40→34、spacing 10→8、VStack spacing 1→0、纵向 padding 6→2。AX:返回/重置 44×44、`y=64..108`;标题 `y=75.83`;消息 `ScrollArea y=110`;按 2pt 上下 padding 得顶栏 62..110 = **48pt**(原 56pt)。
- **@ 芯片行**:
  - 源码 L1442–1466:顺序 `ForEach(GroupChatMember.all)`(xiazhou→shenxinghui→lishen→qiyu→qinche)后接 `全体`;identifier 仍为 `group-mention-\(member.id)` + `group-mention-all`,六个均不变;移除 `.padding(.vertical,2)`,行高 48→44,chip `frame(minHeight: 44)`。
  - AX:行 `y=746..790`(44pt);六按钮顺序 `xiazhou/shenxinghui/lishen/qiyu/qinche/all`,高度均 44pt(宽 59–74.33);横向滚动后 `全体` `x=315.67..390` 完整显示(<402),静止时按内容宽 459.33 推得 `全体 x=373` 部分可见(与 DONE 相符);`02`/`01` 截图静止态顺序正确,`03` 图表滚动后末位完整。
- **输入区**:
  - 源码 L1651–1653 `.padding(.top, 2)` / `.padding(.bottom, 4)`(原 4/8);mentionBar 48→44;图片/发送按钮仍 44×44,输入框内边距/自动增高未动。
  - AX 复核:芯片行 746..790(44) + top 2 → 输入行 792..836(44) + bottom 4 → 840 + 安全区 34 → 874;底部 chrome 从 746 到 840 = **94pt**(原 48+4+44+8=104pt),净释放 10pt。
- **触控目标**:AX 实测 `group-back`/`group-reset` 44×44,`group-photo`/`group-send` 44×44,六个芯片按钮高 44pt;全部 ≥44pt。

## 5. 回归构建与断言(PASS)

- 独立执行 clean build(标准单引号 flag 原样):
  `xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_s19_audit_dd CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build`
  - 结果:**`XCODEBUILD_EXIT=0` / `** BUILD SUCCEEDED **` / error 0**;日志确认 `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`,arm64/x86_64 均编译 `GroupChatView.swift`。
  - 警告:**36 行**警告(含诊断汇总行),与 DONE/S16-S18 基线一致:PickupCodeParser.swift 6、ShiftOCRParser.swift 6、SignalCollector.swift 4、SettingsView.swift 2(各文件实际诊断另附汇总行);**`GroupChatView.swift` 0 warning**。
- 独立纯逻辑断言 **51/51** 全过(见第 2 项);实现方声称的 53/53 临时脚本已清理不可逐条复跑,但 DONE 覆盖清单 6+4+6+9+3+5+7+13 = 53 自洽(见观察项)。
- `MeetBubbleParser`/`MeetView.swift`/`ChatService.swift` 0 diff。

## 6. 真数据只读复核(PASS)

- **环境/数据**:iPhone 18 Pro 模拟器 iOS 27.3,当前安装的最终构建 mtime 14:42:49;只读解析容器 `chat_group.json`:消息 seq **1677–1686 共 10 条**,与 prefs `dl_chat_deleted_seqs_group="[1687,1688]"`、`dl_chat_read_seq_group=1688` 一致;未合成、未发新消息。
- **只读操作**:当前已在群聊房间;仅做 AX 树/OCR 读取与两次纵向滚动(向下浏览底部),未点任何按钮/输入/@/发送/删除/重置,未重装 App、未重启模拟器容器。
- **AX 树分泡实测**(当前完整 AX;y 坐标为当时滚动视口):

| seq | 发送者 | AX 文本节点 | y / 高 | 结论 |
|---|---|---|---|---|
| 1678 | 祁煜 | 2 个 | 252.67/18 + 294.67/62,间距 4 | 2 泡 |
| 1679 | 黎深 | 2 个 | 416/18 + 462/62,间距 8(part 间) | 2 泡 |
| 1680 | 小墨 | **1 个** | 556/62(整条含 `....`) | 1 泡(不拆) |
| 1681 | 沈星回 | 2 个 | 677.33/40 + 741.33/40,间距 4 | 2 泡 |
| 1682 | 黎深 | 2 个 | 2 节点,间距 4 | 2 泡 |
| 1683 | 小墨 | 1 个 | 954.67/40(无句末标点) | 1 泡 |
| 1684 | 祁煜 | 2 个 | 238/40 + 302/62,间距 4 | 2 泡 |
| 1685 | 黎深 | 2 个 | 423.33/40 + 491.33/40,间距 4 | 2 泡 |
| 1686 | 小墨 | **3 个** | 563.33/18、605.33/18、647.33/18,间距均 4 | 3 泡(`我那么大个哥呢？`/`好好吃饭没？`/`@夏以昼`) |

  - `1678/1679/1684/1685` 各 2 节点、`1686` 3 节点、`1680` 单节点,与审计要点一致;`1677/1683` 单泡。
  - 昵称/头像每角色消息仅一次(截图 01/02 可见);子泡内边距/圆角/阴影与拆前一致。
- **布局 AX**:见第 4 项(顶栏 48pt、芯片行 44pt、全体末位、底 chrome 94pt、全部触控 ≥44pt);空闲 AX 仅标题,无副标题空占位。
- **截图实看**(逐张 `read_image`,均 1206×2622 RGBA 浅色):
  1. `/tmp/dl_s19_shots/01_group_split_bottom_light.png` — 底部 1684/1685 各 2 泡、1686 3 泡;顶栏无成员数;输入区/芯片行紧凑;输入占位「说点什么…」。
  2. `/tmp/dl_s19_shots/02_group_assistant_split_light.png` — 顶部 12:45 时间胶囊、1677 单泡、1678/1679 各 2 泡、1680 单泡含 `....`、1681 前半拆分;顶栏/输入区同屏。
  3. `/tmp/dl_s19_shots/03_group_chips_all_last_light.png` — 芯片行滚动后「沈星回/黎深/祁煜/秦彻/全体」,「全体」完整位于末位;同屏含顶栏与分泡上下文。
- **负向/只读旁证**:未发新消息、未删、未重置、未 @(输入框保持占位);真实历史无旁白/图片/语音行,相关路径由代码走查 + 独立断言覆盖。

## 7. 文档一致性(PASS)

- `S19_DONE.md` 关键数据与实测一致:改动 **+156/-82**(numstat);clean build **0 error / 36 行警告 / GroupChatView 0 warning**;顶栏 **56→48pt**、芯片行 **48→44pt**、底 chrome **104→94pt**、`全体` 静止 x=373 / 右滚 x=315.67..390、触控目标 44pt——均与源码及本次 AX/构建复核吻合。
- 断言数:DONE 报告 **53/53** 与覆盖清单合计 6+4+6+9+3+5+7+13=53 自洽;审计独立重写 **51 条全过**(临时脚本已清理,无法逐条重跑实现方原 53 条,见观察项)。
- 三件套已同步:`findings_群聊.md` 新增 §11(S19 口径/实测/自动化备忘);`progress_群聊.md` 新增 S19 执行完成记录与 W1–W7 勾选;`task_plan_群聊.md` 标题扩为 S15–S19 并加入 S19 行。
- 截图存在且与描述一致(见第 6 项);无新源码文件;pbxproj 0 diff。
- 小差异(不影响结论):DONE 写 `GroupSentenceSplit(L74-127)`,实际枚举 L74–126(127 为尾空行);实现 diff 高于任务“预计 +140/-40”(实际 +156/-82,DONE 已披露)。

## 观察项(给终验 CHECKLIST 输入)

1. **「全体」静止时部分可见**:402pt 宽度下横向内容约 459pt,「全体」静止位于 x=373..447,只露图标/边缘,右滑后完整可点;符合“移到末位”要求,不阻塞。若产品要求静止即完整可见,可后续微调芯片间距/横向 padding 或换行。
2. **typing 副标题未实拍**:会话期间无真实 typing 事件,未伪造写操作;空闲 AX 已证无副标题/空占位,代码 `if let` 条件渲染且 `typingText` 未改。终验如有真实 typing 可补一张副标题截图,并复核顶栏仍为 48pt。
3. **旁白/图片/语音真实行缺失**:真实历史 1677–1686 无括号旁白/图片/语音;旁白括号拆句由独立断言覆盖(`（……。）`→单泡,无孤立 `）`),多句旁白会拆为 `（旁白一。` / `旁白二。）`(无孤立右括号,但括号跨泡);图片/语音仅代码走查。终验若有真实行建议补视觉核验。
4. **实现方断言脚本未保留**:53 条临时脚本已按要求清理,终验若需逐条复跑原 53 条,需实现方保留测试脚本或审计改为抽样;本次已以独立 51 条覆盖全部要求类别。
5. **任务书文件位置笔误**:`S19_TASK.md` 写 `MeetBubbleParser` 定义在 `MeetView.swift`,实际在 `ChatService.swift`;两文件均 0 diff,DONE 已写对,不影响验收。
6. **diff 规模**:实际 +156/-82 超过任务预计 +140/-40(主要来自 W1 54 行与气泡样式块缩进重排),仅源码文件红线满足,DONE 已如实披露。
7. **句末引号后接逗号**:`「好！」，下一句` 这类标点组合会把逗号带入下一气泡(如 `「好！」` / `，下一句`);规则书未要求归并,真实历史未触发,极低优先级备忘。
8. **S19_TASK.md 本身在 diff 中**:为派单任务书更新(48 行文档改动),不是实现方改源码/任务书之外的文件;审计接受该文档变更。

---

审计临时物:`/tmp/dl_s19_audit`、`/tmp/dl_s19_audit_dd`、`/tmp/dl_s19_audit_build.log` 已清理;本报告是本次审计唯一写入仓库的文件。
