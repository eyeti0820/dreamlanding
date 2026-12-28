# S9 任务书：视觉调色（方案 A 白卡浮微暖纸底）+ 故事阅读排版放宽（DreamLanding iOS）

日期:2026-12-28 | 派单:梅菲斯特(代主人) | 执行:DSH headless
性质:纯视觉微调切片。来源:主人真机验收 S8 全过后两条反馈——①主页面底色偏黄 ②故事正文页满屏文字显挤。
(本文件=派单原稿存档;完成后状态见 `S9_DONE.md`)

## 0. 背景与主人拍板(2026-12-28)
- 主人拍板**方案 A「白卡浮微暖纸底」**:页面底色降黄(微暖白,黄度 b* 3.7→1.7)、白卡片升纯白、卡片内彩铅纸纹底同步调白、bentoBg 胶囊微调。**dark 侧全部不动**(dark 本来靠亮度分层,无黄感问题)。
- 排版:故事阅读器正文页**边距与行间距调大**,缓解"满屏文字挤";**字号档位(16/18/21)不动**。
- 暖感保留面:softSurface 二层容器、暖棕双层影、马卡龙跳色全部不动。

## 1. 仓库事实(派单时已核实)
- **只改 2 个文件**:`ios/DreamLanding/Models/DreamTheme.swift`(约 458 行)与 `ios/DreamLanding/Views/StoryView.swift`(约 1764 行)。
- HEAD=S8 commit `bbb4678`;执行前 `git status --porcelain` 应为空。
- 勿碰:`server/` 全目录、`Info.plist`、pbxproj、entitlements、其余一切 Swift 文件、`docs/`、`_dsh_work/`。
- 行号供定位参考,可能因上下文偏移,**以内容锚定(旧色值字符串唯一)**。

## 2. 改动 A:DreamTheme.swift 四处色值(只动 light 分支;dark 分支逐字节不动)

A1 `paperBackground`(约 L5-8) light 侧:
- 旧:`UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC`(注释原文含"暖杏米白护眼底色"字样,保留注释原样或同步改文字均可,色值为准)
- 新:`UIColor(red: 0.980, green: 0.973, blue: 0.961, alpha: 1.0) // #FAF8F5 微暖白底(黄度b*3.7→1.7)`

A2 `cardBackground`(约 L11-14) light 侧:
- 旧:`UIColor(red: 0.992, green: 0.988, blue: 0.976, alpha: 1.0) // #FDFCF9`
- 新:`UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 纯白卡`

A3 `bentoBg`(约 L128-131) light 侧(**保留 alpha 0.96**):
- 旧:`UIColor(red: 0.984, green: 0.973, blue: 0.949, alpha: 0.96)`
- 新:`UIColor(red: 0.988, green: 0.980, blue: 0.961, alpha: 0.96)`

A4 纸纹 Canvas `paperTone`(约 L237-239) light 侧:
- 旧:`Color(red: 0.984, green: 0.976, blue: 0.949) // #FAF7F1 温润素描纸底`
- 新:`Color(red: 0.988, green: 0.984, blue: 0.973) // #FCFBF8 纸纹同步调白(保留纸感)`

**不动**:`softSurface`、双层影参数(`shadowAmbient`/`shadowContact`)、跳色(`starGold`/`sageGreen`/`terracotta`)、`pillDark*`、一切 dark 侧色值。

## 3. 改动 B:StoryView.swift 阅读排版放宽(5 处)

B1 `lineSpacing`(约 L1474-1480,三档):`8 → 10`、`9 → 11`、`11 → 13`(case 0/默认/case 2)
B2 段间距(约 L1639):`spacing: lineSpacing + 6` → `spacing: lineSpacing + 10`
B3 正文页左右边距(约 L1574):`.padding(.horizontal, 22)` → `.padding(.horizontal, 28)`
B4 章头离顶(约 L1575):`.padding(.top, 14)` → `.padding(.top, 24)`
B5 章头分隔线(约 L1566):`.padding(.vertical, 20)` → `.padding(.vertical, 24)`

**不动**:`fontSize`(16/18/21)与 `fontStep` 档位、`.padding(.bottom, 44)`、"本章完"上距 34、章节标题 24pt/副文 13pt、失败态 padding(L1556-1557 属 loadFailed 分支,可顺手同调 horizontal 24→28/top 32→36,非必需)。

## 4. 验证(全部要过)
1. **clean build**(DreamLanding scheme,generic iOS Simulator destination,`-disable-sandbox`,`CODE_SIGNING_ALLOWED=NO`)→ `BUILD SUCCEEDED`,0 error,warning 不超既有基线 9 条(PickupCodeParser 3/ShiftOCRParser 3/SignalCollector 2/SettingsView 1)。
2. **grep 落地自证**:旧值在 `ios/DreamLanding/` 下清零——`0.965, green: 0.953`、`0.992, green: 0.988`、`0.984, green: 0.973, blue: 0.949`、`0.984, green: 0.976, blue: 0.949` 均 0 hits;新值各自命中(含 `#FAF8F5`/`#FFFFFF` 注释)。
3. `git diff --stat` 仅 2 文件;`git status --porcelain` 无新增未跟踪文件(_dsh_work 已 gitignore)。
4. 排版走查:9 处改动(4 色+5 排版)逐条列新值+新行号;dark 分支前后 byte 级一致(可 diff 前后 dark 行)。

## 5. 红线(违反即失败)
- 不 git commit / 不 git add;改前备份 2 文件到 `_dsh_work/backup/`。
- 不动 dark 分支;不动 `server/`、`docs/`、pbxproj、Info.plist;不增删 Swift 文件。
- 不新增任何颜色符号/不改任何布局结构,仅色值与间距数值替换。

## 6. 交付
- 报告写 `_dsh_work/s9_done.md`:改动摘要(9 处新旧值表)+验证输出(build 尾行+grep 结果+diff stat)+排版走查表+备份清单+遗留问题。
- 派单方随后:亲自抽查 → 独立子 agent 只读审计 → 回写 docs(S9_DONE+CHECKLIST 注记)→ 清理 → 统一 commit → 主人真机复验。
