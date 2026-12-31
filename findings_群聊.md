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
