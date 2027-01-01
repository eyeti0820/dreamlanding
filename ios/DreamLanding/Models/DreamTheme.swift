import SwiftUI

enum DreamTheme {
    // 微暖白护眼底色 (Light) + 深墨暖灰护眼底色 (Dark)
    static let paperBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.105, blue: 0.10, alpha: 1.0) // #1C1B19
            : UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC 米白底(S10回原,主页除外)
    })

    static let homePaperBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.105, blue: 0.10, alpha: 1.0) // dark=与paperBackground一致(暗色零变化)
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 主页画廊白墙(S10)
    })

    static let creamSurface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.155, blue: 0.145, alpha: 1.0) // dark=与cardBackground一致(暗色零变化)
            : UIColor(red: 0.965, green: 0.953, blue: 0.925, alpha: 1.0) // #F6F3EC 主页贴底chip/按钮米白(S10)
    })

    static let cardBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.155, blue: 0.145, alpha: 1.0) // #292725
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0) // #FFFFFF 纯白卡
    })

    static let softSurface = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.22, green: 0.21, blue: 0.195, alpha: 1.0)
            : UIColor(red: 0.925, green: 0.906, blue: 0.867, alpha: 1.0) // #ECE7DD
    })

    static let pencilBorder = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.34, green: 0.32, blue: 0.29, alpha: 1.0)
            : UIColor(red: 0.80, green: 0.76, blue: 0.70, alpha: 1.0) // #CCC2B3
    })

    static let inkBorder = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.92, green: 0.90, blue: 0.86, alpha: 0.22)
            : UIColor(red: 0.16, green: 0.145, blue: 0.13, alpha: 0.16)
    })

    // 卡片双层立体影(配方与 StoryView.StoryPalette 逐值一致,直接抄色值不 import;
    // S11: ambient light α 0.12→0.16 加深,主人真机反馈主页彩卡浮起感不足,dark/其余值不动)
    static let shadowAmbient = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0, alpha: 0.30)
            : UIColor(red: 0.29, green: 0.22, blue: 0.16, alpha: 0.16)
    })

    static let shadowContact = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 0, alpha: 0.24)
            : UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 0.06)
    })

    static let inkPrimary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.94, green: 0.92, blue: 0.88, alpha: 1.0)
            : UIColor(red: 0.145, green: 0.133, blue: 0.122, alpha: 1.0) // #25221F
    })

    static let inkSecondary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.70, green: 0.67, blue: 0.62, alpha: 1.0)
            : UIColor(red: 0.45, green: 0.42, blue: 0.38, alpha: 1.0) // #736B61
    })

    // Bento 跳色卡片色板（清透浅蜡笔色系，与 App 图标/小组件统一）
    static let bentoBlue = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.30, blue: 0.44, alpha: 1.0)
            : UIColor(red: 0.77, green: 0.85, blue: 0.96, alpha: 1.0) // 浅晴空蜡笔蓝
    })

    static let bentoOrange = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.44, green: 0.31, blue: 0.21, alpha: 1.0)
            : UIColor(red: 0.96, green: 0.83, blue: 0.70, alpha: 1.0) // 浅暖杏蜜桃
    })

    static let bentoLilac = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.36, green: 0.28, blue: 0.44, alpha: 1.0)
            : UIColor(red: 0.86, green: 0.80, blue: 0.95, alpha: 1.0) // 浅薰衣草紫
    })

    static let bentoButter = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.40, green: 0.36, blue: 0.22, alpha: 1.0)
            : UIColor(red: 0.98, green: 0.91, blue: 0.70, alpha: 1.0) // 浅奶油黄
    })

    static let bentoPink = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.44, green: 0.27, blue: 0.32, alpha: 1.0)
            : UIColor(red: 0.97, green: 0.82, blue: 0.86, alpha: 1.0) // 柔和樱花粉（生理期专属色）
    })

    static let bentoMint = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.23, green: 0.35, blue: 0.30, alpha: 1.0)
            : UIColor(red: 0.80, green: 0.92, blue: 0.86, alpha: 1.0) // 柔和鼠尾草薄荷绿（健康与运动专属色）
    })

    static let bentoLatte = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.36, green: 0.30, blue: 0.26, alpha: 1.0)
            : UIColor(red: 0.886, green: 0.812, blue: 0.753, alpha: 1.0) // #E2CFC0 温润奶咖色（排班专属色）
    })

    static let bentoInkText = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.96, green: 0.94, blue: 0.90, alpha: 1.0)
            : UIColor(red: 0.14, green: 0.125, blue: 0.115, alpha: 1.0)
    })

    static let bentoSeaSalt = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.25, green: 0.29, blue: 0.31, alpha: 1.0)
            : UIColor(red: 0.808, green: 0.847, blue: 0.863, alpha: 1.0) // #CED8DC 雾感青灰（小待办专属色）
    })

    static let bentoCreamLilac = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.27, green: 0.25, blue: 0.33, alpha: 1.0)
            : UIColor(red: 0.902, green: 0.878, blue: 0.941, alpha: 1.0) // #E6E0F0 奶油浅紫（日历详情组卡专属色）
    })

    static let calendarFestivalRed = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.878, green: 0.396, blue: 0.361, alpha: 1.0) // #E0655C 深棕拿铁底提亮中国红（周末列头/节假日数字）
            : UIColor(red: 0.694, green: 0.137, blue: 0.110, alpha: 1.0) // #B1231C 中国红（周末列头/节假日数字）
    })

    static let calendarWeekdayBrown = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.788, green: 0.722, blue: 0.659, alpha: 1.0) // #C9B8A8 暖浅褐（深色拿铁底上可读）
            : UIColor(red: 0.290, green: 0.204, blue: 0.165, alpha: 1.0) // #4A342A 深褐（拿铁底 #E2CFC0 适配）
    })

    // 深墨黑胶囊按钮
    static let pillDarkBg = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.94, green: 0.91, blue: 0.86, alpha: 1.0)
            : UIColor(red: 0.133, green: 0.122, blue: 0.114, alpha: 1.0) // #221F1D
    })

    static let pillDarkFg = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.133, green: 0.122, blue: 0.114, alpha: 1.0)
            : UIColor(red: 0.988, green: 0.980, blue: 0.961, alpha: 1.0)
    })

    static let bentoBg = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.15, blue: 0.14, alpha: 0.94)
            : UIColor(red: 0.988, green: 0.980, blue: 0.961, alpha: 0.96)
    })

    static let starGold = Color(red: 0.776, green: 0.620, blue: 0.455) // #C69E74
    static let sageGreen = Color(red: 0.486, green: 0.604, blue: 0.510) // #7C9A82
    static let terracotta = Color(red: 0.784, green: 0.490, blue: 0.416) // #C87D6A
}

private struct SeededRNG {
    private var state: UInt64
    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
    mutating func nextUnit() -> CGFloat {
        CGFloat((next() >> 16) & 0xFFFF) / 65535.0
    }
    mutating func range(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        lo + (hi - lo) * nextUnit()
    }
}

private extension UIColor {
    func adjustedBrightness(saturationFactor: CGFloat, brightnessFactor: CGFloat) -> UIColor {
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        var a: CGFloat = 0
        guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
        return UIColor(
            hue: h,
            saturation: min(1.0, max(0.0, s * saturationFactor)),
            brightness: min(1.0, max(0.0, b * brightnessFactor)),
            alpha: a
        )
    }
}

struct PencilHatchTexture: View {
    var lineColor: Color = .white
    var opacity: Double = 0.44
    var seedOffset: UInt64 = 1

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 0, h > 0 else { return }

            let sizeSeed = UInt64(max(1, Int(w * 17 + h * 41))) ^ (seedOffset &* 0x517CC1B727220A95)
            var rng = SeededRNG(seed: sizeSeed)

            let bandCount = max(4, Int(h / 28))
            for _ in 0..<bandCount {
                let startX = rng.range(-10, w * 0.42)
                let bandWidth = rng.range(w * 0.35, w * 0.85)
                let baseY = rng.range(4, max(8, h - 4))
                let slope = rng.range(-0.10, 0.05)
                let bristles = Int(rng.range(4, 7))
                let bandThickness = rng.range(8, 16)

                for b in 0..<bristles {
                    let yOff = (CGFloat(b) / CGFloat(max(1, bristles - 1)) - 0.5) * bandThickness + rng.range(-1.4, 1.4)
                    let segs = Int(rng.range(6, 10))
                    let segW = bandWidth / CGFloat(segs)
                    for s in 0..<segs {
                        if rng.nextUnit() < 0.35 { continue }
                        let x0 = startX + CGFloat(s) * segW + rng.range(-2, 2)
                        let x1 = x0 + segW * rng.range(0.65, 1.1)
                        let y0 = baseY + yOff + (x0 - startX) * slope + rng.range(-1.0, 1.0)
                        let y1 = baseY + yOff + (x1 - startX) * slope + rng.range(-1.0, 1.0)
                        var p = Path()
                        p.move(to: CGPoint(x: x0, y: y0))
                        p.addLine(to: CGPoint(x: x1, y: y1))
                        context.stroke(
                            p,
                            with: .color(lineColor.opacity(opacity * Double(rng.range(0.28, 0.72)))),
                            style: StrokeStyle(lineWidth: rng.range(1.0, 2.0), lineCap: .butt)
                        )
                    }
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// 彩色蜡笔画在米白素描纸上的真实肌理（底层白纸 + 多层深浅同色系蜡笔干扫 + 纸纹留白 + 蜡屑颗粒）
struct CrayonPaperFill: View {
    var baseColor: Color
    var seedOffset: UInt64 = 7
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 0, h > 0 else { return }

            let uiBase = UIColor(baseColor)
            let richTone = Color(uiBase.adjustedBrightness(saturationFactor: 1.12, brightnessFactor: 0.95))
            let deepTone = Color(uiBase.adjustedBrightness(saturationFactor: 1.18, brightnessFactor: 0.88))
            let softTone = Color(uiBase.adjustedBrightness(saturationFactor: 0.72, brightnessFactor: 1.03))
            let paperTone = colorScheme == .dark
                ? Color(red: 0.16, green: 0.155, blue: 0.145)
                : Color(red: 0.988, green: 0.984, blue: 0.973) // #FCFBF8 纸纹同步调白(保留纸感)

            let sizeSeed = UInt64(max(1, Int(w * 23 + h * 53))) ^ (seedOffset &* 0x9E3779B97F4A7C15)
            var rng = SeededRNG(seed: sizeSeed)

            // 0. 温润素描纸底色（先铺纸，再用浅色蜡笔往纸上画）
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(paperTone))

            // 1. 柔和连续蜡笔底扫：顺着略微斜向的手绘方向轻盈叠涂，透气留纸
            let washCount = max(12, Int(h / 10))
            for i in 0..<washCount {
                let progress = CGFloat(i) / CGFloat(max(1, washCount - 1))
                let baseY = progress * h + rng.range(-6, 6)
                let slope = rng.range(-0.075, 0.025)
                let startX = rng.range(-12, w * 0.08)
                let endX = rng.range(w * 0.90, w + 12)
                let midX = (startX + endX) * 0.5
                let midY = baseY + (midX - startX) * slope + rng.range(-4, 4)
                let endY = baseY + (endX - startX) * slope + rng.range(-3, 3)

                var stroke = Path()
                stroke.move(to: CGPoint(x: startX, y: baseY))
                stroke.addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: midX, y: midY))

                let pick = rng.nextUnit()
                let c = pick < 0.40 ? softTone : (pick < 0.84 ? baseColor : richTone)
                context.stroke(
                    stroke,
                    with: .color(c.opacity(Double(rng.range(0.16, 0.30)))),
                    style: StrokeStyle(lineWidth: rng.range(16, 28), lineCap: .round, lineJoin: .round)
                )
            }

            // 2. 连续干蜡笔扫痕（轻柔细密斜向丝线 + 纸齿孔隙）
            let strokeCount = max(48, Int(h * 0.62))
            for _ in 0..<strokeCount {
                let startX = rng.range(-10, w * 0.32)
                let span = rng.range(w * 0.48, w * 1.05)
                let endX = min(w + 10, startX + span)
                let baseY = rng.range(2, max(6, h - 2))
                let slope = rng.range(-0.08, 0.03)
                let midX = (startX + endX) * 0.5
                let ctrlY = baseY + (midX - startX) * slope + rng.range(-3.0, 3.0)
                let endY = baseY + (endX - startX) * slope + rng.range(-2.5, 2.5)

                var p = Path()
                p.move(to: CGPoint(x: startX, y: baseY))
                p.addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: midX, y: ctrlY))

                let pick = rng.nextUnit()
                let c = pick < 0.25 ? richTone : (pick < 0.38 ? deepTone : (pick < 0.78 ? baseColor : softTone))
                context.stroke(
                    p,
                    with: .color(c.opacity(Double(rng.range(0.12, 0.28)))),
                    style: StrokeStyle(lineWidth: rng.range(1.4, 3.6), lineCap: .round)
                )
            }

            // 3. 往复斜向轻压蜡笔叠笔
            let scribbleCount = max(8, Int((w * h) / 2800))
            for _ in 0..<scribbleCount {
                var cx = rng.range(w * 0.06, w * 0.94)
                var cy = rng.range(h * 0.10, h * 0.90)
                let tilt = rng.range(-0.35, -0.06)
                let zigs = Int(rng.range(4, 7))
                var scribble = Path()
                scribble.move(to: CGPoint(x: cx, y: cy))
                for idx in 0..<zigs {
                    let sign: CGFloat = (idx % 2 == 0) ? 1 : -1
                    let len = rng.range(24, 58)
                    let ang = tilt + rng.range(-0.12, 0.12)
                    let nx = cx + cos(ang) * len * sign
                    let ny = cy + sin(ang) * len * sign
                    let mx = (cx + nx) * 0.5 + rng.range(-3, 3)
                    let my = (cy + ny) * 0.5 + rng.range(-3, 3)
                    scribble.addQuadCurve(to: CGPoint(x: nx, y: ny), control: CGPoint(x: mx, y: my))
                    cx = nx + rng.range(-5, 5)
                    cy = ny + rng.range(1, 5)
                }
                let c = rng.nextUnit() < 0.65 ? richTone : deepTone
                context.stroke(
                    scribble,
                    with: .color(c.opacity(Double(rng.range(0.06, 0.15)))),
                    style: StrokeStyle(lineWidth: rng.range(3.0, 5.5), lineCap: .round, lineJoin: .round)
                )
            }

            // 4. 素描纸纹理凸起留白微粒 + 蜡笔碎屑颗粒
            let toothCount = max(260, Int((w * h) / 26))
            for _ in 0..<toothCount {
                let gx = rng.range(0, w)
                let gy = rng.range(0, h)
                let isPaperTooth = rng.nextUnit() < 0.54
                let gw = isPaperTooth ? rng.range(0.8, 2.2) : rng.range(0.9, 2.5)
                let gh = isPaperTooth ? rng.range(0.6, 1.5) : rng.range(0.7, 1.8)
                let rot = rng.range(-0.28, 0.18)
                var dot = Path(CGRect(x: -gw * 0.5, y: -gh * 0.5, width: gw, height: gh))
                dot = dot.applying(CGAffineTransform(rotationAngle: rot).translatedBy(x: gx, y: gy))
                if isPaperTooth {
                    context.fill(dot, with: .color(paperTone.opacity(Double(rng.range(0.32, 0.68)))))
                } else {
                    let c = rng.nextUnit() < 0.5 ? deepTone : richTone
                    context.fill(dot, with: .color(c.opacity(Double(rng.range(0.07, 0.20)))))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// 仅首页浅色模式使用：彩铅画在卡内，亮边和短投影表现玻璃厚度。
private struct HomeCardModifier: ViewModifier {
    let color: Color
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if colorScheme == .dark {
            content.bentoCard(color: color, cornerRadius: cornerRadius, rim: true)
        } else {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let edge = Color(UIColor(color).adjustedBrightness(saturationFactor: 1.55, brightnessFactor: 0.78))
            content
                .background {
                    // 笔触间留出同色底，避免纸白与页面连成一片。
                    ZStack {
                        Color.white
                        color.opacity(0.80)
                        CrayonPaperFill(baseColor: color)
                            .saturation(1.22)
                            .opacity(0.70)
                        LinearGradient(
                            colors: [.white.opacity(0.36), .clear, color.opacity(0.22)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                        shape.strokeBorder(edge.opacity(0.24), lineWidth: 3.5)
                            .blur(radius: 3)
                    }
                }
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(colors: [edge.opacity(0.36), edge.opacity(0.56)],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: 0.65
                    )
                    .allowsHitTesting(false)
                    shape.inset(by: 0.75).strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.96), .white.opacity(0.48),
                                     .white.opacity(0.08), .white.opacity(0.56)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.25
                    )
                    .allowsHitTesting(false)
                }
                .shadow(color: Color(red: 0.10, green: 0.16, blue: 0.26).opacity(0.09), radius: 4, y: 3)
                .shadow(color: edge.opacity(0.13), radius: 0.8, y: 1)
        }
    }
}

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
    func homeCard(color: Color, cornerRadius: CGFloat = 24) -> some View {
        modifier(HomeCardModifier(color: color, cornerRadius: cornerRadius))
    }

    func sketchCard(cornerRadius: CGFloat = 22) -> some View {
        modifier(SketchCardModifier(cornerRadius: cornerRadius))
    }

    // border 参数保留仅为兼容既有调用签名;卡片已统一去描边,不再参与绘制
    func bentoCard(color: Color, cornerRadius: CGFloat = 24, border: Color = DreamTheme.inkBorder, rim: Bool = false) -> some View {
        modifier(SketchCardModifier(cornerRadius: cornerRadius, fillColor: color, hasPencilHatch: true, paperRim: rim))
    }
}

/// 浅纸色手绘铅笔圆框徽章（替代黑底圆图标）
struct SketchIconBadge: View {
    let systemName: String
    var size: CGFloat = 34
    var tintColor: Color = Color.white.opacity(0.86)
    var iconColor: Color = DreamTheme.inkPrimary

    var body: some View {
        ZStack {
            // 底部淡淡的铅笔错位阴影圈
            Circle()
                .fill(DreamTheme.inkPrimary.opacity(0.08))
                .offset(x: 1.2, y: 1.6)

            // 浅色纸面圆底 + 微弱涂抹高光
            Circle()
                .fill(tintColor)

            // 手绘细铅笔外圈 + 轻微二次描边
            Circle()
                .stroke(DreamTheme.inkPrimary.opacity(0.55), lineWidth: 1.25)
            Circle()
                .stroke(DreamTheme.inkPrimary.opacity(0.22), lineWidth: 0.9)
                .scaleEffect(0.96)
                .offset(x: 0.5, y: 0.4)

            Image(systemName: systemName)
                .font(.system(size: size * 0.44, weight: .medium))
                .foregroundStyle(iconColor)
        }
        .frame(width: size, height: size)
    }
}


// MARK: - 轮值角色 chibi 资源 (chibi_<key>_<state>.png 位于 Animations/)

extension DreamTheme {
    /// note 小纸条卡片用的淡绿纸面
    static let noteCardGreen = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.14, green: 0.21, blue: 0.155, alpha: 1.0)
            : UIColor(red: 0.855, green: 0.930, blue: 0.820, alpha: 1.0)
    })

    /// duty_name（中文显示名）→ chibi 资源 key
    static func dutyChibiKey(from name: String?) -> String {
        switch name ?? "" {
        case "黎深": return "lishen"
        case "祁煜": return "qiyu"
        case "沈星回": return "shenxinghui"
        case "秦彻": return "qinche"
        case "夏以昼": return "xiazhou"
        default: return "xiazhou"
        }
    }

    /// chibi_pose → 状态 key
    static func dutyChibiState(fromPose pose: String?) -> String {
        switch pose ?? "waiting" {
        case "parcel_wait", "parcel": return "parcel"
        case "nap", "low_battery", "late_candle": return "nap"
        case "busy", "on_the_way": return "busy"
        case "snack", "cozy_home": return "snack"
        default: return "waiting"
        }
    }

    /// 拼接完整资源名: chibi_<key>_<state>
    static func dutyChibiAssetName(dutyName: String?, pose: String?) -> String {
        "chibi_\(dutyChibiKey(from: dutyName))_\(dutyChibiState(fromPose: pose))"
    }
}
