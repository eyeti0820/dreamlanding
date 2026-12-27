# S2 任务书:故事书架+阅读器(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-27 深夜。
> 你是本切片执行工程师。仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ 9e83dd3)

## 0. 背景(先读)
- 仓库根三件套 task_plan.md / findings.md / progress.md:执行前**必读 findings.md**(侦察事实)与 task_plan.md(全景)
- S1 已完成并 commit:朋友圈页+GaiaRoute 四页骨架已上线。**本切片=把 GaiaNavigation.swift 里 stories 占位页换成真·故事书架**(微信读书风格:书架→目录→阅读)
- 基址/鉴权:**照抄 ios/DreamLanding/Services/MomentsService.swift 的模式**(同域同 token,别自己发明)

## 1. 后端事实(已侦察,勿改后端)
家园 server=FastAPI(另一仓库,**只读参考,严禁改动**):
- 代码:/Users/potato/土小豆/系统代码/GA家园系统/server/app/routers/stories.py
- 前端参考(web 版 UI):/Users/potato/土小豆/系统代码/GA家园系统/web/stories.html|stories.js|stories.css

端点(全在 /api 前缀下):
1. `GET /api/stories` → 书列表 JSON 数组,每本:
   - `id, title(书名), cast(角色slug数组), style(风格dict), enabled, chapter_count(总章数), chapter_by_chars, last_chapter_at(最近更新), created_at`
2. `GET /api/stories/{sid}` → 书详情,同上字段 + **`chapters` 目录数组**(按 idx 排序),每章:
   - `id, idx, kind('chapter'|'master_note'), author_slug, title, summary, consumed, created_at, chars(字数)`
   - ⚠️ **`kind=='master_note'` 是主人纸条(生成层素材),App 目录必须过滤,只显示 kind=='chapter'**
   - ⚠️ chapters 数组**不含正文字段**(只有字数 chars)
3. `GET /api/stories/{sid}/chapters/{cid}` → 单章对象,**含 `content` 全文字段**
- **后端无阅读进度 API**(红线:后端零改动)→ 阅读进度存本地 UserDefaults(建议键 `dl_story_progress`: {sid: {cid, 恢复位置}},至少记住每本书最后读到的章节,能跳回)

## 2. 范围(全原生 SwiftUI)
- 新建 `ios/DreamLanding/Services/StoryService.swift`:API 层(基址/鉴权/错误处理照抄 MomentsService 模式;静默降级不弹窗)
- 新建 `ios/DreamLanding/Views/StoryView.swift`(或拆多文件):
  - **书架**:微信读书风。书无封面图字段→用程序化封面(书名首字/渐变色,色相可由书名 hash 派生,卡片带书名/章节数/最近更新相对时间);书架网格 2-3 列自适应
  - **目录页**:章节列表(标题+字数+作者角色名),只列 kind=='chapter'
  - **阅读器**:章节全文排版(舒适字号/行距,适配深色模式),底部或工具栏:上一章/下一章;退出时记进度,重进该书直接跳回上次章节
- 改 `GaiaNavigation.swift`:stories 路由从占位页接到真页
- pbxproj 手动注册新文件(照 S1 做法;**勿跑 gen_pbxproj.py**,它已落后)

## 3. 验收清单
- [ ] 书架列出云端全部书(书名/章节数/最近更新)
- [ ] 点书→目录(只有正文章节)
- [ ] 点章→全文阅读,可切换上/下章
- [ ] 进度记忆:退出重进,跳回上次阅读章节
- [ ] 空态/加载失败降级(占位+重试,无 alert 弹窗)
- [ ] 编译零新增警告
- [ ] 只读后端(只用 GET,不碰写端点)

## 4. 完成后必须做
1. 编译自检:`cd ios && xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -destination 'generic/platform=iOS Simulator' build -derivedDataPath /tmp/dl_dd_s2 OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`(S1 的沙箱坑,findings 有记录)
2. 只读探针验证(拉真实 API 看解码)
3. 派**独立子 agent 审计**(对照本验收清单,clean 复验)
4. 执行摘要+文件清单+遗留问题 append 到仓库根 progress.md;task_plan.md 的 S2 状态改 done(或 blocked+原因)
5. **勿 git commit**(上游统一提交)

## 5. 工具提示(dsh-xcode 插件)
- 参数名是 workspaceDir(不是 cwd)=/Users/potato/土小豆/系统代码/DreamLanding
- Xcode 已开着本工程;diagnostics 传工作区相对路径(如 DreamLanding/Views/StoryView.swift)
