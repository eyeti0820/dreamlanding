# S15 独立审计报告(群聊服务层 · 零 UI)

- 审计日期:2026-12-31
- 审计身份:独立审计员(未参与 S15 实现)
- 审计基准:`docs/tasks/S15_TASK.md`、仓库根 `findings_群聊.md`(§2 API 契约)、`progress_群聊.md` S15 完成自述
- 审计约束:除本报告外未写入仓库任何文件;未执行 `git add/commit`;未重启服务;仅探针只读 `GET /chat/api/group/typing` 一次;写端点零调用;构建产物与临时自测脚本均在 `/tmp` 且已清理
- 实物核验方式:逐行代码走查 + 真实源码 `swiftc` 独立自测(解码/编码/缓存回环/digest)+ 只读线上探针 + 独立 `xcodebuild` 全新 DerivedData 构建 + `git diff/status`/pbxproj 全文去重/plutil 校验

---

## 一、结论总表

| # | 审计项 | 结果 |
|---|--------|------|
| 1 | ChatService.swift speaker 改动(decode/encode/init 对称、旧缓存兼容、speakerId 透传) | **PASS** |
| 2 | GroupChatService.swift 与后端契约逐字段核对 | **PASS** |
| 3 | speakerName 映射与后端真实角色 id 逐一比对 | **PASS** |
| 4 | buildDigest 语义与 W4 规格一致 | **PASS** |
| 5 | pbxproj diff 4 行、ID 无冲突、仅主 App target | **PASS** |
| 6 | 红线:Views/server 零改动、私聊调用点零改动、git status 无仓库内临时残留 | **PASS** |
| 7 | 独立重跑 xcodebuild(BUILD SUCCEEDED / 0 error / GroupChatService 参与编译 / 清理 DerivedData) | **PASS** |
| 8 | 新文件尾随:s15_dsh.log 保留且未算仓库杂物 | **PASS** |

**最终结论:8/8 PASS,0 FAIL,建议验收通过。**

---

## 二、逐项审计证据

### 1. ChatService.swift speaker 改动 — PASS

- 字段定义:`ios/DreamLanding/Services/ChatService.swift:70` 新增 `let speaker: String?`。
- 三处对称:
  - `CodingKeys` 含 `speaker`:`ChatService.swift:72-75`(第 73 行)。
  - 成员初始化 `init(... speaker: String? = nil)` 并将 `self.speaker = speaker`:`ChatService.swift:77-87`(第 86 行);默认值 nil,追加在参数末尾,既有调用点源码兼容。
  - `init(from:)` 使用 `try? box.decode(String.self, forKey: .speaker)`:`ChatService.swift:109`。
  - `encode(to:)` 使用 `try box.encodeIfPresent(speaker, forKey: .speaker)`:`ChatService.swift:126`。
- `speakerId` 透传:`ChatService.swift:186-187` `var speakerId: String? { meta?.speaker }`,不改写、不做映射。
- 独立验证(用仓库真实 `ChatService.swift` + `GroupChatService.swift` 编译成独立 macOS 可执行测试,非纸面推断),speaker 相关 14 项断言全部 PASS:
  - 合成 JSON `meta.speaker:"xiazhou"` / `"夏以昼"` → `meta.speaker` 与 `speakerId` 均正确透传,其余 meta(mode/dur)保留。
  - 旧缓存兼容:`meta` 无 `speaker` 键 → `speaker=nil`、`speakerId=nil`;无 `meta` 键 → `meta=nil`;`meta:null` → 不崩、均 nil。
  - 编码回环保留 speaker;`speaker=nil` 时 `encodeIfPresent` 不写出 `"speaker"` 键。
  - `ChatMessageMeta()` 默认 nil、显式 `speaker` 初始化、`ChatMessage` 初始化后 `speakerId` 正确。

### 2. GroupChatService.swift 与后端契约逐字段核对 — PASS

后端只读源码:`/Users/potato/土小豆/系统代码/GA家园系统/Chat/chatapp.py` 与 `/Users/potato/土小豆/系统代码/GA家园系统/Chat/web/index.html`。

| 契约面 | 后端实物证据 | App 实现证据 | 判定 |
|---|---|---|---|
| 基址/前缀 | `/chat` 反代剥前缀,API 路径 `/api/*` | `ChatService.swift:430-436`(`baseURLString`+`/api`)、`:589-620` `perform` 拼接 `apiPrefix+path` | 一致 |
| `GET /api/group/typing` 响应 | `chatapp.py:3407-3410` 返回 `{"typing": list(GROUP_TYPING.keys())}` | `GroupChatService.swift:28-36` 走 `ChatService.perform(path:"/group/typing")`,解码 `GroupChatTypingResponse`(`:126-139`,顶层 `typing:[String]`);解码失败 `catch` 打日志并返回 `[]`(`:32-35`),网络/HTTP 错误仍上抛 | 一致 |
| 线上探针(只读一次) | `GET https://macbook-pro.tailbcb960.ts.net/chat/api/group/typing` → HTTP/2 200、`content-type: application/json`、`content-length: 13`、body `{"typing":[]}` | 实际解码样例 `{"typing":[]}` 与 `{"typing":["xiazhou","lishen"]}` 均 PASS | 一致 |
| poll 参数/响应 | `chatapp.py:3374-3402` 接收 `char_id/since/full`,full 分支取最近 200 条升序;群分支返回 `{msgs, typing(bool), err_seqs}` | `ChatService.swift:499-507` 生成 `char_id/since(max(0))/full`(`"1"`/`"0"`);`GroupChatService.swift:40-42` 初始 `since:0, full:true`;`:45-47` 增量默认 `full:false`;`ChatPollResponse` 解 `msgs/typing/err_seqs`(`ChatService.swift:251-273`);未调用 `/api/history`(后端 `chatapp.py:3413+` 拒绝 group) | 一致 |
| `POST /api/msg`(char_id=group) | `chatapp.py:3223-3279` 接收 `{char_id,text,image_seqs}`;普通群消息 202 返回 `{seq,ts}`(无 `job_id`);`char_id=group` 允许 | `GroupChatService.swift:50-52` → `ChatService.sendMessage`(`:511-516`);`ChatSendBody` 字段 `char_id/text/image_seqs`(`ChatService.swift:350-359`);`ChatSendResponse` 的 `job_id/is_new/ts` 均为可选(`:276-304`),兼容群 202 `{seq,ts}` | 一致 |
| `POST /new`(群重置) | `chatapp.py:3249-3251` 命中 `text.lower()=="/new"` 且无图 → `_group_new`(`:903-923`),200 返回 `{ok,is_new,seq,ts}` | `GroupChatService.swift:60-62` 以 `charId:"group", text:"/new"` 调 `sendMessage`;`ChatSendResponse` 可解 `is_new/seq/ts`(忽略 `ok`),2xx 均接受 | 一致 |
| `POST /api/upload` multipart | `chatapp.py:2957-3014`:取 form `file` 与 `char_id`,允许 `group`(`:2972-2973`),返回 `{seq, media_path}`,`group` 图片行 meta 写 `{"mode":"group","speaker":"小墨"}`(`:3010`,`:3014`) | `ChatService.swift:520-556`:multipart 字段名 `char_id`(`:541`)与 `file`(`:544`),路径 `/upload`(`:550`);`ChatUploadResponse` 解 `seq/media_path`(`:321-327`);`GroupChatService.swift:55-57` 传 `charId:"group"` | 一致 |
| 消息行字段 | `chatapp.py:210-217` `_msg_dict` 返回 `seq/char_id/role/kind/content/media_path/meta/ts`;群 assistant 文本行 meta `{"mode":"group","speaker":char}`(`:713-714`),语音行含 `speaker/dur/src`(`:1561-1563`),图片行含 `speaker`(`:1573-1576`);群用户上传行 meta speaker=`小墨`(`:3010`) | `ChatMessage.CodingKeys` 映射 `seq/char_id/role/kind/content/media_path/meta/ts`(`ChatService.swift:140-144`);`ChatMessageMeta` 已解 `speaker`(`:109`)且忽略未知键;`speakerId` 透传 | 一致 |
| 关于“jsonl 消息行” | 后端消息真相源为 sqlite `chat.db` 的 `messages` 表,经 `_msg_dict` 以 JSON 行返回;仓库 Chat 目录内**没有**逐条群消息 JSONL 文件(唯一 `GEN_LOG=gen_log.jsonl` 为媒体生成日志,`chatapp.py:127`,与消息行无关) | App 消费 poll 返回的 JSON 行,字段与上表一致 | 一致(任务书“jsonl”措辞按后端实际 JSON 行理解) |

补充:`ChatService.perform` 仅由 `private` 放宽为 internal(`ChatService.swift:589`),无其他重构,符合任务书 W2 “禁止改可见性以外的重构”;`fetchTyping` 仅捕获解码失败并按空数组返回,未吞网络错误,符合 W2。

### 3. speakerName 映射 — PASS

- 代码:`GroupChatService.swift:13-19` 硬编码 `xiazhou/shenxinghui/lishen/qiyu/qinche` 五人映射;`:21-24` 空/nil 返回 nil,未知 id 原样回退,仅内部预览用。
- 后端:`chatapp.py:51` `CHARS = ["xiazhou","shenxinghui","lishen","qiyu","qinche"]`;`chatapp.py:52-53` `CHAR_NAMES` 为 `xiazhou→夏以昼、shenxinghui→沈星回、lishen→黎深、qiyu→祁煜、qinche→秦彻`。
- web:`web/index.html:537-543` `CHARS` 表同上 id 与中文名一致,`CMAP` 由该表构建;`:1158-1159` 预览取 `CMAP[sp].name`。
- 独立断言逐一比对,五组 id→中文名全部相同,未知/空/nil 回退行为 PASS。

### 4. buildDigest 语义与 W4 一致 — PASS

- 结构:`GroupChatService.swift:117-122` `struct GroupChatDigest: Equatable { lastSeq:Int; lastTs:Double?; preview:String; typingIds:[String] }`,与 W4 签名一致。
- 取末条:`GroupChatService.swift:67-77` 使用 `messages.max(by: { $0.seq < $1.seq })`(乱序入参也取最大 seq);空数组返回 `lastSeq=0, lastTs=nil, preview="", typingIds` 原样透传(`:68-69`)。
- 预览口径:`GroupChatService.swift:82-112`
  - 空白折叠:`:104-108` 按 `.whitespacesAndNewlines` 切分、去空段、单空格 join(含 trim 效果)。
  - 系统行:`:84-85` `message.isSystem`(`ChatService.swift:183`:role=="system" || kind=="system")用折叠后的 content 原文截 20 字、无前缀、无媒体占位。
  - 图片/语音占位:`:89-92` `isImage`(`image_in`/`image_out`)→`"[图片]"`,`isVoice`→`"[语音]"`;空正文文本回退 `"……"`(:94),文本同时截 20 字。
  - 前缀:`:97-101` user 前缀 `AppBranding.userName`(`Models/AppBranding.swift:22` = "小墨");assistant 前缀 `speakerName(meta.speaker)`,未映射/缺失回退 `"群成员"`;分隔符按任务书字面使用 ASCII `:`。
  - 截断:`:110-112` `String(text.prefix(max(0, limit)))`,按字符 20。
  - `lastTs`:`GroupChatService.swift:73` 仅 `ts > 0` 时非 nil,否则 nil(空消息 nil)。
- 独立自测(真实 `GroupChatService.swift` 编译执行)全部 PASS:
  - 空消息 `preview=""/lastSeq=0/lastTs=nil/typingIds 透传`;
  - 乱序取 max seq;`typingIds` 原样透传;
  - user 文本 `"  你好\n\t世界   测试  "` → `"小墨:你好 世界 测试"`;
  - assistant 25 字正文 → `"夏以昼:" + 20 字`;
  - `image_out`→`秦彻:[图片]`;user `image_in`→`小墨:[图片]`;`voice`→`黎深:[语音]`;
  - 系统行折叠后截 20;空 speaker→`"群成员:hi"`;`ts=0`→`lastTs=nil`;后端形状行(poll JSON)完整通过。
- 说明:与 web 现行 `groupPreviewFromMsg`(`web/index.html:1152-1160`)的差异(web 用全角 `：`、JS 侧未见 20 字截断)已按任务书 W4 字面执行并在 `findings_群聊.md:76-79` 记录,属规格明确选择,不判 FAIL;另见观察项。

### 5. pbxproj — PASS

- `git diff --numstat -- ios/DreamLanding.xcodeproj/project.pbxproj` = **4 added / 0 deleted**,且 4 行均在 diff 中:
  - `project.pbxproj:52` PBXBuildFile 定义(`D5E2A1000000000000000010`,fileRef=`...000F`);
  - `:126` PBXFileReference 定义(`D5E2A100000000000000000F`,path=`DreamLanding/Services/GroupChatService.swift`);
  - `:241` Services group children 加入 fileRef;
  - `:414` 主 App Sources build phase files 加入 buildFile。
- ID 无冲突:
  - 对象定义行(两制表符开头 `= {`)共 **123 个,去重 123 个,重复 0**;
  - `D5E2A100000000000000000F` 全文 3 处:第 52 行被 buildFile 引用、第 126 行自身定义、第 241 行 group 引用;对象定义仅 1 次,无冲突;
  - `D5E2A1000000000000000010` 全文 2 处:第 52 行自身定义、第 414 行 phase 引用;对象定义仅 1 次,无冲突;
  - `plutil -lint ios/DreamLanding.xcodeproj/project.pbxproj` → `OK`。
- 仅主 App target:
  - `:379-416` 的 Sources phase `81B1A30AB23D52FFD0AD533C` 属于 `PBXNativeTarget DreamLanding`(`:272-289`,`buildPhases` 第 276 行含该 Sources),第 414 行在其 files 内;
  - Widget target `DreamLandingWidgetExtension`(`:292-307`)的 Sources phase `3B4D51D2DD343E1EFCACF45F` 未引用 `GroupChatService.swift`(全文仅上述 4 行)。未新增 target。

### 6. 红线:Views/server 零改动、私聊调用点零改动、无仓库临时残留 — PASS

- `git diff --name-only` 仅两个文件:`ios/DreamLanding.xcodeproj/project.pbxproj`、`ios/DreamLanding/Services/ChatService.swift`。
- `git diff --stat -- ios/DreamLanding/Views server` 输出为空 → Views 与 server 零改动。
- `git diff -- ios/DreamLanding/Views/ChatView.swift ios/DreamLanding/Views/MeetView.swift` 输出为空 → 私聊调用点零改动;`ChatService.swift` diff 仅 3 处:`ChatMessageMeta` 增 speaker(模型层)、`ChatMessage` 增 `speakerId` 只读计算属性、`perform` 可见性 private→internal;既有函数签名与调用点未变;`CacheStore.swift` diff 为空。
- `git status --porcelain=v1 -uall` 仅:
  - 修改:`M ios/DreamLanding.xcodeproj/project.pbxproj`、`M ios/DreamLanding/Services/ChatService.swift`;
  - 未跟踪:`docs/tasks/S15_TASK.md`、`findings_群聊.md`、`progress_群聊.md`、`task_plan_群聊.md`(基准/回写文档)、`ios/DreamLanding/Services/GroupChatService.swift`(交付新文件)。
  - 无仓库内临时脚本/自测产物;`.gitignore` 含 `*.log`,运行日志不进入 status。`CacheStore.swift` 未改(与 progress 自述一致)。
- 补充:审计过程中探针/构建/自测均在 `/tmp`,结束后已删除;`/tmp/dl_dd_s15_audit` 已确认不存在。本报告写入后仅新增 `docs/tasks/S15_AUDIT.md` 一个审计产物。
- 补充独立验证 W3(progress 自述的群缓存口径,虽未列入 8 项编号,但属 S15 任务书):使用真实 `ChatService.swift`+`CacheStore.swift` 独立编译,以 `CFFIXED_USER_HOME=/tmp/...` 隔离执行,12 项断言全 PASS——5 条群消息(user/assistant 文本、voice、image_out、system)save/load(group) 5/5 保留且 speaker/mediaPath/dur 不丢;35 条存→读回 30 条且保留 seq 6...35;私聊旧行 speakerId 回环为 nil。代码依据:`CacheStore.swift:9`(30 窗口)、`:116-121`(按 seq 去重排序取 suffix)、`:139/:153`(放行 `charId.isEmpty || == id`)、`ChatService.swift:183-197`(`isVisibleInChat` 仅滤 meet/mode_evt/“—— 意识同步”,群行不命中)。

### 7. 独立重跑构建 — PASS

- 实际执行命令(全新 DerivedData,仓库根):
  `xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s15_audit CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' build`
- 结果:exit code **0**,日志尾部 `** BUILD SUCCEEDED **`,日志 `error:` 计数 **0**;36 条 warning 均为既有基线(改动/新增文件 `ChatService.swift`/`GroupChatService.swift`/`CacheStore.swift` 0 warning)。
- GroupChatService 参与编译证据:构建日志含
  - `SwiftCompile normal x86_64 /.../ios/DreamLanding/Services/GroupChatService.swift (in target 'DreamLanding' from project 'DreamLanding')`
  - `SwiftCompile normal arm64 /.../ios/DreamLanding/Services/GroupChatService.swift (in target 'DreamLanding' from project 'DreamLanding')`
  - DerivedData 中生成 `arm64/GroupChatService.o` 与 `x86_64/GroupChatService.o` 共 2 个目标文件。
- 清理:`/tmp/dl_dd_s15_audit` 及本次审计自测目录/日志已删除并逐项确认不存在。

### 8. 新文件尾随 s15_dsh.log — PASS

- 仓库根 `s15_dsh.log` 仍存在(89,562 bytes,mtime 2026-12-31 11:22),未被删除;`.gitignore` 的 `*.log` 使其不出现在 `git status`,不计仓库杂物。
- 另:`s15_audit.log` 为本次审计会话自身日志(审计开始后生成,内容为本次审计对话记录),同样被 `*.log` 忽略;按“唯一允许写入 S15_AUDIT.md”约束未删除、未改动任何执行方文件。

---

## 三、观察项(均非阻塞,不影响本次验收)

1. **`/new` 重置行的“系统行”口径存在潜在缺口(S16 需注意)**:后端 `_group_new` 写的是 `role="assistant"`, `kind="text"`, `meta={"mode":"group","system":True}`(`chatapp.py:920-922`),而 App `ChatMessage.isSystem` 仅判 `role=="system" || kind=="system"`(`ChatService.swift:183`),web 则额外判 `mt.system===true`(`web/index.html:1124`)。群 `/new` 行因此不会被 App 当作系统行:`buildDigest` 会出 `"群成员:（群聊记忆已重置）"` 而非系统行截断,后续 S16 渲染也需决定是否补 `meta.system` 字段/判定。S15 W4 字面只要求 `role=system`,故不判 FAIL。
2. **类型命名差异**:任务书 W2 正文写 `ChatGroupTypingResponse`,§5 交付物清单写 `GroupChatTypingResponse`;实现采用 `GroupChatTypingResponse` 并与 `GroupChatService`/`GroupChatDigest` 统一,已在 `findings_群聊.md:74` 记录,可接受。
3. **预览格式与 web 的已知差异**:实现按 W4 使用 ASCII `:`、正文截 20 字、系统行先折叠空白再截断;web 现行 `groupPreviewFromMsg` 使用全角 `：` 且未见 20 字截断(`web/index.html:1152-1160`)。已记录 `findings_群聊.md:76-79`;若 S16 要求与 web 群卡逐字一致,需再统一分隔符/截断口径。
4. **群普通 `/api/msg` 响应无 `job_id`**:后端群分支返回 202 `{seq,ts}`(`chatapp.py:3279`),与私聊 `{seq,job_id,ts}` 不同;`ChatSendResponse.jobId` 已为可选,当前兼容。S16 勿假设群发送返回非空 jobId。
5. **`lastTs` 规则**:`ts <= 0` 时返回 nil(`GroupChatService.swift:73`),与 web `Number(m.ts)||groupPreviewTs||0` 的回退语义略有差异;已记录 `findings_群聊.md:77`,影响仅限极旧/异常时间戳,观察即可。
6. **“jsonl 消息行”措辞**:后端实际为 sqlite `messages` 行经 `_msg_dict` 序列化的 JSON(`chatapp.py:210-217`),仓库内无群消息 JSONL 文件;本次按实际 JSON 行字段完成核对,字段齐全。

---

## 四、最终结论

| 结论项 | 结果 |
|---|---|
| 8 个审计项 | **8 PASS / 0 FAIL** |
| 构建 | **BUILD SUCCEEDED(exit 0,0 error)** |
| 红线(零后端/零 UI/私聊零回归/零写端点实弹/无临时残留) | **全部遵守** |
| 总评 | **PASS — 建议验收并进入 S16** |

报告完毕。审计过程中未修改任何源码/文档(仅生成本报告),未 git add/commit,未重启服务。
