# S19 完成报告:群聊文本气泡按句拆分 + 房间UI紧凑化

- 日期: 2026-12-31
- 基线: HEAD=0a11839(S18 长按删除本地隐藏);工作区起始仅 `docs/tasks/S19_TASK.md` 与 `progress_群聊.md` 派单记录变更;无后端/临时代码
- 执行: DSH 执行工程师(本会话);未 git commit
- 结论: **W1-W7 全部完成**。源码仅改 `ios/DreamLanding/Views/GroupChatView.swift`(最终 **+156/-82**,净 +74;其中含文本气泡样式块缩进重排);标准 flag clean build **0 error**、warning 保持 **36 行**基线且 `GroupChatView` **0 warning**;独立 `swiftc` 断言 **53/53 passed**;模拟器 iPhone 18 Pro(iOS 27.3,浅色)真实群历史只读验收,浅色截图 3 张(逐张上传、未并发);红线全部通过。

## 交付物

### 1. `ios/DreamLanding/Views/GroupChatView.swift`(唯一源码改动,W1-W4)

- **W1 `GroupSentenceSplit`(L74-127 顶部纯逻辑区,无 SwiftUI 依赖)**
  - 纯函数 `static func split(_ raw: String) -> [String]`,可抽段独立编译。
  - 规则:遇 `。！？`(含半角 `!?`,覆盖任务书 `!!!` 示例)断句;连续句末标点归前句;紧跟句末标点的引号 `」』"”’` 跟随本句(**另含 `）)` 收尾括号**,避免 `MeetBubbleParser` 旁白 `（……。）` 拆句后出现孤立 `）` 气泡);换行符(`Character.isNewline`,含 `\r\n`/`\n`/`\r`)天然分段;空段/纯空白段丢弃;无句末标点则整段保留;trim 含全角空格 `　`。
  - 边界:空串/纯空白返回 `[]`;`MeetBubbleParser.parse` 全部逻辑未动(定义于 `ChatService.swift`,0 diff)。
- **W2 assistant 拆泡(`assistantContent`,L1813 起)**
  - `.say` 与 `.narration` 的 `part.text` 各过 `GroupSentenceSplit.split`;同一 part 内子气泡 `VStack(spacing: 4)` 垂直堆叠,part 之间保持 `spacing: 8`。
  - `.say` 子泡沿用同一 `GroupCrayonBubble` 彩铅样式的马卡龙色/圆角/阴影;`.narration` 子泡沿用同款玻璃斜体;头像/昵称/时间胶囊仍只显示一次(外层结构未动);`.contextMenu` 仍挂在整条 assistant 内容上(删除语义不变)。
  - `seed` 扩展为 `seed(seq:index:subIndex:)`(L1976):`(index, subIndex)` 32+32 位打包后乘奇数常量,保证同一消息不同 part/子句纹理种子互不相同;`GroupFreshArrival` 仍只包在整行 `GroupMessageRow` 上,一次入场动画、不串扰。
- **W3 小墨 userRow 拆泡(`userContent`,L1719 起)**
  - 文本消息过 W1 拆成多子气泡,`VStack(alignment: .trailing, spacing: 4)` 右侧堆叠;每个子泡保持原奶油白气泡样式;HStack 间距/头像结构与时间戳逻辑不变。
  - **红线守卫**:`message.seq <= 0` 的乐观 pending 行整条不拆(文本单泡);`isImage`/`isVoice` 分支在拆句前返回,图片/语音行不拆;assistant 侧同样对 `seq <= 0` 不拆。
- **W4 顶栏/芯片/输入区紧凑化(impeccable,先读 `reference/craft-floor.md`)**
  - **顶栏(L1077 起)**:只显示群名「相亲相爱一家人」;删除「6 位成员」与 `headerSubtitle`;新增 `headerTypingText`(L1158)仅当 `typingNames` 非空时渲染副标题,空闲时不创建 `Text`、无空位;typing 副标题保留 `accentText` 色与尾部截断。拼贴头像 40→34、间距 10→8、VStack spacing 1→0、顶栏纵向 padding 6→2;AX 实测顶栏内容高度 **56→48pt**(返回/重置按钮仍 44×44,`y=64..108`,消息区 `y=110` 开始)。
  - **@ 芯片行(L1442 起)**:顺序改为 夏以昼/沈星回/黎深/祁煜/秦彻/全体(「全体」由首位移到末位);identifier 全部保持 `group-mention-xiazhou/shenxinghui/lishen/qiyu/qinche/all` 不变;行高 48→44(移除 `.padding(.vertical,2)`),芯片按钮 `minHeight: 44`、AX 实测每个 44pt 高(横向仍可滚动,整行内容宽 ≈459pt;静止时「全体」在 x=373 处部分可见,右拖后可完整显示在末位)。
  - **输入区**:`composerBar` 纵向 padding top 4→2、bottom 8→4;`mentionBar` 48→44;图片/发送按钮保持 44×44,输入框内边距与自动增高逻辑未动。AX 实测底部 chrome **104→94pt**:芯片行 y=746..790(44) + 间隙 2(y=790..792) + 输入行 y=792..836(44) + 底部 padding 4(836..840) + 底部安全区 34(840..874),聊天视口净增 10pt。
  - 未改配色、字体层级、玻璃/彩铅材质、气泡圆角/阴影与深色适配,保持既有浅奶油薄荷绿身份;对比度沿用原 token。所有可点控件(返回/重置/芯片/选图/发送)实测保持 ≥44pt。

### 2. 文档
- 新增本报告 `docs/tasks/S19_DONE.md`;回写 `findings_群聊.md §11`、`progress_群聊.md`、`task_plan_群聊.md`。
- 无新源码文件;`project.pbxproj` 0 diff。

## W5 回归自查

### 构建(标准 flag,单引号原样)
```
cd ios && /Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild \
  -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/dl_dd_s19 CODE_SIGNING_ALLOWED=NO \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```
- 结果:**XCODEBUILD_EXIT=0 / `** BUILD SUCCEEDED **` / error 0**;日志确认 `OTHER_SWIFT_FLAGS = $(inherited) -disable-sandbox`,双架构(arm64/x86_64)编译 `GroupChatView.swift`。
- warning:**36 行**,与 S16/S17/S18 基线一致,仅既有 4 文件(`PickupCodeParser.swift` 6、`ShiftOCRParser.swift` 6、`SignalCollector.swift` 4、`SettingsView.swift` 2 + 诊断上下文);`GroupChatView.swift` **0 warning**。
- 追加 pending 守卫后增量构建亦 exit 0 / 0 error / 0 warning;最终再跑 clean build 结果同上(0 error / 36 行基线 / GroupChatView 0 warning)。

### 纯逻辑断言(真实源码,独立隔离)
- 方法:`/tmp/dl_s19_test/main.swift`,抽 `GroupChatView.swift` 顶部纯逻辑区(L9-127:含 `GroupChatDisplayLogic` 与 `GroupSentenceSplit`)加 `import Foundation`,与真实 `ChatService.swift`/`GroupChatService.swift`/`CacheStore.swift`/`StoryService.swift`/`MomentsService.swift`/`AppBranding.swift`/`DreamModels.swift` 用 `xcrun swiftc` 编译为独立可执行,`CFFIXED_USER_HOME=/tmp/dl_s19_test/home` 隔离;不采信实现自述。
- 结果:**`S19_ASSERTIONS passed=53 failed=0`**。
- 覆盖:
  - 基础断句 6 条(双句/混合标点/无标点/尾标点/空串/纯空白)。
  - 连续标点 4 条(`！！！`/`!!!`/`？！`/纯标点)。
  - 句末引号 6 条(`」`/`』`/ASCII `"`/弯引号 `”`/连续标点+引号/非句末引号不受影响)。
  - 换行/空白/边界 9 条(`\n`/标点后 `\n`/`\r\n\r\n`/空白与空行丢弃/全角空格 trim/行首标点/省略号不拆/小数点不拆/emoji 尾)。
  - 复杂混合 3 条(整段混合标点引号/连续问叹+引号/纯标点行)。
  - 拼接保真 5 条(拼接后仅去空白无损)。
  - `MeetBubbleParser` 真实源码组合 7 条(旁白/台词分段、旁白括号收尾 `）` 跟随、多行、空输入 `……` fallback+拆句)。
  - `GroupChatDisplayLogic` 回归 13 条:`typingText` 0/1/2/≥3 人/空白、`typingDisplayNames` 去重、`insertMention` 空/末尾追加/选区替换、时间胶囊、水位回退。
- 额外静态/结构核验:语音/图片分支在拆句之前原样保留;pending `seq<=0` 单泡守卫已加在 user 与 assistant 两侧;`MeetBubbleParser`/`MeetView.swift` 0 diff;`seed(seq:index:subIndex:)` 唯一调用点已更新。

## W6 模拟器真实数据验收(只读,写端点零实弹)

- 设备/环境:iPhone 18 Pro 模拟器(iOS 27.3,UDID `0403C1A2-2C3E-47DA-ACD9-294A98E88C3C`),浅色外观;安装最终构建并保留真实容器数据(群缓存可见真实消息 seq **1677-1686** 共 10 条;S18 已隐藏 1687/1688);未清容器、未合成消息、未发新消息。
- 交互安全:全程仅导航/纵向滚动/芯片行横向拖动/只读 AX+OCR 观察;未按发送、未上传图片、未触发 `/new` 重置、未调用任何写端点;输入框保持占位「说点什么…」。
- 真实数据分泡核验(AX 树 + OCR 双确认):
  - **1678 祁煜**(两问句)→ 2 个粉色子泡:`午饭时间到？` + `保镖小姐，你是打算在群里给我们发邀请函，还是在提醒我这种不需要准时吃饭的鱼赶紧起来找吃的？`(头像/昵称「祁煜」仅一次)。
  - **1679 黎深**(换行+句号)→ 2 个蓝色子泡:`午饭时间到。` + `祁煜，如果你打算在群里讨论你的生物钟，建议先去把今天的营养指标补齐，而不是在这儿浪费时间。`
  - **1684 祁煜** → 2 个粉色子泡:`黎医生真是时刻都在盯着我的菜单，压力好大。` + `至于练“倒头就睡功”……保镖小姐，你这功法练得太精湛了，我都快忘了你刚才还想提醒我吃饭的事了。`
  - **1685 黎深** → 2 个蓝色子泡:`能快速进入深度睡眠是高效休息的表现，但前提是工作量已经处理完。` + `至于祁煜，习惯被监督是对你的健康有好处的，建议适应。`
  - **1686 小墨**(两问号+末尾 @)→ 3 个右侧奶油白子泡:`我那么大个哥呢？` / `好好吃饭没？` / `@夏以昼`(间距 4,头像仅一次)。
  - **负向核验**:**1680 小墨**文本含 `....`(半角点,非 `。！？`)且无句末标点 → 仍为 **1 个完整气泡**(AX 树整条文本单节点);1677/1683 无句末标点同样整泡;真实历史中无图片/语音行(由代码分支与 S18 结构保证,未合成)。
  - 气泡子泡内边距/圆角/阴影与拆前一致;part 间 8pt、子泡间 4pt;整行只触发一次 `GroupFreshArrival`(行级)。
- 顶栏/芯片/输入区核验:
  - OCR:顶栏仅「相亲相爱一家人」;无「6 位成员」;空闲无副标题、无空位(本会话未遇真实 typing 事件;typing 分支由代码条件渲染 + `typingText` 断言覆盖,未人为伪造)。
  - AX 实测:`group-back`/`group-reset` 均 44×44、y=64..108;标题 y≈75.83;消息区 y=110 起(顶栏高 48pt);提及芯片行 y=746..790 高 44,6 个 Button 均 44pt 高、identifier 与重排前一致;静止顺序 `xiazhou→shenxinghui→lishen→qiyu→qinche→all`(全体 x=373 末位);右拖后完整可见 `沈星回 黎深 祁煜 秦彻 全体`(全体 x=315.67..390);`group-photo`/`group-send` 44×44,输入行 y=792..836,底部 safe area 34。
- **浅色截图 3 张(保留 `/tmp/dl_s19_shots/`,逐张上传、未并发)**:
  1. `/tmp/dl_s19_shots/01_group_split_bottom_light.png` — 底部真实消息:1684/1685 assistant 各拆 2 泡 + 1686 小墨拆 3 泡;含紧凑顶栏(无成员数)与紧凑输入区/芯片行上下文。
  2. `/tmp/dl_s19_shots/02_group_assistant_split_light.png` — 顶部真实历史:时间胶囊 + 1677 整泡 + 1678/1679 assistant 各拆 2 泡 + 1680 小墨未拆整泡(含 `....`)+ 1681 前半拆分;含顶栏与输入区上下文。
  3. `/tmp/dl_s19_shots/03_group_chips_all_last_light.png` — 芯片行横向滚动后:「沈星回 / 黎深 / 祁煜 / 秦彻 / 全体」,「全体」完整显示在末位;同屏含顶栏与分泡上下文。

## 红线自查

- **只改允许源码**:`git diff --name-only` 源码仅 `ios/DreamLanding/Views/GroupChatView.swift`;`server/`、`MeetView.swift`、`ChatService.swift`(含 `MeetBubbleParser`)、`ContentView.swift`、`HomeView.swift`、`DreamLandingApp.swift`、`SyncScheduler.swift`、`NotificationCoordinator.swift`、`NotificationService.swift`、`ChatView.swift`、`project.pbxproj` 均 **0 diff**;无新源码文件;未改缓存/合并/已读逻辑。
- **语音/图片/pending 不拆**:语音/图片在 `isImage`/`isVoice` 分支提前返回原实现;文本分支 `seq<=0` 不拆;assistant 同样守卫。
- **写端点零实弹**:模拟器仅导航/滚动/横向拖芯片;未发送消息、未上传、未重置、未调用 `/api/msg`、`/api/upload`、`/new` 或删除端点;截图输入框占位保持「说点什么…」;App 自身只读 poll 属既有行为。
- **不 git commit**:未执行 `git add/commit`。
- **临时物清理**:`/tmp/dl_s19_test`、`/tmp/dl_dd_s19`、`/tmp/dl_s19_build*.log`、`/tmp/dl_s19_tree.json` 已删除;`/tmp/dl_s19_shots/` 仅保留上述 3 张截图;仓库无新增临时脚本/产物(`s19_dsh.log` 为会话日志,ignored);`docs/tasks/S19_TASK.md` 与 `progress_群聊.md` 起始派单改动保留未回退。
- **修改范围统计**:`GroupChatView.swift` `+156/-82`(净 +74);文档变更见 `git status`。

## 观察项 / 留给独立审计
- 「全体」在静止 402pt 宽度下位于横向 ScrollView 末尾 x=373(仅露图标),右滑可完整点击;未改横向标题/间距以免动既有芯片视觉;如产品要求静止即完整可见,后续可单独评估芯片间距/横向 padding 或换行方案。
- iOS 27.3 模拟器 `ios_sim_boot` 因宿主 PATH 无 node 报 `serve-sim exited (code 127)`,交互改用缓存 AXe 二进制(`axe tap/drag/describe-ui`)+ `xcrun simctl io screenshot`;`ios_sim_find_text`/`ios_sim_ui_tree` 可用。`axe swipe` 对 SwiftUI 纵向滚动距离不稳定,`axe drag --steps` 更可靠。
- 真实历史当前无括号旁白/图片/语音行;旁白括号收尾、语音/图片不拆由纯逻辑断言 + 代码走查覆盖,建议终验若有真实旁白/图片/语音行补视觉核验。
