# S12 完成报告：主页彩卡「同色系纸边 rim」+ 朋友圈 meBadge 锚定修复

- 日期: 2026-12-29
- 基线: HEAD=492e158（S11 彩卡阴影加深）；派单时 `git status --porcelain` 仅见未跟踪的 `docs/tasks/S12_TASK.md`
- 执行: DSH headless
- 结论: 两项改动完成，验证全部通过；未 `git add` / 未 `git commit`

## 1. 备份

改前已备份 3 个目标文件到 `_dsh_work/backup/`（`s12_` 前缀）：

- `_dsh_work/backup/s12_DreamTheme.swift`
- `_dsh_work/backup/s12_HomeView.swift`
- `_dsh_work/backup/s12_MomentsView.swift`

## 2. 改动摘要（file:line）

### A. 主页彩卡「同色系纸边 rim」

1. `ios/DreamLanding/Models/DreamTheme.swift:366` — `SketchCardModifier` 新增属性 `var paperRim: Bool = false`。
2. `ios/DreamLanding/Models/DreamTheme.swift:383-398` — 在 `.clipShape(...)` 之后、`.shadow(...)` 之前插入 `.overlay { if paperRim { ... } }`：
   - 内沿 `strokeBorder(Color.black.opacity(0.07), lineWidth: 1)`
   - 顶部高光 `strokeBorder(LinearGradient(white 0.30 → white 0.0, top → bottom), lineWidth: 1)`
   - 仅使用 `strokeBorder`（未用 `stroke`），数值 1pt / black 0.07 / white 0.30 未改。
3. `ios/DreamLanding/Models/DreamTheme.swift:410-412` — `bentoCard(color:cornerRadius:border:)` 签名尾部新增 `rim: Bool = false`，内部直传 `SketchCardModifier(..., paperRim: rim)`。其他页面默认 `false`，视觉零变化。
4. `ios/DreamLanding/Views/HomeView.swift` — 10 处 `bentoCard` 调用全部加 `rim: true`：
   - L208 `.bentoCard(color: DreamTheme.bentoButter, cornerRadius: 18, rim: true)`
   - L378 `.bentoCard(color: DreamTheme.bentoBlue, cornerRadius: 26, rim: true)`
   - L443 `.bentoCard(color: DreamTheme.bentoLilac, cornerRadius: 24, rim: true)`
   - L478 `.bentoCard(color: DreamTheme.bentoOrange, cornerRadius: 24, rim: true)`
   - L511 `.bentoCard(color: DreamTheme.bentoSeaSalt, cornerRadius: 24, rim: true)`
   - L540 `.bentoCard(color: DreamTheme.bentoPink, cornerRadius: 24, rim: true)`
   - L619 `.bentoCard(color: DreamTheme.bentoLatte, cornerRadius: 22, rim: true)`
   - L787 `.bentoCard(color: DreamTheme.bentoMint, cornerRadius: 24, rim: true)`
   - L921 `.bentoCard(color: DreamTheme.bentoButter, cornerRadius: 24, rim: true)`
   - L1112 `.bentoCard(color: DreamTheme.noteCardGreen, cornerRadius: 22, rim: true)`

最终代码片段（DreamTheme.swift L362-412）:

```swift
struct SketchCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 22
    var fillColor: Color = DreamTheme.cardBackground
    var hasPencilHatch: Bool = false
    var paperRim: Bool = false

    func body(content: Content) -> some View {
        content
            .background(
                Group {
                    if hasPencilHatch {
                        CrayonPaperFill(baseColor: fillColor, seedOffset: 7)
                    } else {
                        ZStack {
                            fillColor
                            PencilHatchTexture(lineColor: DreamTheme.pencilBorder, opacity: 0.14, seedOffset: 3)
                        }
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                if paperRim {
                    ZStack {
                        // 同色系纸边: 卡色自身加深 ~7%（黑色 7% 叠在卡色上 = cardColor×black 0.07）1pt 内沿
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.black.opacity(0.07), lineWidth: 1)
                        // 顶部 1pt 白 0.3 高光：上缘亮、向下渐隐
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(
                                LinearGradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.0)],
                                               startPoint: .top, endPoint: .bottom),
                                lineWidth: 1
                            )
                    }
                }
            }
            .shadow(color: DreamTheme.shadowAmbient, radius: 18, x: 0, y: 10)
            .shadow(color: DreamTheme.shadowContact, radius: 3, x: 0, y: 1.5)
    }
}

extension View {
    func sketchCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(SketchCardModifier(cornerRadius: cornerRadius))
    }

    // border 参数保留仅为兼容既有调用签名;卡片已统一去描边,不再参与绘制
    func bentoCard(color: Color, cornerRadius: CGFloat = 24, border: Color = DreamTheme.inkBorder, rim: Bool = false) -> some View {
        modifier(SketchCardModifier(cornerRadius: cornerRadius, fillColor: color, hasPencilHatch: true, paperRim: rim))
    }
}
```

### B. 朋友圈 meBadge → `coverHeader` 的 `.overlay(alignment: .bottomTrailing)`

`ios/DreamLanding/Views/MomentsView.swift:386-412`（coverHeader）：

- 从 `ZStack` 内删除原 `meBadge.frame(maxWidth:.infinity, maxHeight:.infinity, alignment:.bottomTrailing)` + 两条 `.padding` 及多余空行。
- 在 `.clipped()` 之后、`.background(...)` 之前新增 `.overlay(alignment: .bottomTrailing) { meBadge.padding(.trailing, 16).padding(.bottom, 12) }`。
- meBadge 本体（L479-502：「小墨」竖排字 + MomentAvatar 64 白环）逐字节未动（改前/改后定义块 SHA-256 均为 `55b8c5ce83068614e10e191817752ad73c36a8a87a479e51e74053ef13e43b12`）。

最终代码片段（MomentsView.swift L386-412）:

```swift
    private var coverHeader: some View {
        ZStack {
            coverImage
                .frame(maxWidth: .infinity)
                .frame(height: 300)
                .clipped()

            LinearGradient(
                colors: [Color.black.opacity(0.32), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 120)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            topBar
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .frame(height: 300)
        .clipped()
        .overlay(alignment: .bottomTrailing) {
            meBadge
                .padding(.trailing, 16)
                .padding(.bottom, 12)
        }
        .background(WeChatPalette.coverFallback.ignoresSafeArea(edges: .top))
    }
```

## 3. 验证命令与输出

### 3.1 `git diff --stat`

```
 ios/DreamLanding/Models/DreamTheme.swift | 21 +++++++++++++++++++--
 ios/DreamLanding/Views/HomeView.swift    | 20 ++++++++++----------
 ios/DreamLanding/Views/MomentsView.swift |  8 ++++----
 3 files changed, 33 insertions(+), 16 deletions(-)
```

`git diff --name-only` 仅 3 个目标文件，未触碰 server/、docs/、pbxproj、Info.plist、其他 View。
`git status --porcelain`:

```
 M ios/DreamLanding/Models/DreamTheme.swift
 M ios/DreamLanding/Views/HomeView.swift
 M ios/DreamLanding/Views/MomentsView.swift
?? docs/tasks/S12_TASK.md
```

### 3.2 grep 自证

```
$ grep -rc 'rim: true' ios/DreamLanding/Views | grep -v ':0$'
ios/DreamLanding/Views/HomeView.swift:10

$ grep -rn 'rim: true' ios/DreamLanding/Views --include='*.swift' | grep -v 'HomeView.swift' | wc -l
       0
```

- HomeView `rim: true` == 10 处 ✅
- 其他 View 文件 `rim: true` == 0 ✅

### 3.3 clean build

在 `ios/` 下执行任务书指定命令：

```
xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s12 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```

结果（完整日志 `/tmp/dl_s12_build.log`）:

```
** CLEAN SUCCEEDED **
** BUILD SUCCEEDED **
EXIT=0
```

- error: 0
- warning: 9 条既有 warning（按唯一 file:line 去重），均为既有文件（PickupCodeParser / ShiftOCRParser / SignalCollector / SettingsView），**未新增**；3 个改动文件中 warning/error 均为 0。
  - PickupCodeParser.swift:3, :58:25, :58:42
  - ShiftOCRParser.swift:3, :164:25, :164:42
  - SignalCollector.swift:547, :775
  - SettingsView.swift:866

## 4. 红线确认

- 未 `git add` / 未 `git commit`（交梅菲斯特统一提交）。
- 改前已备份 3 个文件到 `_dsh_work/backup/`（`s12_` 前缀）。
- 只改 3 个目标文件；未碰 server/、docs/、pbxproj、Info.plist、其他 View。
- dark 色值、其他页面调用、meBadge 内部均未改动。

## 5. 遗留事项

- 本次验证为静态 diff + clean build；尚未在真机/模拟器做视觉验收。建议主人真机（尤其 iOS 26/27）确认：
  1. 首页 10 张彩卡 rim 的边界与顶部高光观感；
  2. 朋友圈封面右下角 meBadge（「小墨」+ 头像）已恢复显示。
- 构建 derivedData 产物位于 `/tmp/dl_dd_s12`，日志位于 `/tmp/dl_s12_build.log`。
