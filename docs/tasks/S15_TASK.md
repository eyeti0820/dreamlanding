# S15 任务书:群聊服务层(零 UI)

> 你是本仓库的执行工程师。动手前先通读本文件+task_plan_群聊.md+findings_群聊.md(仓库根)。
> 本片只做数据/服务层,不写任何 SwiftUI 视图(那是 S16 的活)。

## 0. 目标
为「相亲相爱一家人」群聊(char_id="group")建立 App 侧服务层:消息模型补字段、typing 端点、群轮询入口、30 条本地缓存复用、群卡数据聚合。完成后 App 具备群聊全部数据能力,等 S16 接 UI。

## 1. 红线(违者返工)
1. **零后端改动**:只改 iOS 仓库(ios/ 下)与本仓库文档,不碰 GA家园系统
2. **零 UI**:不新增/不修改任何 SwiftUI View 结构;只允许 Services/Models 层改动
3. **私聊零回归**:ChatRoomView/私聊链路行为不变;所有既有函数签名兼容(新增字段/方法用可选与默认参数)
4. **写端点禁实弹**:POST /api/msg、/api/upload、重置 /new 一律禁止真实调用(S3 纪律);只读端点(poll/typing/config)可探
5. 最小 diff;不引入第三方依赖;不留临时文件/死代码

## 2. 现状锚点(先读这些文件)
- ios/DreamLanding/Services/ChatService.swift:enum ChatService;baseURLString/apiPrefix 已封装 /chat;poll(charId:since:full:)/sendMessage/uploadImage 全带 charId → **群直接传 "group" 复用,勿重写**;ChatMessageMeta(62-123 行)自定义 Codable
- ios/DreamLanding/Services/CacheStore.swift:loadChatMessages(charId:)/saveChatMessages(_:charId:)(文件 chat_group.json);normalizeMessages(limit: chatWindowLimit)=30 条窗口
- findings_群聊.md §2:后端群 API 契约(本片唯一事实来源)
- 线上探活参照:ChatService 现有 perform(path:query:) 私有方法(复用它发请求,勿自建 URL 加载)

## 3. 工作项

### W1 ChatMessageMeta 补 speaker
- ios/DreamLanding/Services/ChatService.swift 的 ChatMessageMeta 增加 `let speaker: String?`(CodingKeys case speaker;init(from:) try? box.decode(String.self, forKey:.speaker);encode(to:) encodeIfPresent)
- 保持既有默认值 nil;私聊消息无此字段不受影响(缓存回环兼容:旧缓存 JSON 无 speaker → 解码为 nil ✓)
- 附加:ChatMessage 上加便捷计算属性 `var speakerId: String?`(meta.speaker 透传,群 UI 用)

### W2 GroupChatService.swift(新文件,Services/)
```
enum GroupChatService {
    static let groupId = "group"
    /// GET /chat/api/group/typing → {typing:[char_id...]}(五角色 id 数组,空=无人在打字)
    static func fetchTyping() async throws -> [String]
    /// 初始全量:poll(charId:"group", since:0, full:1) → 最近 200 条(⚠ /api/history 拒 group,勿调)
    static func pollInitial() async throws -> ChatPollResponse
    /// 增量:poll(charId:"group", since: lastSeq)
    static func pollIncremental(since: Int) async throws -> ChatPollResponse
    /// 发消息/发图/重置:直接转调 ChatService.sendMessage(charId:"group",...)/uploadImage(charId:"group",...)(薄封装,注释注明真弹由 S16 用户触发)
}
```
- 请求走 ChatService 现有私有 perform 若不可达,则复制其实现模式(URLSession 配置/超时/错误处理对齐 MomentsService 风格);**禁止**给 ChatService.perform 改可见性以外的重构
- ChatGroupTypingResponse{typing:[String]} 新 Codable;解码失败按空数组+日志,不抛崩溃级错误

### W3 群缓存口径验证+接线
- 验证 CacheStore.saveChatMessages/loadChatMessages(charId:"group")对群行的过滤:`$0.charId.isEmpty || $0.charId == "group"` ✓;**isVisibleInChat 对群行(assistant+meta.speaker/content+voice/image_out 各 kind)必须放行** —— 先读 isVisibleInChat 实现判定;若存在按 kind/mode 误滤群行,加 `isVisibleInGroup` 口径或最小调整,并在代码注释+findings 记录判定依据
- 确认 normalizeMessages 的 30 条窗口对群缓存生效(照私聊)

### W4 群卡数据聚合(纯数据,零 UI)
- GroupChatDigest struct(放 GroupChatService.swift 内):
```
struct GroupChatDigest: Equatable {
    let lastSeq: Int; let lastTs: Double?
    let preview: String        // "夏以昼:文本…"|"夏以昼:[图片]"|"夏以昼:[语音]"|"小墨:…"|系统行截断
    let typingIds: [String]
}
static func buildDigest(messages:[ChatMessage], typingIds:[String]) -> GroupChatDigest
```
- preview 规则(照 findings §2 渲染口径):kind=image_* →"[图片]";voice →"[语音]";content 截 20 字;role=system 用 content 原文截 20 字;user 行前缀"小墨:"(AppBranding.userName);assistant 行前缀"meta.speaker 对应角色名:"(角色名映射=五人组 id→显示名,映射表硬编码于本文件,与 web 群一致)
- messages 为空时 preview=""、lastSeq=0

### W5 工程注册
- 新文件 GroupChatService.swift 纳入 ios/DreamLanding.xcodeproj/project.pbxproj(fileRef+group+Sources build phase;S1 先例=手工三处,勿动其他段)
- 目标只编译 iOS target,勿新增 target

### W6 构建自测
- xcodebuild 全量构建 0 error(命令模板见 findings_群聊.md §6;先从 progress.md 检索 S1-S14 实际 scheme/destination 命令照抄)
- 静态自检清单(逐条核对并在回写中勾选):
  - [ ] 私聊路径 grep:ChatRoomView/ChatView 私聊调用点零改动(git diff 确认)
  - [ ] speaker 解码:合成样例 JSON {"role":"assistant","kind":"content","content":"hi","meta":{"speaker":"夏以昼"}} 经 ChatMessage 解码 speaker=="夏以昼"
  - [ ] 旧缓存兼容:无 meta.speaker 的 JSON 解码不炸(speaker==nil)
  - [ ] 群缓存:构造 5 条群消息(含 speaker/voice/image)经 save/load(charId:"group")回环不丢行
  - [ ] typing 契约:GET /chat/api/group/typing 实探一次(只读允许),响应形状记录进 findings(⚠勿依赖 poll 的 typing 字段)
  - [ ] buildDigest:给定样例消息数组,preview/lastSeq 断言正确(写 swift 脚本或 playground 级自测均可,测试完删除)

## 4. 回写与收尾
- 完成后:progress_群聊.md 追加"S15 完成记录"(W1-W6 逐项勾选+构建输出摘要+探到的 typing 响应样例);新发现/坑追加进 findings_群聊.md
- 产出 S15 完成声明写入 progress;**不要 git commit**(总控审计后统一提交)
- 清理:临时脚本/日志不入库;repo 内不留杂物

## 5. 交付物清单
- 改:ios/DreamLanding/Services/ChatService.swift(meta.speaker+speakerId)
- 新:ios/DreamLanding/Services/GroupChatService.swift(GroupChatService+GroupChatDigest+GroupChatTypingResponse)
- 可能改:ios/DreamLanding/Services/CacheStore.swift(仅当 isVisibleInChat 误滤群行)
- 改:ios/DreamLanding.xcodeproj/project.pbxproj(注册新文件)
- 回写:progress_群聊.md/findings_群聊.md
