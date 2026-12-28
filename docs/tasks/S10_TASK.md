# S10 任务书：主页底色纯白 + 其他页底回米白 #F6F3EC（DSH 执行版）

## 背景与目标
主人真机验收 S9 后反馈：主页底色仍偏黄（护眼模式加成）。拍板最终方案（主人 1228 晚确认）：
- **主页（HomeView）底色改纯白 #FFFFFF**——满屏彩色蜡笔卡配白墙最清爽
- **其他所有页面底色改回米白 #F6F3EC**（S9 之前的主人认可值）——白卡浮米底层次好
- **主页贴底白元素（「在家」chip、刷新按钮）改米白 #F6F3EC**——纯白底上白填充会隐
- **彩色蜡笔卡、白卡、白胶囊、ChatView、StoryView 全部零改动**
- **dark 模式全局字节级零变化**（新 token 的 dark 分支照抄现值）

## 精确改动（2 文件，共约 15 行）

### A. ios/DreamLanding/Models/DreamTheme.swift

A1. **paperBackground light 改回米白**（现 L8）：
```
: UIColor(red: 0.980, green: 0.973, blue: 0.961, alpha: 1.0) // #FAF8F5 微暖白底(黄度b*3.7→1.7)
```
改为：
```
: UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC 米白底(S10回原,主页除外)
```
（dark 分支 `? UIColor(red: 0.11, green: 0.105, blue: 0.10, alpha: 1.0)` **不动**）

A2. **新增 token homePaperBackground**（插在 paperBackground 定义之后，格式对齐邻近 token）：
```swift
static let homePaperBackground = Color(UIColor { traits in
    traits.userInterfaceStyle == .dark
    ? UIColor(red: 0.11, green: 0.105, blue: 0.10, alpha: 1.0) // dark=与paperBackground一致(暗色零变化)
    : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 主页画廊白墙(S10)
})
```

A3. **新增 token creamSurface**（插在 homePaperBackground 之后）：
```swift
static let creamSurface = Color(UIColor { traits in
    traits.userInterfaceStyle == .dark
    ? UIColor(red: 0.16, green: 0.155, blue: 0.145, alpha: 1.0) // dark=与cardBackground一致(暗色零变化)
    : UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC 主页贴底chip/按钮米白(S10)
})
```

### B. ios/DreamLanding/Views/HomeView.swift

B1. **L90 主页根背景**（唯一一处底色引用）：
```
.background(DreamTheme.paperBackground.ignoresSafeArea())
```
改为：
```
.background(DreamTheme.homePaperBackground.ignoresSafeArea())
```

B2. **「在家」chip 非固定态填充**（现 L149 附近）：
```
.fill(isHomePlaceFixed ? DreamTheme.pillDarkBg : DreamTheme.cardBackground)
```
改为：
```
.fill(isHomePlaceFixed ? DreamTheme.pillDarkBg : DreamTheme.creamSurface)
```
（描边 overlay 不动；固定态 pillDarkBg 不动）

B3. **刷新按钮背景**（现 L189 附近，topHeader 内 Circle）：
```
.background(DreamTheme.cardBackground)
```
改为：
```
.background(DreamTheme.creamSurface)
```
（注意：仅改 topHeader 刷新按钮这一处；Circle 描边不动）

B4. **复核项（只查不改，报告结论）**：HomeView 中 `Color.white.opacity` 的 L230、L1016、L1022 三处上下文——判断各元素是否直接贴主页底（不在任何 bentoCard 彩卡容器内）。若贴底则如实报告视觉风险（不改，等主人定夺）；若在卡内则无需动作。

## 禁改区（红线）
- paperBackground/cardBackground/softSurface/bentoBg/paperTone 的 **dark 分支一律不动**
- HomeView 16 处 `Color.white.opacity(...)` 白胶囊（均在彩卡内）不动
- 其他所有 View（Settings/Weather/Parcels/Todos/Periods/Shifts/ContentView/ChatView/StoryView/GaiaNavigation…）**一行不改**
- server/、Info.plist、pbxproj 零改动

## 验证要求
1. clean build：xcodebuild（参考 S8/S9 构建命令先例，OTHER_SWIFT_FLAGS 传 -disable-sandbox，独立 derivedDataPath），0 error，warning 应=9 条既有基线
2. `git diff --stat`：仅 DreamTheme.swift + HomeView.swift 两个文件
3. diff 自查：dark 分支零字节变化；数值与任务书逐项一致
4. grep：`homePaperBackground`/`creamSurface` 定义+引用各就位；HomeView 无残留 `paperBackground` 直用（L90 已换）

## 交付
- 完成报告写到 `_dsh_work/s10_done.md`：改动清单（文件/行/旧值→新值）、构建结果、diff 摘要、B4 复核结论、异常与偏差如实披露
- 备份原文件到 `_dsh_work/backup/`
