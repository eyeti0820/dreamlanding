# S9 执行完成报告（DSH headless）

日期：2026-12-28
任务书：`docs/tasks/S9_TASK.md`
执行范围：仅修改 2 个文件——`ios/DreamLanding/Models/DreamTheme.swift`、`ios/DreamLanding/Views/StoryView.swift`
红线遵守：未 `git add` / 未 `git commit`；未动 dark 分支、`server/`、`docs/`、pbxproj、`Info.plist`；未增删仓库文件（`_dsh_work/` 已 gitignore）。

## 1. 改动摘要（9 处：4 色值 + 5 排版）

### 改动 A：`ios/DreamLanding/Models/DreamTheme.swift`（仅 light 分支）

| 编号 | 位置 | 旧值 | 新值 | 新行号 |
|---|---|---|---|---|
| A1 | `paperBackground` light | `UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC` | `UIColor(red: 0.980, green: 0.973, blue: 0.961, alpha: 1.0) // #FAF8F5 微暖白底(黄度b*3.7→1.7)` | L8 |
| A2 | `cardBackground` light | `UIColor(red: 0.992, green: 0.988, blue: 0.976, alpha: 1.0) // #FDFCF9` | `UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 纯白卡` | L14 |
| A3 | `bentoBg` light | `UIColor(red: 0.984, green: 0.973, blue: 0.949, alpha: 0.96)` | `UIColor(red: 0.988, green: 0.980, blue: 0.961, alpha: 0.96)`（保留 alpha 0.96） | L131 |
| A4 | `CrayonPaperFill.paperTone` light | `Color(red: 0.984, green: 0.976, blue: 0.957) // #FAF7F1 温润素描纸底`（实际 HEAD 值，见遗留 1） | `Color(red: 0.988, green: 0.984, blue: 0.973) // #FCFBF8 纸纹同步调白(保留纸感)` | L239 |

附带：L4 注释按任务许可同步改为 `// 微暖白护眼底色 (Light) + 深墨暖灰护眼底色 (Dark)`（原“暖杏米白”）。
未动：`softSurface`、`shadowAmbient`/`shadowContact`、`starGold`/`sageGreen`/`terracotta`、`pillDark*`、所有 dark 侧色值。

### 改动 B：`ios/DreamLanding/Views/StoryView.swift`（仅间距数值）

| 编号 | 位置 | 旧值 | 新值 | 新行号 |
|---|---|---|---|---|
| B1 | `lineSpacing` 三档 | case 0 `8` / 默认 `9` / case 2 `11` | case 0 `10` / 默认 `11` / case 2 `13` | L1476 / L1478 / L1477 |
| B2 | 正文段间距 | `VStack(alignment: .leading, spacing: lineSpacing + 6)` | `VStack(alignment: .leading, spacing: lineSpacing + 10)` | L1639 |
| B3 | 正文页左右边距 | `.padding(.horizontal, 22)` | `.padding(.horizontal, 28)` | L1574 |
| B4 | 章头离顶 | `.padding(.top, 14)` | `.padding(.top, 24)` | L1575 |
| B5 | 章头分隔线上下距 | `.padding(.vertical, 20)` | `.padding(.vertical, 24)` | L1566 |

未动：`fontSize`(16/18/21) 与 `fontStep` 档位、`.padding(.bottom, 44)`、“本章完”上距 34、章节标题 24pt/副文 13pt。可选失败态 padding（L1556-1557）未改（保持严格 9 处）。

## 2. 验证输出

### 2.1 clean build

环境说明：Xcode 27.3 (27C47)。任务书中的 `-disable-sandbox` 不是 xcodebuild 选项（直接传会 exit 64 `invalid option '-disable-sandbox'`）；按本仓库既有 S1-S7 记录（`progress.md`/findings）改为 Swift 编译参数 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'`，并使用 `-derivedDataPath /tmp/dl_dd_s9`（DSH 沙箱下默认 DerivedData 不可写）。

实际命令（`ios/` 项目，全新 derivedData）：

```bash
rm -rf /tmp/dl_dd_s9
xcodebuild -project ios/DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s9 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```

结果：
- exit code = 0
- 尾行：`** BUILD SUCCEEDED **`
- error = 0
- warning：既有基线 9 条（每架构 9 条；双架构日志共 36 行含复述行）未新增：`PickupCodeParser` 3、`ShiftOCRParser` 3、`SignalCollector` 2、`SettingsView` 1；两个改动文件 0 warning。
- 完整日志：`_dsh_work/build_s9.log`（已 gitignore）

### 2.2 grep 落地自证（范围 `ios/DreamLanding/`，`--include='*.swift'`）

旧值（任务书四项 + A4 实际旧值 0.957）均 0 hits：

```text
0.965, green: 0.953 => 0
0.992, green: 0.988 => 0
0.984, green: 0.973, blue: 0.949 => 0
0.984, green: 0.976, blue: 0.949 => 0
0.984, green: 0.976, blue: 0.957 => 0   # HEAD A4 实际旧值，一并清零
```

新值命中：

```text
ios/DreamLanding/Models/DreamTheme.swift:8:   : UIColor(red: 0.980, green: 0.973, blue: 0.961, alpha: 1.0) // #FAF8F5 微暖白底(黄度b*3.7→1.7)
ios/DreamLanding/Models/DreamTheme.swift:14:  : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 纯白卡
ios/DreamLanding/Models/DreamTheme.swift:131: : UIColor(red: 0.988, green: 0.980, blue: 0.961, alpha: 0.96)
ios/DreamLanding/Models/DreamTheme.swift:239: : Color(red: 0.988, green: 0.984, blue: 0.973) // #FCFBF8 纸纹同步调白(保留纸感)
```

注释 `#FAF8F5` / `#FFFFFF` / `#FCFBF8` 各命中 1 处（同上 L8/L14/L239）。

### 2.3 git diff --stat / status

```text
 ios/DreamLanding/Models/DreamTheme.swift | 10 +++++-----
 ios/DreamLanding/Views/StoryView.swift   | 14 +++++++-------
 2 files changed, 12 insertions(+), 12 deletions(-)
```

`git diff --name-status`：

```text
M	ios/DreamLanding/Models/DreamTheme.swift
M	ios/DreamLanding/Views/StoryView.swift
```

`git status --porcelain`：

```text
 M ios/DreamLanding/Models/DreamTheme.swift
 M ios/DreamLanding/Views/StoryView.swift
?? docs/tasks/S9_TASK.md
```

说明：`?? docs/tasks/S9_TASK.md` 为派单前已存在的未跟踪任务书（开始时即存在），本次未新增任何未跟踪仓库文件；`_dsh_work/` 被 `.gitignore:51` 忽略（`git check-ignore -v _dsh_work/s9_done.md` → `.gitignore:51:_dsh_work/`）。

### 2.4 排版走查 + dark 字节级一致

- 9 处改动逐条新值/新行号见第 1 节表格；`git diff -U1` 逐行核对无其它改动。
- dark 分支前后 byte 级一致（脚本提取每条 `traits.userInterfaceStyle == .dark` 分支及其下一行，与备份逐行比较）：
  - `DreamTheme.swift`：dark 分支 22/22，`byte-identical=True`
  - `StoryView.swift`：dark 分支 6/6，`byte-identical=True`
- 未触碰的保留面已核对仍在原行：`softSurface`(L17)、`shadowAmbient`(L36)、`shadowContact`(L42)、`pillDarkBg`(L116)、`pillDarkFg`(L122)、`starGold`/`sageGreen`/`terracotta`(L134-136)。

## 3. 备份清单（改前备份，`_dsh_work/backup/`）

| 备份文件 | 源文件 | 大小 | SHA-256（与改前源一致） |
|---|---|---|---|
| `_dsh_work/backup/DreamTheme.swift` | `ios/DreamLanding/Models/DreamTheme.swift` | 19747 B | `8dc2f91b10fa6b938fd3602ea11f4dd69ba4661f3aed223d335b2c2459eac069` |
| `_dsh_work/backup/StoryView.swift` | `ios/DreamLanding/Views/StoryView.swift` | 68999 B | `86271c59a6d0f67eeaef4dd17f3322df596769482f3e20d7f13ccf52f6ed8d82` |

改后 SHA-256：`DreamTheme.swift` = `0cb036d226a36da1b9c51c44fb6b08e33e24fdd3d9d55063af94529becf24030`；`StoryView.swift` = `905fa76c396b228cc9ed7a4a89e8ca32886d92cffb22e9e33b66021034d6028a`。
（注：`_dsh_work/backup_pre/` 为环境预置的改前副本，与上述备份逐字节一致。）

## 4. 遗留问题 / 备注

1. **A4 旧值任务书笔误**：任务书写的旧值是 `blue: 0.949`，HEAD 实际 L239 为 `blue: 0.957`（`// #FAF7F1 温润素描纸底`）。本次按实际文件将 `0.957` 替换为新值；任务书要求 grep 的 `0.984, green: 0.976, blue: 0.949` 改前改后均为 0 hits，实际旧值 `0.957` 也已清零。建议派单方在 docs 注记该笔误。
2. **build 参数适配**：Xcode 27.3 的 xcodebuild 不接受 `-disable-sandbox` 作为自身选项；沿用仓库既有做法以 `OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox'` 传给 Swift 编译器，并加 `-derivedDataPath /tmp/dl_dd_s9` 规避 DSH 沙箱下 DerivedData 不可写。建议后续任务书模板同步写法。
3. **可选失败态 padding 未改**：L1556-1557（`.horizontal 24` / `.top 32`）按任务书“非必需”保留原值，以严格保持 9 处改动；如需与正文页一致可后续另调。
4. **L4 注释同步更新**：按任务书“保留注释原样或同步改文字均可”，将“暖杏米白”改为“微暖白”，因此 `DreamTheme.swift` diff 含 1 行注释改动（4 色值 + 1 注释共 5 行，逻辑仍为 4 处色值；StoryView B1 三行共 7 行，逻辑 5 处排版）。
5. **未做运行/真机截图验证**：本环境为 headless 纯静态改动 + 构建验证，视觉验收待主人真机复验。
