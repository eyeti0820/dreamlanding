# 群聊接入 — 发现与契约(findings)

## 0. 数据源
- 后端:GA家园系统/Chat/chatapp.py 群分支(⚠ 零改动红线),线上经 /chat/ 反代前缀(chatapp 自剥 /chat)
- App 基址:AppBranding.homeFeedBaseURL + "/chat"(ChatService.baseURLString 已封装)
- web 参照:GA家园系统/Chat/web/index.html(groupRender/groupAppend/groupTyping)

## 1. 主人终版决策(2026-12-31 对齐)
1. 入口=ChatListView 顶部置顶群卡(六格拼贴头像+最新预览+typing 态+未读红点,微信式)+ **HomeView 菜单栏加直达群聊快捷入口**
2. 通知=与私聊同权+聚合成一条"相亲相爱一家人:N 条新消息"(不逐条弹)
3. @=做快捷芯片栏(点角色名一键插 @ 前缀;后端文本解析已通,手打也生效)
4. 重置=右上角重置键+二次确认弹窗(发 /new)
5. 长按删除=群内文本/图片/语音气泡均可长按删;**仅删本地缓存不调云端**;私聊加同款长按删本地缓存
6. UI=见面模式 MeetView 气泡规范复刻+浅奶油薄荷绿苹果卡片感;小墨(AppBranding.userName)=用户名,用户气泡白色
7. 群底图=复用 ChatBackgroundStore 机制,读 /api/config 的 bg_all['group'] 槽位

## 2. 后端群 API 契(App 端实现依据)
- 发消息:POST /chat/api/msg body {char_id:"group", text, image_seqs[]} → 202 {seq,job_id,ts}(同私聊)
- 用户发图:POST /chat/api/upload multipart(char_id=group)→ {seq,media_path}(同私聊)
- 轮询增量:GET /chat/api/poll?char_id=group&since=<seq>&full=0 → {msgs,last_seq,...}
- 初始全量:GET /chat/api/poll?char_id=group&since=0&full=1 → 最近 200 条(⚠ /api/history 拒绝 group,不可用)
- typing:GET /chat/api/group/typing → {typing:[char_id...]}(五角色 id 数组);⚠ poll 响应内 typing 字段在群分支语义不同,勿依赖
- 重置:发消息 /new(用户侧发文本"/new")→ 后端写系统行"群聊记忆已重置"+purge(返回 {is_new,seq,ts})
- 消息行字段(与私聊同构):seq/char_id("group")/role(user|assistant)/kind(content|image_in|image_out|voice)/content/media_path/meta{mode,speaker,dur,vision}/ts
  - **群 assistant 行 meta.speaker=发言角色 id**(私聊无此字段)→ App ChatMessageMeta 需扩展
  - 语音行:meta.dur=秒数;识图行:meta.vision=描述(渲染👁已识图)
- 渲染口径(web groupRender/groupAppend 实测):全量渲染无过滤;相邻消息时间差>300s 插时间胶囊;系统行(role=system)灰色居中;用户行右侧白泡

## 3. App 现状锚点(摸底 2026-12-31)
- ChatService.swift(1025 行,enum):
  - baseURLString=homeFeedBaseURL+"/chat";apiPrefix=/chat/api;assetURL(for:)拼媒体
  - poll(charId:since:full:) → ChatPollResponse / sendMessage(charId:text:imageSeqs:) → ChatSendResponse / uploadImage(charId:data:fileExtension:) → ChatUploadResponse —— **全部带 charId,传 "group" 即复用**
  - fetchChars()(/chars,无群卡)/fetchConfig()(/config,含 bg_all)/fetchHistory(⚠拒 group)
  - ChatMessageMeta(62-123 行):error/vision/dur/mode/hasModeEvt/src,**缺 speaker**;自定义 init(from:)/encode(to:) 需同步加字段
- CacheStore.swift(enum,397 行):
  - loadChatMessages(charId:)/saveChatMessages(_:charId:) → 文件 chat_<id>.json;normalizeMessages(limit: chatWindowLimit)(30 条窗口)
  - ⚠ 过滤条件 $0.charId.isEmpty || $0.charId == id 且 **isVisibleInChat** —— 群行是否被 isVisibleInChat 误滤需 S15 验证(meet/mode_evt 过滤逻辑若按 kind/role 判定则群行安全)
- ChatView.swift(2348 行):ChatListView(列表,ChatListViewModel+ChatDigest)+ChatRoomView(私聊房间,含语音播放器/发图/底图逻辑)
- MeetView.swift:见面模式气泡(复刻模板:S16 群聊气泡规范来源)+ChatBackgroundStore(底图缓存,/api/config bg 槽)
- AppBranding.swift(Models/):homeFeedBaseURL=https://macbook-pro.tailbcb960.ts.net,userName="小墨"
- 角色五人组(家园):夏以昼/秦彻/黎深/沈星回/祁煜 — 群卡六格=5角色+用户(小墨);角色气泡色(照 web 群):夏橙/秦红/黎蓝/沈紫/祁粉,带名字标签
- 通知:NotificationCoordinator 本地通知(无 APNs);私聊逐条模式,S17 需加群聚合入口

## 4. 群卡数据聚合(digest 无群卡 → App 自建,照 web)
- 数据源:CacheStore.loadChatMessages(charId:"group")(30 条缓存)+ poll 全量首拉
- GroupDigest(pure struct):lastSeq/lastTs/preview("名字:文本"|"名字:[图片]"|"名字:[语音]"|系统行原文截断)/typingIds(来自 /api/group/typing)
- 未读数:群进入房间读 state 用 ChatReadStore 模式,charId="group"(S17 接线)

## 5. DSH 执行链(照 S1-S14 惯例)
- dsh wrapper=/Users/potato/.local/bin/dsh(绝对路径);派单=cd DreamLanding && nohup dsh headless "<任务>" > s15_dsh.log 2>&1 &(log=仓库根)
- 前置:Xcode 开着 ios/DreamLanding.xcodeproj;⚠勿与 GLM 并发;串行
- DSH 直写仓库(S1 先例);任务书=docs/tasks/S<N>_TASK.md;完成后 GA 派独立子 agent 审计(read-only)→回写→清残留→GA commit
- 新 Swift 文件须手工纳入 project.pbxproj(fileRef/group/Sources phase,S1 先例;或 Xcode 插件建文件)

## 6. 构建模板(S1-S7 既有 workaround)
```
xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding \
  OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' \
  -derivedDataPath ios/build/dl_s15 build CODE_SIGNING_ALLOWED=NO
```
(具体 scheme/destination 以 S1-S14 实际为准,DSH 从 progress.md 检索核对)

## 坑录
- /api/history 对 group 直接拒绝 → 一律走 poll
- poll 的 typing 字段群分支返真值(数组)≠私聊布尔语义 → 群 typing 只认 /api/group/typing
- CacheStore isVisibleInChat 过滤器对群行的行为未验证(S15 W3 必验,防群消息缓存静默丢行)
- web 端长按删除挂云端 purge API;主人拍板 App 版仅删本地缓存,勿抄 web 的 purge 调用
- ChatMessageMeta 自定义 Codable:加 speaker 须同时改 init(from:)/encode(to:)(缓存回环保真)

## 7. S15 执行新发现(2026-12-31)

- **CacheStore 群行判定(S15 W3 实测结论:无需改动)**:实读 `ChatMessage.isVisibleInChat`(ChatService.swift L181-189 附近)只过滤 `meta.mode == "meet"`、`hasModeEvt == true`、`content` 前缀 `"—— 意识同步"`;群行(assistant+`meta.speaker`、`meta.mode="group"`、user/system、content/voice/image_in/image_out)均不命中 → 全部放行。`saveChatMessages`/`loadChatMessages` 的 `charId.isEmpty || charId == id` 对 `"group"` 放行;`normalizeMessages` 按 seq 去重排序后 `suffix(30)` 对群缓存生效(实测 35 条存 → 读回 seq 6...35 共 30 条)。**未加 isVisibleInGroup,CacheStore.swift 零改动。**
- **typing 实探**:2026-12-31 `GET https://macbook-pro.tailbcb960.ts.net/chat/api/group/typing` → HTTP/2 200,`content-type: application/json`,body `{"typing":[]}`(无人在打字时为空数组;只读探活一次,未调用写端点)。
- **类型命名口径**:任务书 W2 正文写 `ChatGroupTypingResponse`,§5 交付物清单写 `GroupChatTypingResponse`;按交付物清单且与 `GroupChatService`/`GroupChatDigest` 统一,代码采用 **`GroupChatTypingResponse`**(Codable,顶层 `typing:[String]`)。
- **网络复用实现**:`ChatService.perform` 仅从 `private` 放宽为 internal(唯一可见性改动,无其他重构),`GroupChatService.fetchTyping()` 直接复用该底座;`fetchTyping` 只在 JSON 解码失败时 catch 打 `print("[GroupChatService] typing decode failed: ...")` 返回 `[]`,连接/HTTP 错误仍经 `async throws` 上抛(复用 `ChatServiceError`)。未复制 URLSession 实现。
- **buildDigest 口径细节(供 S16/S17 对齐)**:
  - 取 `seq` 最大的一条(入参乱序也稳定);`lastTs` 仅在 `ts > 0` 时非 nil;消息为空 → `lastSeq=0`、`lastTs=nil`、`preview=""`、`typingIds` 原样透传。
  - 文本先按 `.whitespacesAndNewlines` 折叠为单空格并 trim;系统行(`role=="system"` 或 `kind=="system"`)用折叠后的 content 原文截 20 字(无前缀/不用媒体标签);`image_*`→`[图片]`、`voice`→`[语音]`;非媒体空 content 回退 `……`(照 web)。
  - 截断为 `String.prefix(20)`(按字符,不追加省略号);前缀分隔符按任务书字面用 ASCII `:`(web 群卡当前用全角 `：`,S16 若需逐字一致可再统一);user 前缀 `AppBranding.userName`("小墨"),assistant 用 `meta.speaker` 映射(硬编码五人组 xiazhou/shenxinghui/lishen/qiyu/qinche,与 web CMAP 一致;未知 speaker 原样回退,空 speaker 回退"群成员")。
- **自测环境坑**:宿主 bash 沙箱下 `CacheStore` 写 `~/Library/Caches/dl_cache` 会被静默拒绝(返回 false/空加载),单测需 `CFFIXED_USER_HOME=/tmp/...`(`HOME` 环境变量对 Foundation `cachesDirectory` 无效);`swiftc` 自测还需 `CLANG_MODULE_CACHE_PATH` + `-module-cache-path` 指向可写目录。测试脚本/缓存均已清理。
- **pbxproj 新 ID(沿用 S 系规律)**:fileRef `D5E2A100000000000000000F`、buildFile `D5E2A1000000000000000010`;仅注册到主 App target 的 Sources build phase(未动 Widget target)。

## 8. S16 执行新发现(2026-12-31,群聊房间页 UI)

- **W1 `meta.system` 真实口径**:后端群消息存在两种系统行——① `role:"system", kind:"text", meta:{mode:"group", system:true}`(群内旁白/「某某欲言又止」行,线上实读已见);② `/new` 重置行 `role:"assistant", kind:"text", meta:{mode:"group", system:true}`。`ChatMessageMeta` 补 `system: Bool?`(用 `ChatDecode.bool` 解码,兼容 true/1/false,`encodeIfPresent` 回环),`ChatMessage.isSystem = role=="system" || kind=="system" || meta?.system == true` 后两类都识别;私聊后端/旧缓存无 `system` 键 → nil,私聊判定完全不变。
- **线上群消息形态(只读运行房间 poll 得到,未写数据)**:`user` 行 `meta.speaker="小墨"`,assistant 行 `meta.speaker` 为五角色 id,系统旁白行 `role:"system"+meta.system`;`GroupChatService.buildDigest` 经 W1 后对 /new 行输出系统原文截断(不再错误加「群成员:」前缀)。
- **`/new` 后端语义**:只重置五角色群记忆并追加一条系统行到原 messages 表,seq 单调递增、旧聊天记录仍在(所以重置后 `pollInitial` 会返回旧历史+重置行,本地缓存清除后重写最近 30 条);回退保护(`poll` 返回 seq < 本地 since max → 清缓存+pollInitial)按任务书保留,仅服务端水位真回退时触发。
- **typing UI 口径**:`GroupChatDisplayLogic.typingDisplayNames` 用 `GroupChatService.speakerName` 映射、去空去重保序;1-2 人显示「A、B 正在输入…」,3 人及以上显示「A、B 等正在输入…」。房间头部副标题与底部 typing 胶囊共用同一文案;每次 poll(含失败分支)后顺带 `fetchTyping`,typing 网络失败保留上次显示,下轮成功纠正。poll 返回自带的 `typing` 布尔字段仍未使用(群语义 ≠ 私聊)。
- **时间胶囊口径**:首条 `ts>0` 显示;其后仅 `当前消息.ts - 上一条消息.ts > 300` 才显示(恰好 300s 不显示),按相邻消息判定而非「上次显示时间」(群消息全量渲染无过滤,和 web `groupAppend` 一致)。
- **`@` 光标处插入落地方式**:SwiftUI `TextField` 拿不到光标/选区,改用 `UIViewRepresentable` 包 `UITextView`(`GroupMentionTextView`,iOS 17 目标)维护 `selectedRange`;纯逻辑 `GroupChatDisplayLogic.insertMention` 按 UTF-16 `NSRange` 替换并返回新光标位,未聚焦时追加到末尾并主动 `becomeFirstResponder`;输入框用 `sizeThatFits` + `NSString.boundingRect` 按内容算高(36...104,超高内部滚动),文字用 `.subheadline` 语义字体随 Dynamic Type 缩放。
- **UI 排版两个坑(后续切片注意)**:
  1. **底部浮层胶囊(typing)遮挡末条消息**:把 `.padding(.bottom, 60)` 加在 `LazyVStack` 外侧时,底部锚点在 padding 之前,`scrollTo(anchor, .bottom)` 对齐后 padding 在视口外,末条会被浮层盖住;正确做法是把预留空间的 `Color.clear.frame(height: 55)` 放进 `LazyVStack` 内、底部锚点之前(本实现锚点前固定 55pt,typing 胶囊 + 底部 10pt 均不遮消息)。
  2. **气泡内 `frame(maxWidth: .infinity)` 会放大按钮命中区**:语音气泡整泡是 Button,`frame` 必须放在 Button 之外并对齐到 `maxBubbleWidth`,不要放进 label 链里;角色/用户图片气泡按私聊口径上限 180×240。
- **置顶群卡实现**:卡片数据 = `CacheStore.loadChatMessages(charId:"group")` + `GroupChatService.buildDigest(messages:typingIds:)`(S15 的 ASCII `:` 与 20 字截断口径沿用);缓存为空时预览回退「和五个角色一起聊天」;卡片自带 15s 本地轮询(`.task(id: scenePhase)`,仅 active 运行,回列表 onAppear 先读缓存),为了不碰 `SyncScheduler` 未新增 module;头像用 `ChatService.assetURL(for:)` + `AsyncImage`,失败回退角色马卡龙色块+末字首字;未读红点/通知聚合留 S17。**S17 注意**:群房间使用 `SyncScheduler` 的 `.fast` + `.chatRoom("group")`, SyncScheduler 的 `suppressedChatCharIds` 会包含 `"group"`(当前只影响私聊 chars 通知评估,做群聚合通知时需一并考虑)。
- **背景与配色**:房间/卡片均走 `ChatBackgroundStore.prepare(charId:"group")` 读 `bg_all['group']`(有图铺图 + 轻压暗;无图回退自绘奶油+薄荷柔光渐变 `GroupCanvasBackground`);角色色复用 `MeetCast.tone(for:)` 马卡龙色,角色气泡为独立实现的彩铅纹理(MeetView 的 `MeetCrayonSurface` 为 private 不可跨文件调用);小墨气泡为右侧奶油白(深浅色均保持暖奶油白+深墨字),系统/时间/typing 胶囊用 `.ultraThinMaterial`+白/深玻璃叠色+发丝边;输入/发送/芯片按钮均 ≥44pt 命中区并带无障碍 id(`group-back`/`group-reset`/`group-send`/`group-photo`/`group-mention-*`/`group-chat-row` 等)。
- **验证环境备注**:本机 `ios_sim_boot` 的 `serve-sim` 因宿主 PATH 无 node 报 `env: node: No such file or directory`;模拟器渲染核验用 `xcrun simctl`(boot/install/launch/openurl/screenshot/appearance)+ 仅本机临时视觉路由补丁完成(补丁已还原,仓库无痕),`ios_sim_tap_*` 未用于交互。后续切片若需真实点击,需先修宿主 node PATH 或装 AXe。

## 9. S17 执行新发现(2026-12-31,未读红点+通知聚合+主页入口)

- **未读/通知纯逻辑口径(代码+断言双覆盖)**:`GroupUnreadPolicy` — 红点 `max(0,lastSeq-readSeq)`(无已读基线=0);通知决策顺序:①`lastSeq<=0` skip;②未读<=0 且有 notified 键→`clear`(无键→skip,优先于 suppressed);③suppressed→`updateBaseline(seq:lastSeq,count:unread)`(跳过投递但推进基线,防离室补弹);④有 `notifiedSeq` 且 `lastSeq<=notifiedSeq`→skip(同水位/回退不重复);⑤N:有 `notifiedSeq` 取 `lastSeq-notifiedSeq`(自上次通知以来新消息),否则取当前未读数。键结构复用私聊 `identifier(for:)`/`notifiedCountKey`/`notifiedSeqKey`(charId=`group` → `chat-unread-group` / `dl_chat_notified_unread_group` / `dl_chat_notified_seq_group`),deep_link `dreamlanding://chat?char_id=group`。
- **首次不轰炸历史**:群红点/通知入口均先 `ChatReadStore.seedIfNeeded(charId:"group", lastSeq: 当前水位)`;群卡/主页 `cachedUnreadCount` 无缓存(lastSeq=0)返回 0 且不播种;W1 进室也 seed+markRead+`ChatUnreadNotifier.clear("group")`;初始渲染/增量/发送成功三处 `markRead` 只增不减。
- **W3 调度器群 digest 细节**:`fetchGroupChatDigest` 以本地群缓存最大 seq 作 since(`pollIncremental`),缓存为空首次 `pollInitial`;单飞 `groupDigestTask` + 1s `groupDigestCache` TTL,仅 `isForeground`;拉回后与最新缓存按 seq 合并去重、`suffix(30)`;群房间打开时 `suppressedChatCharIds` 含 `"group"` → 不写缓存(房间自维护)且 `evaluateGroup` 走 `updateBaseline`;`runChatUnreadCheck` 私聊 digest 后追加,无新定时器。
- **聊天 deep link 与 W4 范围观察**:`dreamlanding://chat?char_id=group` 由 `AppRouter` 解析为 `.chat("group")` 置 `chatOpenRequest`;因私聊列表无 `group` digest,`ChatListView.handleChatDeepLinkIfNeeded` 识别 `char_id=="group"` 后消费请求并置本地 `deepLinkDigest`(name=`相亲相爱一家人`),`navigationDestination` 按 `digest.charId == "group"` 推 `GroupChatView()`。该路由支路落在 `ChatListView`(超出任务书 W4 字面「仅群卡 section」),未触碰 `ChatRoomView`/`ChatRoomViewModel`/私聊 digest 逻辑,留审计确认。
- **主页红点不新增轮询**:HomeView `groupUnread = GroupChatService.cachedUnreadCount()`,仅在 `onAppear` / `scenePhase == .active` / `route` 变化重算;Home bento 卡与群卡共用 `GroupUnreadBadge`(#FA5151 / 11pt semibold / ≥18 胶囊 / >99 `99+`),无未读时隐藏红点(Home 仍保留 chevron)。
- **模拟器真实验收技巧**:①旧合成污染(`dl_chat_read_seq_group=9010`/notified=3/9013/群缓存 seq 9001-9013)通过 `xcrun simctl uninstall` + 重装 + 清 simulator 全局 defaults 域清除;`xcrun simctl spawn defaults` 读写的是设备全局 `/data/Library/Preferences/<bundle>.plist`,不是 App 容器偏好,清理 App 内 UserDefaults 不能只靠它。②不改源码制造真实数据未读:用 `xcrun simctl launch <udid> <bundle> -dl_chat_read_seq_group <lastSeq-3> [-dl_chat_notified_seq_group <大值>]` 走 `NSArgumentDomain` 覆盖读取(进程内有效、磁盘不污染);注意同进程 `markRead` 虽写盘,但 argument domain 仍覆盖读取直到重启。③`simctl openurl` 打开自定义 scheme 会弹「在"DreamLanding"中打开？」系统 sheet,需 AXe 点「打开」;此环境 AXe 已缓存(`~/Library/Caches/dsh-ios/bin/axe/1.8.0`),`ios_sim_tap_element`/`ios_sim_ui_tree`/`ios_sim_find_text` 均可用,即使默认 PATH 无 node(宿主 node 在 `~/.nvm/versions/node/v24.16.0/bin`)。④通知权限弹窗可由 `ios_sim_tap_element(label:"允许")` 处理;允许后前台横幅约 2s 出现、6s 自动消失(SpringBoard 日志 `requestIdentifier: chat-unread-group`),OCR 对 body 可能合并空格(「有3条新消息」);未读清零重启后 `evaluateGroup .clear` 会移除 pending/delivered 并清 notified 键。
- **构建 flag 异常**:收尾指令提供的 `OTHER_SWIFT_FLAGS='(XMXt9lAdg ... = -DIWZUIB -suppress-warnings)'` 原样传入触发 `SwiftDriver unknown argument: '-suppress-warnings)'` exit 65;合法构建仍用 `findings §6` 标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`(0 error,36 行基线 warning)。后续派单请只给合法 flag。
- **临时 fixture**:前会话在 `DreamLandingApp.swift` 加的 `S17VisualFixture` 与其 `import UserNotifications` 已整文件还原(0 diff),仓库无任何 fixture 代码残留。


## 10. S18 执行新发现(2026-12-31,长按删除本地隐藏·群+私聊)

- **ChatDeleteStore 口径**:`ChatService.swift` 贴 `ChatReadStore` 新增 `ChatDeleteStore`，键 `dl_chat_deleted_seqs_<charId>`(私聊角色 id / `"group"`)，值 JSON 升序数组；纯函数 `decodeSeqs/encodeSeqs/inserting/filtering`；`add` 幂等且忽略 seq<=0；`removeAll` 供群重置联动。群 `reloadAfterReset()`(重置按钮确认 + `/new` 文本成功共用)先 `removeAll("group")` 再清缓存重拉。乐观 pending 行(seq<=0)仅在内存移除，不入持久表。
- **统一防线 `isVisibleInChat`**:`ChatMessage.isVisibleInChat` 追加「seq>0 且命中本 charId 隐藏表 → false」。原因：S17 `SyncScheduler.fetchGroupChatDigest` 以本地缓存最大 seq 为 since 调 poll 并把结果合并回 `CacheStore`(且按红线禁改 `SyncScheduler.swift`/`CacheStore.swift`)；若只在 VM 展示层过滤，删掉最新群消息后 15s 调度器会把隐藏行写回缓存文件并影响群卡。加此判定后 `CacheStore.load/save` 与调度器合并都会自然剔除隐藏行(隐藏表为空时行为与原语义完全一致)。同时两 VM 的 ingestion 点仍保留显式 `!deleted.contains(seq)` 过滤(双重保险，含 charId 为空的历史缓存行)。
- **水位口径**:群/私聊 VM 初始缓存与 `applyInitial`/`loadLatestHistory` 的 `sinceSeq` 保持按服务端/缓存原始最大 seq 推进(不因隐藏最新行回退)，避免 2.5s 轮询反复重拉已隐藏消息；`applyPoll` 仍按 `response.msgs` 原始 max 推进。
- **群卡 vs 私聊列表**:群卡 `GroupChatCardModel` **0 diff(S18B 已回退 `visibleCachedMessages` 与 3 处调用替换)**；其数据源 `CacheStore.loadChatMessages(charId:"group")` 内部过滤 `isVisibleInChat`，隐藏 seq 在 load/save 时统一剔除，群卡摘要/红点/时间自动回退到上一条可见消息。私聊列表 `ChatListView` 属禁改区域，摘要仍显示服务端 digest(会保留已删消息预览)，本地删除按任务范围只作用于房间与 ingestion/缓存。
- **交互实现(impeccable 走查)**:contextMenu 只挂在气泡内容(文本/图片/语音，非系统行)上，`Button(role: .destructive)` + `Label("删除", systemImage: "trash")` 由系统渲染红色；确认弹窗为原生 `confirmationDialog("删除这条消息？")` + message `仅从本地移除` + destructive 删除 + cancel role；删除确认后 `.sensoryFeedback(.success, trigger:)`(iOS 17)，长按菜单本身另由系统提供触觉；删除后 toast `已从本地移除`，若删的是正在播放语音则先 `audio.stop()`。iOS 27.3 模拟器实测 confirmationDialog 呈锚定气泡样式且系统只显示破坏性「删除」按钮(取消=点外部)，代码保留 cancel 按钮。
- **模拟器长按自动化**:AXe 1.8.0 支持 `axe touch -x <pt> -y <pt> --down --up --delay 1.0 --udid <UDID>` 做真长按(坐标=设备点，不是像素；402x874 屏)；菜单项/弹窗按钮可用 OCR 点按。`ios_sim_ui_tree` 的 element frame 也可定位。
- **真数据验收记录**:群删真实 seq 1688、私聊(shenxinghui)删真实 seq 1649；容器 prefs 持久 `dl_chat_deleted_seqs_group="[1688]"` / `dl_chat_deleted_seqs_shenxinghui="[1649]"`；缓存 12→11 / 30→29 且后续 20s 轮询、全量重拉、杀进程重启均不复活；重启后群卡预览回退到 seq 1687。验收未按发送/重置(写端点零实弹)。
- **构建/断言**:标准 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` clean build 0 error、warning 36 行基线(改动 3 文件 0 warning)；独立 `swiftc` 断言 45/45(S18 测试脚本已清理)。
- **S18B 返工记录(2026-12-31，独立审计第 6 项 FAIL)**:回退 `GroupChatCardModel` 的 3 处 `Self.visibleCachedMessages()` 调用(恢复为 `CacheStore.loadChatMessages(charId: GroupChatService.groupId)`)并删除 helper/注释，`GroupChatCardModel` 区域与 HEAD 逐行一致，`GroupChatView.swift` 最终 +80/-6(原 +92/-9)。链核验:`CacheStore.loadChatMessages` 过滤 `isVisibleInChat`，而 `isVisibleInChat` 命中 `ChatDeleteStore.deletedSeqs(for: charId)` 即隐藏，真实群缓存行 `char_id="group"`，故群卡无需展示层过滤。独立 `swiftc` 断言 31/31(含隐藏 1688→群卡 digest 1687 预览 `夏以昼:来了，我在呢`；再隐藏 1687→1686 预览 `小墨:我那么大个哥呢？好好吃饭没？@夏以昼`；未过滤保存/重启/私聊同 seq/pending/reset)；标准 flag 增量构建 exit 0/0 error(改动文件 0 warning，36 行基线)。模拟器真数据复核:进群删最新真实 seq 1687→隐藏表 `[1687,1688]`、群缓存 10 条(1677-1686)、轮询 18s 不复活→返回聊天列表群卡预览由 1687「夏以昼：来了，我在呢…」回退到 1686「小墨:我那么大个哥呢？好好吃饭没？@夏以昼」，16s 刷新仍正确；截图保留 `/tmp/dl_s18b_shots/rework_01..04_*.png`(逐张上传)。


## 11. S19 执行新发现(2026-12-31,群聊气泡按句拆分 + 房间UI紧凑化)

- **`GroupSentenceSplit` 口径(顶部纯逻辑区,无 SwiftUI 依赖)**:遇 `。！？`(含半角 `!?`,与任务书 `!!!` 示例一致)断句;连续句末标点归前句;紧跟标点的句末引号 `」』"”’` 跟随本句。**额外把 `）)` 加入收尾字符**:`MeetBubbleParser` 的旁白保留括号(`（……。）`),若括号不跟随会在拆句后产生孤立「）」气泡;加后 1678/1679/旁白类文本均可正常拆且不丢括号。换行用 `Character.isNewline`(Swift 把 `\r\n` 视作单 Character,不能用 `== "\n" || == "\r"` 判断),全角空格 `　` 纳入 trim;空串/纯空白返回 `[]`,UI 侧用 `……` fallback。
- **拆泡只作用于服务端文本行**:`MeetBubbleParser.parse` 结果按 part 逐段拆;`.say` 用 `GroupCrayonBubble`、`.narration` 用玻璃斜体;同 part 内 `VStack(spacing: 4)`,part 间仍 8;用户行右侧 `VStack(spacing:4)`;头像/昵称/时间胶囊/contextMenu 外层结构不动。**pending(`seq <= 0`)与图片/语音不拆**:userContent/assistantContent 均先走 image/voice 分支,文本分支加 `message.seq <= 0 ? [原串] : sentences(...)`;语音图片与 S18 删除菜单共用原分支。
- **seed 防纹理复用**:`GroupMessageRow.seed(seq:index:subIndex:)` 把 `(index,subIndex)` 打包为 64 位 order 再乘奇数常量;同一消息各子泡彩铅纹理种子独立;`GroupFreshArrival` 仍在整行外层(一次入场不串扰)。
- **紧凑化实测(AX 树,402×874 iPhone 18 Pro)**:顶栏只保留标题+条件 typing 副标题,纵向 padding 6→2、头像 40→34 → 顶栏内容高 48pt(返回/重置按钮 44×44 在 y=64..108,消息区 y=110);芯片行 48→44(ScrollArea y=746..790,六枚按钮均 44 高),顺序 夏以昼/沈星回/黎深/祁煜/秦彻/全体,identifier 全部沿用,横向内容宽约 459 > 402 → 静止时「全体」在 x=373 仅露图标,右滑后完整在末位(x315.67..390);`composerBar` top 4→2/bottom 8→4,底部 chrome 总高 104→94(芯片 44 + 2 + 输入 44 + 4,底部安全区 34 在 y=840..874),视口净增 10pt;所有触控目标保持 ≥44pt。
- **模拟器自动化备忘(本机)**:`ios_sim_boot` 仍因 PATH 无 node 失败(serve-sim code 127);用缓存 AXe 二进制(`~/Library/Caches/dsh-ios/bin/axe/1.8.0/axe`)的 `tap`/`drag --steps`/`describe-ui` + `xcrun simctl io screenshot` 完成导航/滚动/取值;`ios_sim_find_text`/`ios_sim_ui_tree` 仍可用。`axe swipe` 对 SwiftUI 纵向滚动距离偏小/不稳,`axe drag` 多步更可靠;`describe-ui` 可直接拿到 AXUniqueId(AXe 字段为 `AXUniqueId`,非 `identifier`)与精确 frame 供布局对比。
- **真数据验收(只读)**:保留 S18 后真实容器(`dl_chat_deleted_seqs_group="[1687,1688]"`,可见真实群消息 1677-1686 共 10 条);浅色安装新构建后实拍:1678/1679/1684/1685 各拆 2 泡,1686 小墨拆 3 泡(`我那么大个哥呢？`/`好好吃饭没？`/`@夏以昼`),1680 含 `....` 无句末标点保持 1 泡;无写端点调用、未发新消息。真实历史暂无括号旁白/图片/语音行,这些路径由断言+代码走查覆盖。
- **文档/红线**:仅改 `GroupChatView.swift`(+156/-82,样式块缩进重排计入);`server/`/`MeetView`/`ChatService`(含 `MeetBubbleParser`)/`ContentView`/`HomeView`/`DreamLandingApp`/`SyncScheduler`/`NotificationCoordinator`/`NotificationService`/`ChatView`/`pbxproj` 0 diff;构建标准 flag `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` clean build 0 error、warning 36 行基线、改动文件 0 warning;独立 `swiftc` 断言 53/53;pending 守卫后复跑通过;截图 3 张保留 `/tmp/dl_s19_shots/01..03_*.png`;未 commit。


## 12. S20 执行新发现(2027-01-01, 群聊UI对齐家园网页 + 底栏磨玻璃)

- **网页→iOS 字号换算定论**: 家园群聊网页 `viewport=device-width,initial-scale=1` → 手机上 CSS px 与 iOS pt 严格 1:1,直接抄值(气泡 15.5pt/500、名字卡 12pt、芯片 12pt);电脑上显大=浏览器窗口宽,不是字号大。App 此前显大的真凶=SwiftUI 语义字体(.body/.subheadline 等)随 Dynamic Type 放大,S20 全换 `Font.system(size:)` 固定字号。
- **磨玻璃底栏调法**: bottomChrome 本就垫 ultraThinMaterial,但被 0.72 米白 bottomBarFill 闷死;要透色=fill 压低(0.45 视觉仍偏实,0.30 才见"色晕"),chip/input 保持高 α 实白胶囊浮层,层级单调(底 0.30 < 输入 0.66 < 芯片 0.74)防浑浊;材质磨砂只能透"色晕",形状轮廓透不出(blur 本质),验证透形需滚动内容经过。
- **DSH 构建坑(模拟器版)**: DSH 自带 xcodebuild 模板无 -destination → 产物落 Debug-iphoneos,`simctl install` 报"无法在 iOS Simulator 上安装";模拟器版须显式 `-destination 'generic/platform=iOS Simulator'`(S20 任务书已带,S20.1 沿用 dl_s201_sim 增量)。
- **模拟器 App 配置注入**: `xcrun simctl spawn <UDID> defaults write group.com.example.dreamlanding dl_server_url/dl_bearer_token`(App Group=UserDefaults suiteName);token 从 server/config.json 直读进 subprocess 参数,不经 stdout;深链 `xcrun simctl openurl <UDID> 'dreamlanding://chat?char_id=group'` 直进群房省手动导航。
- **DSH 派单姿势(本机)**: `cd 项目根 && nohup ~/.local/bin/dsh --profile headless "短 prompt 指向任务书" > log 2>&1 &`;DSH 自动发现 ~/.dsh/skills/(impeccable 等);log 尾部 "[Timeout Error]" 常为 GA 侧 code_run 超时假阳性,验 `ps <PID>` 才作数。
- **vision 审 UI 分寸**: vision 建议与主人措辞冲突时以主人为准("稍微"磨玻璃→不追加强透视,不过度工程);vision 对比度/层级判断可信,透形类诉求需滚动后复验。
