# S3P1 任务书:故事书 UI 精修(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-28。
> 仓库:/Users/potato/土小豆/系统代码/DreamLanding(git=main @ e946ff0)

## 1. 背景与目标
S2 故事书架已上线(主人真机验收过),但 UI 观感主人不满意,两处要改:
1. **书架主页面:书面配色扎眼** → 换成**奶油莫兰迪 或 奶油马卡龙**色系(低饱和暖调:奶油底 + 灰粉/灰蓝/灰绿/燕麦/驼色点缀;五本书区分靠色相近邻变化,不靠高饱和撞色)
2. **书目录页:带边框卡片"AI 感"重** → 改成**无边框 + 立体柔和阴影 + 苹果风磨玻璃**卡片(SwiftUI `.ultraThinMaterial`/`Material` + 多层 soft shadow,圆角连续大曲率;去掉显式描边线)

## 2. 执行要求
- **调用新装的 impeccable 前端 skill** 指导配色与层次(主人指定;若 skill 需要特定调用方式,按其文档来)
- 目标文件:`ios/DreamLanding/Views/StoryView.swift`(S2 产物,~1415 行);如配色需抽公共色板,可在文件内建 `enum StoryPalette`
- **纯 UI 改动**:不得动 StoryService.swift / 数据逻辑 / API 调用 / pbxproj(不新增文件就无需注册;新增文件则手动注册)
- **深浅色模式都要好看**(配色用 dynamic Color 或分模式定义)
- 书架每本书的"封面色"要能区分但和谐(莫兰迪近邻色);进度徽标/最近更新标签等次级元素融入新色系
- 阅读器内页(正文排版)本轮不动,除非配色冲突需要顺带微调背景色

## 3. 纪律红线(沿用)
- xcodebuild 编译命令同前例:`-derivedDataPath /tmp/dl_dd_s3p1 ... build`,新改动 **0 error 0 warning**(既有 warning 不新增)
- 勿 git commit(上游统一)
- 完成后:独立子 agent 审计(纯 UI,重点=深色模式/对比度可读性/无逻辑回归)→ 执行摘要+遗留 append progress.md → task_plan.md 记 S3P1 → 本任务书归档 docs/tasks/

## 4. 视觉基准
- 参考气质:iOS 系统级 app(Apple Books / 提醒事项)的轻盈感:磨玻璃、无边框、柔和阴影、奶油暖调
- 避免纯白纯黑硬对撞;避免高饱和;避免粗边框;阴影要"大而柔"(radius 大、opacity 低)
