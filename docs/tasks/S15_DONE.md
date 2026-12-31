# S15 完成报告:群聊服务层(零 UI)

- 日期: 2026-12-31
- 基线: HEAD=1c3e...d1c2(开始前工作区仅有未跟踪的群聊三件套+任务书)
- 执行: DSH headless(PID 20815);独立审计: docs/tasks/S15_AUDIT.md(**8 PASS / 0 FAIL**,独立重跑 BUILD SUCCEEDED)
- 结论: 群聊数据能力全部就绪,零 UI/零后端/私聊零回归,xcodebuild 0 error

## 交付物
1. `ios/DreamLanding/Services/ChatService.swift`(+14/-3):`ChatMessageMeta` 增 `speaker`(decode/encode/ CodingKeys 三处对称,旧缓存缺字段→nil 不崩)+ `speakerId` 计算属性;`perform()` 改 internal 供 GroupChatService 复用
2. `ios/DreamLanding/Services/GroupChatService.swift`(新,139 行):
   - `speakerName(for:)`:五角色 id→显示名(xiazhou→夏以昼等;后端 poll 实测 id 集已核对)
   - `fetchTyping()`:GET /chat/api/group/typing → `[charId]`
   - `pollInitial()/pollIncremental(since:)`:群 poll 封装(初始 full=1 取 200 条)
   - `sendMessage(text:imageSeqs:)` / `uploadImage(data:)`:charId="group" 复用 ChatService
   - `reset()`:GET /chat/api/group/new(挂确认弹窗是 S16 的 UI 职责)
   - `buildDigest(messages:typingIds:unread:)` → `GroupChatDigest`(末条预览/时间/未读,系统行灰文本 20 字截断,媒体行 [图片]/[语音])
   - `GroupChatTypingResponse` Codable
3. `ios/DreamLanding.xcodeproj/project.pbxproj`(+4 行):GroupChatService.swift 注册进主 App target(ID=D5E2A1...000F/0010,plutil OK,Widget target 未动)
4. 文档:群聊三件套(仓库根)+本报告+审计报告

## 关键口径(供 S16/S17)
- 群缓存:复用 `CacheStore.loadChatMessages/saveChatMessages(charId:"group")`,实测 isVisibleInChat 对群行(assistant/voice/image/system)全放行,trim 实测=保留最新 30 条按 seq
- ⚠ **S16 必办**:后端 `/new` 重置行 = `role:"assistant" + meta.system:true`,而 App 现有 `isSystem` 只认 `role/kind=="system"` → 重置确认行不会被识别为系统行,S16 须补 `meta.system` 口径(对齐 web 端判定)
- 群 typing 只认 `/api/group/typing`(poll 的 typing 字段群分支语义≠私聊布尔)
- 详见 `findings_群聊.md`(契约全文)与 `progress_群聊.md`(执行日志)

## 红线自查
- server/ 零改动 ✓(diff 为空)
- Views/ 零改动 ✓(diff 为空)
- 私聊调用点零改动 ✓(ChatView/MeetView diff 为空)
- 写端点(/api/msg /api/upload /new)未实弹 ✓
- 未 git commit ✓(由总控统一提交)
- 临时产物:自测脚本/构建目录/备份均在 /tmp 且已清理;仓库根 s15_*.log 为运行日志(已移出,gitignore 兜底)
