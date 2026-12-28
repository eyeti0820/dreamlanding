# S7 任务书:卡片视觉精修(去 ink 边框 + 双层立体影,全 App 统一)

日期:2026-12-28 | 派单:梅菲斯特(代主人) | 执行:DSH headless
性质:纯视觉切片,主人已拍板"方案甲(保守)";真机验收待主人晚上进行

## 背景与决策
- 主人反馈:全 App 卡片的灰色细边框(实际=inkBorder 描边)有 AI 感,想换苹果风高级感
- 已评估结论:磨玻璃卡片在主页"透无可透"(卡片背后是纯色平底),全套玻璃化会丢马卡龙彩铅人格;最优解=**去边框+借 StoryView 已落地的双层立体影**
- 底色 `DreamTheme.paperBackground`(#F6F3EC 暖杏米白护眼底色)主人拍板**保留不动**

## 改动规格(唯一目标文件:ios/DreamLanding/Models/DreamTheme.swift)

### 1. SketchCardModifier 去描边
- 删除 `.overlay(RoundedRectangle.strokeBorder(inkBorder))` 效果,使所有 `sketchCard()`/`bentoCard(color:)` 调用处**零改动**统一变为无边框
- strokeColor/strokeWidth 参数处理:调用方有传 border 参数的需兼容(参数保留但不再画描边,或清理参数,以最小侵入为准,报告里说明取舍)
- 保留:CrayonPaperFill 彩铅纸纹、PencilHatch 铅笔排线纹理、马卡龙填充色、cornerRadius 24、continuous 圆角

### 2. 阴影换双层立体影(配方=StoryView.swift 私有 StoryPalette 25-45 行,直接抄色值勿 import)
- 在 DreamTheme 新增两个动态色定义:
  - `shadowAmbient`: light = UIColor(red: 0.29, green: 0.22, blue: 0.16, alpha: 0.12)(暖棕 12%);dark = UIColor(white: 0, alpha: 0.30)
  - `shadowContact`: light = UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 0.06)(暖棕 6%);dark = UIColor(white: 0, alpha: 0.24)
  - (与 StoryPalette.shadowAmbient/shadowContact 数值全等;若读 StoryView 源码发现数值与本任务书不符,以源码为准并在报告注明)
- SketchCardModifier 应用:
  - `.shadow(color: DreamTheme.shadowAmbient, radius: 18, x: 0, y: 10)`
  - `.shadow(color: DreamTheme.shadowContact, radius: 3, x: 0, y: 1.5)`
- 删除旧单影 `.shadow(color: Color.black.opacity(0.035), radius: 8, x: 0, y: 3)`
- 阴影挂载位置注意:shadow 要作用于最终 clipShape 后的整体(参考 StoryGlassCardModifier 挂法),确保纸纹/排线在 clip 内、影在外

## 范围与红线(违反任一=FAIL)
- ✅ 允许改:仅 `ios/DreamLanding/Models/DreamTheme.swift`(SketchCardModifier + 新增阴影色;bento 色板/inkBorder 色定义本身保留,小控件还在用)
- ⛔ 红线 1:不动 `paperBackground` 底色(主人拍板保留护眼米白)
- ⛔ 红线 2:不动 StoryView.swift 的 StoryPalette/StoryGlass 体系(已验收页面,只抄配方不改它)
- ⛔ 红线 3:不改业务逻辑/服务端;`git diff -- server/` 必须为空;无任何网络请求新增
- ⛔ 红线 4:不动 `ios/` 下 `*.bak_*` 备份;不新增文件;不改 pbxproj/entitlements/Info.plist
- ⛔ 红线 5:手写 `.stroke(DreamTheme.inkBorder)` 的小控件(SketchIconBadge 徽章/notice 提示条/头像圈/小胶囊等)**本次不改**;在报告里列出这些调用点清单(文件:行号),留主人晚上真机后裁决是否也要跟进
- 调用方(HomeView/WeatherView/TodosView/SettingsView/PeriodsView/MomentsView/ChatView/MeetView 等)的 `sketchCard`/`bentoCard` 调用处一律不改动——这正是本方案的美妙之处

## 验收标准
1. `xcodebuild clean build`(derivedDataPath 用新的 /tmp/dl_dd_s7)= BUILD SUCCEEDED,0 error,0 新增 warning(既有基线 warning 数量不增)
2. 静态确认:grep 全仓 `bentoCard(`/`sketchCard(` 调用清单,确认调用处 0 改动;grep 确认 SketchCardModifier 已无 strokeBorder/ink 描边、含双 shadow
3. 独立子 agent 只读审计(全新 session,未参与实现):对照本任务书逐条核红线(1-5)+ 视觉参数逐值核对(色值/radius/x/y 与 StoryPalette 全等)+ 确认无行为/逻辑变化;结论 PASS(with minors 可接受,Blocker/Major 必须 FAIL)
4. 本环境无模拟器:运行时视觉效果(双层影实际观感)诚实声明"待主人真机验收",不做虚假声明
5. 无模拟器运行时不实弹任何 POST

## 三件套(执行完回写)
1. 本任务书:docs/tasks/S7_TASK.md(保持原位,task_plan.md 会有索引行)
2. progress.md:新增 S7 段(做了什么/怎么验证/诚实边界)
3. task_plan.md:追加 `### S7:` 段(格式照抄前几片,含 Status)

## 收尾要求
- 清理自己的过程噪音:/tmp 下自建探针脚本/日志(S7 用完即删或归 docs),工作区不残留调试文件
- **不要 git commit**(HEAD 保持,主人验收后由梅菲斯特统一收尾 commit)
- 完成后写 docs/tasks/S7_DONE.md 摘要(改动行数/验证结果/审计结论/小控件清单),然后正常退出
