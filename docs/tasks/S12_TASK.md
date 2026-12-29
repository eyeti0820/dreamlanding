# S12 任务书：主页彩卡「同色系纸边 rim」+ 朋友圈 meBadge 锚定修复（DSH 执行版）

日期: 2026-12-29 | 派单: 梅菲斯特(代主人) | 执行: DSH headless
性质: 两项小切片（主人 1229 拍板）。
- ① 主页彩色卡片加「同色系纸边 rim」——主人选方案 A
- ② 朋友圈封面右下角 meBadge 不显示回归——按主人给的修法改 `.overlay(alignment:.bottomTrailing)`

## 0. 背景（主人原话摘要）

- 彩卡: 「主页面的彩色卡片去掉了细铅笔边框后，好像感觉边界和底色区分不太明显，还有优化空间吗？要好看、没有AI感、要高级」
  → 主人拍板 **A 方案**: **border 换成卡色自身加深 6–8%（cardColor×black 0.06–0.08）1pt 内沿 + 顶部 1pt 白 0.3 高光；像纸张切边而非画线，成本最低**。
  → 范围红线: **只改主页（HomeView）彩色卡片**，其他页面显示都没问题 → 一律不动。
- 朋友圈: 真机回归——「朋友圈封面图片右下角"小墨"两个字和头像不见了」。
  主人提示: 「第一嫌疑是 iOS 26/27 对 `ZStack + frame(maxHeight:.infinity) + clipped()` 这种取巧写法的差异。修法很轻：把 meBadge 改成封面的 `.overlay(alignment:.bottomTrailing)`，不靠 maxHeight 撑尺寸，设计零改动。」

## 1. 仓库基线（派单时已核实）

- HEAD=492e158（S11 彩卡阴影加深），`git status --porcelain` 应为空。
- 目标文件 3 个:
  - `ios/DreamLanding/Models/DreamTheme.swift`（SketchCardModifier L362 起；bentoCard 扩展 L393 附近）
  - `ios/DreamLanding/Views/HomeView.swift`（10 处 `.bentoCard(` 调用）
  - `ios/DreamLanding/Views/MomentsView.swift`（coverHeader L386-420；meBadge 定义在其上）
- 其余文件一律不碰。

## 2. 改动 A：主页彩卡「同色系纸边 rim」

### A1. DreamTheme.swift — SketchCardModifier 加 `paperRim` 参数（默认 false）

现 body 链: content → `.background(Group{...})` → `.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))` → `.shadow(shadowAmbient, 18/10)` → `.shadow(shadowContact, 3/1.5)`

- 结构体属性加 `var paperRim: Bool = false`。
- 在 `.clipShape(...)` 之后、`.shadow(...)` 之前插入（仅 `paperRim == true` 时绘制）:

```swift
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
```

要点（必须遵守）:
- 必须用 `strokeBorder`（内沿绘制），不许 `stroke`（会画到边界外）。
- 1pt / black 0.07 / white 0.30 是主人定值，不许改数。
- `paperRim == false` 的调用方视觉必须零变化（默认值 false）。
- 不改任何已有 shadow 数值、不改 CrayonPaperFill / PencilHatchTexture。

### A2. bentoCard 增加 rim 入口

`func bentoCard(color: ... cornerRadius: ... border: ...)` 签名尾部加 `rim: Bool = false`，内部直传 `SketchCardModifier(..., paperRim: rim)`。
→ 其他页面默认 false，零变化。

### A3. HomeView.swift — 10 处 bentoCard 调用全部加 `rim: true`

先 `grep -n 'bentoCard' ios/DreamLanding/Views/HomeView.swift` 自证 10 处（约 L208/378/443/478/511/540/619/787/921/1112，以 grep 为准），逐处把调用尾部改成 `, rim: true)`。
⚠️ 只改 HomeView。其他 View 文件一个字符都不许动。

## 3. 改动 B：朋友圈 meBadge → coverHeader 的 `.overlay(alignment: .bottomTrailing)`

### B1. 现状（MomentsView.swift L386-420）

```
coverHeader = ZStack {
    coverImage.frame(maxWidth:.infinity).frame(height:300).clipped()
    LinearGradient(...)
    topBar.frame(maxWidth:.infinity, maxHeight:.infinity, alignment: .top)
    meBadge.frame(maxWidth:.infinity, maxHeight:.infinity, alignment: .bottomTrailing)
        .padding(.trailing, 16).padding(.bottom, 12)
}
.frame(height: 300).clipped()
.background(WeChatPalette.coverFallback.ignoresSafeArea(edges: .top))
```

### B2. 改法（主人指定修法）

- 从 ZStack 里**删除 meBadge 那 3 行**（frame.maxWidth/maxHeight + padding 两行）。
- 在 `.clipped()` 之后、`.background(...)` 之前加:

```swift
        .overlay(alignment: .bottomTrailing) {
            meBadge
                .padding(.trailing, 16)
                .padding(.bottom, 12)
        }
```

- meBadge 本体（HStack 内「小墨」竖排字 + MomentAvatar 64 白环）**逐字节不动**。
- 除以上外 MomentsView.swift 其他零改动。

## 4. 验证（全部要过，写进报告）

1. `git diff --stat` 只有 3 个目标文件。
2. grep 自证: HomeView 里 `rim: true` == 10 处；其他 View 文件 `rim: true` == 0。
3. clean build 成功（新 derivedDataPath，避免脏缓存）——在 `ios/` 下:

```
xcodebuild -project DreamLanding.xcodeproj -scheme DreamLanding -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dl_dd_s12 \
  CODE_SIGNING_ALLOWED=NO OTHER_SWIFT_FLAGS='$(inherited) -disable-sandbox' clean build
```
→ BUILD SUCCEEDED、0 error；既有 9 条 warning 不新增。

4. 报告两处改动的最终代码片段 + 新行号。

## 5. 红线

- **不 git add / 不 git commit**（梅菲斯特统一提交）。
- 改前把 3 个文件备份到 `_dsh_work/backup/`（文件名带 `s12_` 前缀）。
- 不碰 server/、docs/、pbxproj、Info.plist、其他 View。
- dark 色值、其他页面调用、meBadge 内部一律不动。
- build 挂了先修自己的改动；仍失败则停下报告，不要乱改别的。

## 6. 交付

- 报告写到 `_dsh_work/s12_done.md`：改动摘要（file:line）、验证命令与输出、遗留事项。
- 最终回复给摘要。
