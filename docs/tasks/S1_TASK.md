# S1 任务书:导航骨架 + 朋友圈原生页(DreamLanding iOS App)

> 派单:GA梅菲斯特 → DSH(headless)。日期:2026-12-27。
> 你是本切片执行工程师。仓库:/Users/potato/土小豆/系统代码/DreamLanding

## 0. 背景(先读)
- 仓库根有三件套 task_plan.md / findings.md / progress.md:执行前**必读 findings.md**(侦察事实)与 task_plan.md(全景)
- DreamLanding=已上线 SwiftUI App:ContentView 三 tab(home/parcels/settings)+侧边抽屉(左下角菜单);HomeView 用 HomeRoute 枚举+navigationDestination 路由;SignalCollector.swift 里有服务层写法与基址(homeFeedBaseURL)参考
- **后端零改动红线**:不改 /Users/potato/土小豆/系统代码/GA家园系统/ 下任何文件;朋友圈功能后端已全部就绪(基址 https://macbook-pro.tailbcb960.ts.net,tailscale 网络内无鉴权)

## 1. 本切片目标
### A. 导航骨架
1. SettingsView 加「家园」入口卡组:朋友圈/我们的故事/聊天/见面 4 张卡(后三个暂为占位页,注明"S2/S3/S4 切片实现")
2. 左下角侧边抽屉(ContentView 现有)加同样 4 个切换项
3. 路由仿现有 HomeRoute 模式建 GaiaRoute(或等价方案),navigationDestination 挂接

### B. 朋友圈页(核心)
- **纯仿微信朋友圈**,视觉参考家园网页端:读 /Users/potato/土小豆/系统代码/GA家园系统/web/ 下 moments/朋友圈相关 html/css,照它的布局与样式用 SwiftUI 复刻
- feed 列表:头像/昵称/文字/图片九宫格(1图大图、2-3图三等分、4+张九宫格)/相对时间/点赞数/评论数
- 交互:发帖(纯文字,弹输入)、点赞/取消赞、评论列表+发评论、下拉刷新、滚动到底分页(before_id 游标)
- 图片点开全屏查看(简版可缩放)

### C. 数据层
- 新建 Services/MomentsService.swift;API 字段**以 /Users/potato/土小豆/系统代码/GA家园系统/Server/app/routers/moments.py 实现为准,别猜**(读它的 Pydantic 模型/SQL)
- 端点:GET/POST /api/posts、POST /api/posts/{id}/comments、POST|DELETE /api/posts/{id}/likes
- 图片 URL=基址+返回的相对路径拼接;网络异常静默降级显示占位

## 2. 技术约束
- SwiftUI + async/await;新文件:Views/MomentsView.swift、Services/MomentsService.swift、路由文件等,放 ios/DreamLanding/{Views,Services}/
- 严禁动:ios/**/*bak_* 备份、GA家园系统/ 任何文件、DreamConfigStore 既有逻辑
- 遵循工程现有代码风格(看 HomeView/SignalCollector 再动手)
- 无 force unwrap 滥用;网络不在主线程

## 3. 验收标准(逐条自检,写进 progress.md)
- [ ] `xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build` 成功
- [ ] 设置页 4 入口卡+抽屉 4 项;朋友圈页可进入渲染
- [ ] 发帖/点赞/评论/分页/下拉刷新逻辑正确(实测真机由主人验收)
- [ ] 列表数据模型字段与 moments.py 一致

## 4. 完成后必须做
1. xcodebuild 编译自检(命令见上)
2. 执行摘要+文件清单+遗留问题 append 到仓库根 progress.md
3. task_plan.md 的 S1 Status 改 done(或 blocked+原因)
4. **勿 git commit**(由主人/上游统一提交)

## 5. 工具提示(dsh-xcode 插件)
- 参数名是 workspaceDir(不是 cwd)=/Users/potato/土小豆/系统代码/DreamLanding
- Xcode 已开着本工程;diagnostics 传工作区相对路径(如 DreamLanding/Views/MomentsView.swift)
