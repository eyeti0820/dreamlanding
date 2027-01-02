import SwiftUI

// MARK: - 见面配色与五角色马卡龙色(深浅成对动态色；系统字体)

private func meetDynamic(light: UInt32, dark: UInt32, lightAlpha: CGFloat = 1, darkAlpha: CGFloat = 1) -> Color {
    Color(UIColor { traits in
        let value = traits.userInterfaceStyle == .dark ? dark : light
        let alpha = traits.userInterfaceStyle == .dark ? darkAlpha : lightAlpha
        return UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    })
}

private func meetDynamic(light: UIColor, dark: UIColor) -> Color {
    Color(UIColor { traits in
        traits.userInterfaceStyle == .dark ? dark : light
    })
}

enum MeetPalette {
    static let canvas = meetDynamic(light: 0xF7F2E8, dark: 0x171512)
    static let inkPrimary = meetDynamic(light: 0x25221F, dark: 0xF0EBE0)
    static let inkSecondary = meetDynamic(light: 0x6A6156, dark: 0xBDB4A8)

    /// 白底磨玻璃气泡/控件的托底色(低透明叠加在系统 Material 上；即使 Material 失效，纯叠加在任意底图上仍保证对比度)
    static let glassFill = meetDynamic(
        light: UIColor(white: 1, alpha: 0.78),
        dark: UIColor(red: 0x1E / 255, green: 0x1B / 255, blue: 0x18 / 255, alpha: 0.84)
    )
    static let glassChromeFill = meetDynamic(
        light: UIColor(white: 1, alpha: 0.82),
        dark: UIColor(red: 0x1E / 255, green: 0x1B / 255, blue: 0x18 / 255, alpha: 0.88)
    )
    static let glassHighlight = meetDynamic(
        light: UIColor(white: 1, alpha: 0.36),
        dark: UIColor(white: 1, alpha: 0.08)
    )
    static let glassSecondaryInk = meetDynamic(light: 0x4A4239, dark: 0xD3CBC0)
    static let narrationInk = meetDynamic(light: 0x35312D, dark: 0xE4DED5)
    static let chipFill = meetDynamic(
        light: UIColor(white: 1, alpha: 0.66),
        dark: UIColor(white: 1, alpha: 0.10)
    )
    static let fieldFill = meetDynamic(
        light: UIColor(white: 1, alpha: 0.68),
        dark: UIColor(red: 0x22 / 255, green: 0x1F / 255, blue: 0x1C / 255, alpha: 0.82)
    )
    static let fieldSheen = meetDynamic(
        light: UIColor(white: 1, alpha: 0.20),
        dark: UIColor(white: 1, alpha: 0.04)
    )
    /// 彩铅底块/贴纸上的高光：浅色可提亮，深色压低避免冲淡浅色墨字对比度
    static let crayonSheen = meetDynamic(
        light: UIColor(white: 1, alpha: 0.26),
        dark: UIColor(white: 1, alpha: 0.06)
    )
    /// 胶囊/芯片上的高光
    static let surfaceSheen = meetDynamic(
        light: UIColor(white: 1, alpha: 0.10),
        dark: UIColor(white: 1, alpha: 0.06)
    )
    static let shadowAmbient = meetDynamic(
        light: UIColor(red: 0.29, green: 0.22, blue: 0.16, alpha: 0.14),
        dark: UIColor(white: 0, alpha: 0.32)
    )
    static let shadowContact = meetDynamic(
        light: UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 0.08),
        dark: UIColor(white: 0, alpha: 0.24)
    )
    static let errorText = meetDynamic(light: 0x8C2F2E, dark: 0xFFC2BC)
    static let errorFill = meetDynamic(light: 0xFBEAE7, dark: 0x3A2020)
    static let toastFill = Color.black.opacity(0.78)
}

/// 单个角色的奶油马卡龙色板：台词底块/名字标签/按钮/头像兜底共享同一色系。
struct MeetCharacterTone {
    let surface: Color
    let surfaceHighlight: Color
    let deep: Color
    let ink: Color
    let accent: Color
    let accentSoft: Color
    let actionFill: Color
    let actionInk: Color
}

enum MeetCast {
    static let userTone = makeTone(
        lightSurface: 0xEADBC7, lightHighlight: 0xF7EEE0, lightDeep: 0xCDB595,
        lightInk: 0x3B2F22, lightAccent: 0x7A5D3A, lightAccentSoft: 0xF0E4D4,
        darkSurface: 0x4A4036, darkHighlight: 0x635648, darkDeep: 0x372F27,
        darkInk: 0xF5EDE1, darkAccent: 0xD8BE9B, darkAccentSoft: 0x3B332B
    )

    /// 五角色代表色(马卡龙低饱和)：夏以昼=橙、沈星回=紫、黎深=蓝、祁煜=粉、秦彻=红。
    static let tones: [String: MeetCharacterTone] = [
        "xiazhou": makeTone(
            lightSurface: 0xF5C79A, lightHighlight: 0xFFE3C4, lightDeep: 0xE0A66C,
            lightInk: 0x4A2E14, lightAccent: 0x8A4B16, lightAccentSoft: 0xF9DCC0,
            darkSurface: 0x6A4526, darkHighlight: 0x7E5833, darkDeep: 0x4F3119,
            darkInk: 0xF8E8D6, darkAccent: 0xF0B878, darkAccentSoft: 0x4E3620
        ),
        "shenxinghui": makeTone(
            lightSurface: 0xD9C6EE, lightHighlight: 0xEDE2F8, lightDeep: 0xBFA5DC,
            lightInk: 0x35264A, lightAccent: 0x5C4380, lightAccentSoft: 0xE8DCF5,
            darkSurface: 0x4E3D66, darkHighlight: 0x6A5685, darkDeep: 0x392C4C,
            darkInk: 0xEFE5F8, darkAccent: 0xD3B7EE, darkAccentSoft: 0x3D2F52
        ),
        "lishen": makeTone(
            lightSurface: 0xBDD5EC, lightHighlight: 0xDDEBF7, lightDeep: 0x98BBDC,
            lightInk: 0x1E3449, lightAccent: 0x2E5A80, lightAccentSoft: 0xD9E8F4,
            darkSurface: 0x2F4A66, darkHighlight: 0x446482, darkDeep: 0x22374D,
            darkInk: 0xE2EEF8, darkAccent: 0xA8CDEB, darkAccentSoft: 0x273D53
        ),
        "qiyu": makeTone(
            lightSurface: 0xF3C4D8, lightHighlight: 0xFBE3EE, lightDeep: 0xE0A2BE,
            lightInk: 0x4A2334, lightAccent: 0x8A3F5C, lightAccentSoft: 0xF9DEE9,
            darkSurface: 0x663A4E, darkHighlight: 0x84506A, darkDeep: 0x4D2838,
            darkInk: 0xF8E4EC, darkAccent: 0xF0B6CF, darkAccentSoft: 0x4E2C3B
        ),
        "qinche": makeTone(
            lightSurface: 0xEEABA6, lightHighlight: 0xF9D2CE, lightDeep: 0xD68680,
            lightInk: 0x4B1B1A, lightAccent: 0x8C2F2E, lightAccentSoft: 0xF6D5D1,
            darkSurface: 0x6E2B2C, darkHighlight: 0x8C3E3F, darkDeep: 0x521D1E,
            darkInk: 0xF9E4E0, darkAccent: 0xF0A7A1, darkAccentSoft: 0x592324
        )
    ]

    static func tone(for charId: String) -> MeetCharacterTone {
        tones[charId] ?? userTone
    }

    private static func makeTone(
        lightSurface: UInt32, lightHighlight: UInt32, lightDeep: UInt32,
        lightInk: UInt32, lightAccent: UInt32, lightAccentSoft: UInt32,
        darkSurface: UInt32, darkHighlight: UInt32, darkDeep: UInt32,
        darkInk: UInt32, darkAccent: UInt32, darkAccentSoft: UInt32
    ) -> MeetCharacterTone {
        MeetCharacterTone(
            surface: meetDynamic(light: lightSurface, dark: darkSurface),
            surfaceHighlight: meetDynamic(light: lightHighlight, dark: darkHighlight),
            deep: meetDynamic(light: lightDeep, dark: darkDeep),
            ink: meetDynamic(light: lightInk, dark: darkInk),
            accent: meetDynamic(light: lightAccent, dark: darkAccent),
            accentSoft: meetDynamic(light: lightAccentSoft, dark: darkAccentSoft),
            actionFill: meetDynamic(light: lightAccent, dark: darkAccent),
            actionInk: meetDynamic(light: 0xFFFFFF, dark: 0x1E1A16)
        )
    }
}

// MARK: - 磨玻璃 / 彩铅底块 / 背景

private struct MeetGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 18
    var fill: Color = MeetPalette.glassFill

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(fill)
                    shape.fill(
                        LinearGradient(
                            colors: [MeetPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: MeetPalette.shadowAmbient, radius: 12, x: 0, y: 6)
            .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
    }
}

private struct MeetGlassChromeModifier<S: Shape>: ViewModifier {
    let shape: S
    var fill: Color = MeetPalette.glassChromeFill

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(fill)
                    shape.fill(
                        LinearGradient(
                            colors: [MeetPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: MeetPalette.shadowAmbient, radius: 8, x: 0, y: 3)
            .shadow(color: MeetPalette.shadowContact, radius: 1.5, x: 0, y: 0.8)
    }
}

private extension View {
    func meetGlass(cornerRadius: CGFloat = 18, fill: Color = MeetPalette.glassFill) -> some View {
        modifier(MeetGlassCardModifier(cornerRadius: cornerRadius, fill: fill))
    }

    func meetGlassChrome<S: Shape>(_ shape: S, fill: Color = MeetPalette.glassChromeFill) -> some View {
        modifier(MeetGlassChromeModifier(shape: shape, fill: fill))
    }
}

/// 主页同款彩铅笔触的轻量版本：不覆盖底色，只在马卡龙底块上叠干扫蜡笔丝线与纸齿，保证文字对比度稳定。
private struct MeetSeededRNG {
    private var state: UInt64
    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
    mutating func unit() -> CGFloat {
        CGFloat((next() >> 16) & 0xFFFF) / 65535.0
    }
    mutating func range(_ lo: CGFloat, _ hi: CGFloat) -> CGFloat {
        lo + (hi - lo) * unit()
    }
}

private struct MeetCrayonSurface: View {
    let tone: MeetCharacterTone
    let seed: UInt64

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            guard w > 0, h > 0 else { return }
            var rng = MeetSeededRNG(
                seed: UInt64(max(1, Int(w * 23 + h * 53))) ^ (seed &* 0x9E3779B97F4A7C15)
            )
            let highlight = tone.surfaceHighlight
            let deep = tone.deep

            // 1. 宽幅彩铅底扫(顺着略斜的手绘方向)
            let washCount = max(4, Int(h / 22))
            for i in 0..<washCount {
                let progress = CGFloat(i) / CGFloat(max(1, washCount - 1))
                let baseY = progress * h + rng.range(-4, 4)
                let slope = rng.range(-0.08, 0.02)
                let startX = rng.range(-10, w * 0.12)
                let endX = rng.range(w * 0.88, w + 10)
                let midX = (startX + endX) * 0.5
                let midY = baseY + (midX - startX) * slope + rng.range(-3, 3)
                let endY = baseY + (endX - startX) * slope + rng.range(-2, 2)

                var stroke = Path()
                stroke.move(to: CGPoint(x: startX, y: baseY))
                stroke.addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: midX, y: midY))

                let pick = rng.unit()
                let color = pick < 0.55 ? highlight : deep
                let alpha = pick < 0.55 ? rng.range(0.16, 0.30) : rng.range(0.05, 0.10)
                context.stroke(
                    stroke,
                    with: .color(color.opacity(Double(alpha))),
                    style: StrokeStyle(lineWidth: rng.range(8, 15), lineCap: .round, lineJoin: .round)
                )
            }

            // 2. 细密干扫丝线
            let dryCount = max(12, Int(h * 0.25))
            for _ in 0..<dryCount {
                let startX = rng.range(-8, w * 0.32)
                let span = rng.range(w * 0.45, w * 1.0)
                let endX = min(w + 8, startX + span)
                let baseY = rng.range(1, max(5, h - 1))
                let slope = rng.range(-0.08, 0.03)
                let midX = (startX + endX) * 0.5
                let ctrlY = baseY + (midX - startX) * slope + rng.range(-2.5, 2.5)
                let endY = baseY + (endX - startX) * slope + rng.range(-2, 2)

                var p = Path()
                p.move(to: CGPoint(x: startX, y: baseY))
                p.addQuadCurve(to: CGPoint(x: endX, y: endY), control: CGPoint(x: midX, y: ctrlY))

                let isDeep = rng.unit() < 0.58
                let color = isDeep ? deep : highlight
                let alpha = isDeep ? rng.range(0.07, 0.15) : rng.range(0.14, 0.26)
                context.stroke(
                    p,
                    with: .color(color.opacity(Double(alpha))),
                    style: StrokeStyle(lineWidth: rng.range(1.0, 2.2), lineCap: .round)
                )
            }

            // 3. 往复斜向轻压叠笔
            let scribbleCount = max(2, Int(h / 45))
            for _ in 0..<scribbleCount {
                var cx = rng.range(w * 0.08, w * 0.92)
                var cy = rng.range(h * 0.12, h * 0.88)
                let tilt = rng.range(-0.35, -0.06)
                let zigs = Int(rng.range(4, 7))
                var scribble = Path()
                scribble.move(to: CGPoint(x: cx, y: cy))
                for idx in 0..<zigs {
                    let sign: CGFloat = idx % 2 == 0 ? 1 : -1
                    let length = rng.range(16, 36)
                    let angle = tilt + rng.range(-0.12, 0.12)
                    let nx = cx + cos(angle) * length * sign
                    let ny = cy + sin(angle) * length * sign
                    let mx = (cx + nx) * 0.5 + rng.range(-2, 2)
                    let my = (cy + ny) * 0.5 + rng.range(-2, 2)
                    scribble.addQuadCurve(to: CGPoint(x: nx, y: ny), control: CGPoint(x: mx, y: my))
                    cx = nx + rng.range(-4, 4)
                    cy = ny + rng.range(1, 4)
                }
                context.stroke(
                    scribble,
                    with: .color(deep.opacity(Double(rng.range(0.04, 0.09)))),
                    style: StrokeStyle(lineWidth: rng.range(2.0, 3.4), lineCap: .round, lineJoin: .round)
                )
            }

            // 4. 纸齿留白微粒 + 蜡屑颗粒
            let toothCount = min(170, max(34, Int(w * h / 300)))
            for _ in 0..<toothCount {
                let gx = rng.range(0, w)
                let gy = rng.range(0, h)
                let isHighlight = rng.unit() < 0.55
                let gw = rng.range(0.8, 2.0)
                let gh = rng.range(0.6, 1.4)
                let dot = Path(CGRect(x: gx - gw * 0.5, y: gy - gh * 0.5, width: gw, height: gh))
                let color = isHighlight ? highlight : deep
                let alpha = isHighlight ? rng.range(0.22, 0.40) : rng.range(0.05, 0.12)
                context.fill(dot, with: .color(color.opacity(Double(alpha))))
            }
        }
        .background(tone.surface)
        .allowsHitTesting(false)
    }
}

private struct MeetCrayonBubble<Content: View>: View {
    let tone: MeetCharacterTone
    let seed: UInt64
    let cornerRadius: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .background {
                ZStack {
                    MeetCrayonSurface(tone: tone, seed: seed)
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [MeetPalette.crayonSheen, Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: MeetPalette.shadowAmbient, radius: 10, x: 0, y: 4)
            .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
    }
}

struct MeetCanvasBackground: View {
    let tone: MeetCharacterTone
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            MeetPalette.canvas
            GeometryReader { proxy in
                ZStack {
                    Circle()
                        .fill(tone.surface)
                        .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                        .blur(radius: 78)
                        .offset(x: -proxy.size.width * 0.30, y: -proxy.size.height * 0.12)
                    Circle()
                        .fill(tone.surfaceHighlight)
                        .frame(width: proxy.size.width * 0.92, height: proxy.size.width * 0.92)
                        .blur(radius: 86)
                        .offset(x: proxy.size.width * 0.44, y: proxy.size.height * 0.12)
                    Circle()
                        .fill(tone.accentSoft)
                        .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                        .blur(radius: 94)
                        .offset(x: -proxy.size.width * 0.10, y: proxy.size.height * 0.66)
                }
                .opacity(colorScheme == .dark ? 0.32 : 0.50)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// ChatView 与 MeetView 共用的只读背景层：none 用 fallback，color 铺色，image 铺图(可加轻微压暗)。
struct ChatBackgroundBackdropView<Fallback: View>: View {
    let charId: String
    @ObservedObject var store: ChatBackgroundStore
    var dimsImage: Bool = false
    @ViewBuilder let fallback: () -> Fallback
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            fallback()
            switch store.render(for: charId) {
            case .plain:
                EmptyView()
            case .color(let color):
                Color(uiColor: color)
            case .image(let image):
                GeometryReader { proxy in
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                }
                if dimsImage {
                    Color.black.opacity(colorScheme == .dark ? 0.24 : 0.06)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 头像

struct MeetAvatar: View {
    let avatarPath: String?
    let name: String
    let tone: MeetCharacterTone
    let size: CGFloat

    var body: some View {
        Group {
            if let url = ChatService.assetURL(for: avatarPath) {
                AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                    if let image = phase.image {
                        image.resizable()
                            .scaledToFill()
                    } else {
                        fallback
                    }
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.35), lineWidth: 0.8)
        )
        .shadow(color: MeetPalette.shadowAmbient, radius: 4, x: 0, y: 2)
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        ZStack {
            tone.surface
            Text(initial)
                .font(.system(size: size * 0.40, weight: .bold))
                .foregroundStyle(tone.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private var initial: String {
        if let last = name.last { return String(last) }
        return "?"
    }
}

// MARK: - 流式布局(场景 chips 自适应换行)

private struct MeetFlowLayout: Layout {
    var spacing: CGFloat = 8
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 320
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxRowWidth: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            maxRowWidth = max(maxRowWidth, x + size.width)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: maxWidth, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let maxWidth = bounds.width
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.minX + maxWidth {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: x, y: y),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - 聊天列表里的“见面”入口贴纸

struct MeetRowEntryButton: View {
    let digest: ChatDigest
    let action: () -> Void

    private var tone: MeetCharacterTone { MeetCast.tone(for: digest.charId) }

    var body: some View {
        Button(action: action) {
            VStack(spacing: 1) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 12, weight: .bold))
                Text("见面")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(tone.ink)
            .frame(width: 44, height: 44)
            .background {
                ZStack {
                    MeetCrayonSurface(tone: tone, seed: 31)
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [MeetPalette.crayonSheen, Color.clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if digest.mode == "meet" {
                    Circle()
                        .fill(tone.actionFill)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.2))
                        .offset(x: 2, y: -2)
                }
            }
            .shadow(color: MeetPalette.shadowAmbient, radius: 6, x: 0, y: 3)
            .shadow(color: MeetPalette.shadowContact, radius: 1.5, x: 0, y: 1)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chat-meet-entry-\(digest.charId)")
        .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        let live = digest.mode == "meet" ? "，见面中" : ""
        return "和\(digest.displayName)见面\(live)"
    }
}

// MARK: - 场景与便签编辑(赴约弹层 / 见面中换场景共用)

private enum MeetInputLimiter {
    static func scene(_ raw: String) -> String {
        let singleLine = raw.components(separatedBy: .newlines).joined()
        let cleaned = String(String.UnicodeScalarView(singleLine.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
        }))
        return String(cleaned.unicodeScalars.prefix(MeetSceneCatalog.maxSceneLength))
    }

    static func note(_ raw: String) -> String {
        let singleLine = raw.components(separatedBy: .newlines).joined()
        let cleaned = String(String.UnicodeScalarView(singleLine.unicodeScalars.filter { scalar in
            !CharacterSet.controlCharacters.contains(scalar)
        }))
        return String(cleaned.unicodeScalars.prefix(MeetSceneCatalog.maxNoteLength))
    }
}

private struct MeetSceneEditorBody: View {
    let charId: String
    let displayName: String
    let tone: MeetCharacterTone
    @Binding var selectedScene: String
    @Binding var note: String
    @Binding var expandedGroup: String?
    @Binding var customScene: String
    let showsNote: Bool

    private var recentScenes: [String] { MeetRecentScenesStore.load() }
    private var groups: [MeetSceneGroup] { MeetSceneCatalog.groups(for: charId) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !recentScenes.isEmpty {
                section(label: "最近去过") {
                    MeetFlowLayout {
                        ForEach(recentScenes, id: \.self) { scene in
                            chip(title: scene, selected: selectedScene == scene) {
                                selectedScene = scene
                            }
                        }
                    }
                }
            }

            section(label: "约会点") {
                MeetFlowLayout {
                    ForEach(MeetSceneCatalog.common, id: \.self) { scene in
                        chip(title: scene, selected: selectedScene == scene) {
                            selectedScene = scene
                        }
                    }
                }
            }

            section(label: "\(displayName)的地盘") {
                MeetFlowLayout {
                    ForEach(groups) { group in
                        groupChip(group)
                    }
                }
            }

            if let expanded = groups.first(where: { $0.name == expandedGroup }), !expanded.rooms.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(expanded.name) · 挑个房间")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(MeetPalette.inkSecondary)
                    MeetFlowLayout {
                        chip(title: "整间", selected: selectedScene == expanded.name) {
                            selectedScene = expanded.name
                        }
                        ForEach(expanded.rooms, id: \.self) { room in
                            let scene = MeetSceneCatalog.sceneName(group: expanded.name, room: room)
                            chip(title: room, selected: selectedScene == scene) {
                                selectedScene = scene
                            }
                            .accessibilityLabel("\(expanded.name)·\(room)")
                        }
                    }
                }
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(MeetPalette.chipFill)
                )
            }

            section(label: "或写个地方") {
                HStack(spacing: 8) {
                    TextField(
                        "",
                        text: $customScene,
                        prompt: Text("临空市 / 深夜的便利店…").foregroundStyle(MeetPalette.inkSecondary)
                    )
                    .font(.system(size: 14.5))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .textFieldStyle(.plain)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(MeetPalette.fieldFill)
                    )
                    .onChange(of: customScene) { _, newValue in
                        let limited = MeetInputLimiter.scene(newValue)
                        if limited != newValue { customScene = limited }
                    }
                    .accessibilityLabel("自定义场景")
                    .accessibilityIdentifier("meet-custom-scene-input")

                    Button {
                        let target = MeetSceneCatalog.normalizedScene(customScene)
                        guard !target.isEmpty else { return }
                        selectedScene = target
                        expandedGroup = nil
                        customScene = ""
                    } label: {
                        Text("就去这儿")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(tone.actionInk)
                            .padding(.horizontal, 13)
                            .frame(minHeight: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(tone.actionFill)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(MeetSceneCatalog.normalizedScene(customScene).isEmpty)
                    .opacity(MeetSceneCatalog.normalizedScene(customScene).isEmpty ? 0.45 : 1)
                    .accessibilityIdentifier("meet-custom-scene-go")
                }
            }

            if showsNote {
                section(label: "手帐便签 · 可选") {
                    VStack(alignment: .trailing, spacing: 4) {
                        TextField(
                            "",
                            text: $note,
                            prompt: Text("留一句给这次见面的自己（40 字内）").foregroundStyle(MeetPalette.inkSecondary)
                        )
                        .font(.system(size: 14.5))
                        .foregroundStyle(MeetPalette.inkPrimary)
                        .textFieldStyle(.plain)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(MeetPalette.fieldFill)
                        )
                        .onChange(of: note) { _, newValue in
                            let limited = MeetInputLimiter.note(newValue)
                            if limited != newValue { note = limited }
                        }
                        .accessibilityLabel("手帐便签")
                        .accessibilityIdentifier("meet-note-input")

                        Text("\(note.unicodeScalars.count)/\(MeetSceneCatalog.maxNoteLength)")
                            .font(.system(size: 11))
                            .foregroundStyle(MeetPalette.inkSecondary)
                    }
                }
            }
        }
    }

    private func section<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(MeetPalette.inkSecondary)
            content()
        }
    }

    private func groupChip(_ group: MeetSceneGroup) -> some View {
        let isSelected = selectedScene == group.name || selectedScene.hasPrefix(group.name + "·")
        let isExpanded = expandedGroup == group.name
        return Button {
            if group.rooms.isEmpty {
                selectedScene = group.name
                expandedGroup = nil
            } else {
                expandedGroup = isExpanded ? nil : group.name
            }
        } label: {
            HStack(spacing: 4) {
                Text(group.name)
                    .lineLimit(1)
                    .frame(maxWidth: 220, alignment: .leading)
                if !group.rooms.isEmpty {
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
            }
            .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
            .foregroundStyle(isSelected ? tone.actionInk : MeetPalette.inkPrimary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                Capsule().fill(isSelected ? tone.actionFill : MeetPalette.chipFill)
            )
            .overlay(
                Capsule().fill(
                    LinearGradient(
                        colors: [MeetPalette.surfaceSheen, Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            )
            .clipShape(Capsule())
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("meet-scene-group-\(group.name)")
        .accessibilityLabel("\(group.name)\(isSelected ? "，已选" : "")")
    }

    private func chip(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13.5, weight: selected ? .semibold : .medium))
                .foregroundStyle(selected ? tone.actionInk : MeetPalette.inkPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: 236, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(selected ? tone.actionFill : MeetPalette.chipFill)
                )
                .overlay(
                    Capsule().fill(
                        LinearGradient(
                            colors: [MeetPalette.surfaceSheen, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .clipShape(Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title)\(selected ? "，已选" : "")")
    }
}

struct MeetEntrySheet: View {
    let digest: ChatDigest
    let onConfirm: (String, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedScene: String
    @State private var note: String
    @State private var expandedGroup: String?
    @State private var customScene = ""

    private var tone: MeetCharacterTone { MeetCast.tone(for: digest.charId) }
    private var selectedDisplay: String {
        selectedScene.isEmpty ? "未定" : selectedScene
    }

    init(digest: ChatDigest, onConfirm: @escaping (String, String) -> Void) {
        self.digest = digest
        self.onConfirm = onConfirm
        _selectedScene = State(initialValue: MeetSceneCatalog.normalizedScene(digest.scene ?? ""))
        _note = State(initialValue: MeetNoteStore.load(for: digest.charId))
    }

    var body: some View {
        ZStack {
            MeetCanvasBackground(tone: tone)
            VStack(spacing: 0) {
                header
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        hero
                        MeetSceneEditorBody(
                            charId: digest.charId,
                            displayName: digest.displayName,
                            tone: tone,
                            selectedScene: $selectedScene,
                            note: $note,
                            expandedGroup: $expandedGroup,
                            customScene: $customScene,
                            showsNote: true
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) { footer }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("赴约")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(MeetPalette.inkPrimary)
                Text("挑个地方，留句话")
                    .font(.system(size: 12))
                    .foregroundStyle(MeetPalette.inkSecondary)
            }
            Spacer(minLength: 8)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .frame(width: 44, height: 44)
                    .meetGlassChrome(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    private var hero: some View {
        HStack(spacing: 14) {
            MeetAvatar(avatarPath: digest.avatar, name: digest.displayName, tone: tone, size: 56)
            VStack(alignment: .leading, spacing: 4) {
                Text("和 \(digest.displayName) 见一面")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .lineLimit(1)
                Text("把屏幕放下，和 TA 待一会儿")
                    .font(.system(size: 13))
                    .foregroundStyle(MeetPalette.glassSecondaryInk)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .meetGlass(cornerRadius: 24)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 11, weight: .semibold))
                Text("地点 · \(selectedDisplay)")
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                if !MeetSceneCatalog.normalizedNote(note).isEmpty {
                    Text("· 便签 \(MeetSceneCatalog.normalizedNote(note).unicodeScalars.count)/\(MeetSceneCatalog.maxNoteLength)")
                        .font(.system(size: 12))
                        .lineLimit(1)
                }
            }
            .foregroundStyle(MeetPalette.glassSecondaryInk)
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                let scene = MeetSceneCatalog.normalizedScene(selectedScene)
                let trimmedNote = MeetSceneCatalog.normalizedNote(note)
                onConfirm(scene, trimmedNote)
            } label: {
                HStack(spacing: 8) {
                    Text("开始见面")
                        .font(.system(size: 16, weight: .semibold))
                    Image(systemName: "arrow.right")
                        .font(.system(size: 13, weight: .bold))
                }
                .foregroundStyle(tone.actionInk)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(tone.actionFill)
                )
                .shadow(color: MeetPalette.shadowAmbient, radius: 10, x: 0, y: 5)
                .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("meet-start")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(MeetPalette.glassChromeFill)
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct MeetSceneEditorSheet: View {
    let digest: ChatDigest
    let onSave: (String, String) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var selectedScene: String
    @State private var note: String
    @State private var expandedGroup: String?
    @State private var customScene = ""
    @State private var saving = false
    @State private var errorText: String?

    private var tone: MeetCharacterTone { MeetCast.tone(for: digest.charId) }
    private var selectedDisplay: String { selectedScene.isEmpty ? "未定" : selectedScene }

    init(digest: ChatDigest, initialScene: String, initialNote: String,
         onSave: @escaping (String, String) async -> Bool) {
        self.digest = digest
        self.onSave = onSave
        _selectedScene = State(initialValue: MeetSceneCatalog.normalizedScene(initialScene))
        _note = State(initialValue: MeetSceneCatalog.normalizedNote(initialNote))
    }

    var body: some View {
        ZStack {
            MeetCanvasBackground(tone: tone)
            VStack(spacing: 0) {
                header
                ScrollView {
                    MeetSceneEditorBody(
                        charId: digest.charId,
                        displayName: digest.displayName,
                        tone: tone,
                        selectedScene: $selectedScene,
                        note: $note,
                        expandedGroup: $expandedGroup,
                        customScene: $customScene,
                        showsNote: true
                    )
                    .padding(.horizontal, 20)
                    .padding(.top, 4)
                    .padding(.bottom, 18)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom) { footer }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(30)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("换个地方")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(MeetPalette.inkPrimary)
                Text("场景或便签变了，再同步给 TA")
                    .font(.system(size: 12))
                    .foregroundStyle(MeetPalette.inkSecondary)
            }
            Spacer(minLength: 8)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .frame(width: 44, height: 44)
                    .meetGlassChrome(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("关闭")
        }
        .padding(.horizontal, 20)
        .padding(.top, 18)
        .padding(.bottom, 8)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 11, weight: .semibold))
                Text("地点 · \(selectedDisplay)")
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let errorText {
                    Text(errorText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(MeetPalette.errorText)
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(MeetPalette.errorFill))
                }
            }
            .foregroundStyle(MeetPalette.glassSecondaryInk)

            Button {
                guard !saving else { return }
                saving = true
                errorText = nil
                let scene = MeetSceneCatalog.normalizedScene(selectedScene)
                let trimmedNote = MeetSceneCatalog.normalizedNote(note)
                Task { @MainActor in
                    let ok = await onSave(scene, trimmedNote)
                    saving = false
                    if ok {
                        dismiss()
                    } else {
                        errorText = "保存失败，请重试"
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if saving {
                        ProgressView()
                            .controlSize(.small)
                            .tint(tone.actionInk)
                    }
                    Text(saving ? "正在同步…" : "更新场景")
                        .font(.system(size: 16, weight: .semibold))
                }
                .foregroundStyle(tone.actionInk)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(tone.actionFill)
                )
                .shadow(color: MeetPalette.shadowAmbient, radius: 10, x: 0, y: 5)
                .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .disabled(saving)
            .opacity(saving ? 0.75 : 1)
            .accessibilityIdentifier("meet-scene-save")
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(MeetPalette.glassChromeFill)
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

// MARK: - 见面首页(抽屉/设置入口：五角色列表)

struct MeetLaunchRoute: Hashable, Identifiable {
    let id = UUID()
    let digest: ChatDigest
    let scene: String
    let note: String
}

@MainActor
final class MeetHomeViewModel: ObservableObject {
    @Published private(set) var digests: [ChatDigest] = []
    @Published private(set) var isInitialLoading = false
    @Published private(set) var loadFailed = false

    private var hasFetchedOnce = false

    /// S5: 见面首页归入慢档(15s)，由统一调度器驱动。
    func runPolling() async {
        await SyncScheduler.shared.runPeriodicJob(tier: .slow, module: .meetHome) { [weak self] in
            await self?.refresh()
        }
    }

    func refresh(force: Bool = false) async {
        if !hasFetchedOnce { isInitialLoading = true }
        defer { isInitialLoading = false }
        guard let chars = await SyncScheduler.shared.fetchChatDigests(force: force) else {
            if Task.isCancelled { return }
            hasFetchedOnce = true
            if digests.isEmpty { loadFailed = true }
            return
        }
        guard !Task.isCancelled else { return }
        digests = chars
        loadFailed = false
        hasFetchedOnce = true
    }
}

struct MeetHomeView: View {
    var showsBack: Bool = true
    @StateObject private var model = MeetHomeViewModel()
    @Environment(\.dismiss) private var dismiss
    @State private var sheetDigest: ChatDigest?
    @State private var pendingLaunch: MeetLaunchRoute?
    @State private var launchRoute: MeetLaunchRoute?

    var body: some View {
        ZStack {
            MeetPalette.canvas.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                content
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.runPolling() }
        .sheet(item: $sheetDigest, onDismiss: {
            if let pending = pendingLaunch {
                pendingLaunch = nil
                launchRoute = pending
            }
        }) { digest in
            MeetEntrySheet(digest: digest) { scene, note in
                pendingLaunch = MeetLaunchRoute(digest: digest, scene: scene, note: note)
                sheetDigest = nil
            }
        }
        .navigationDestination(item: $launchRoute) { route in
            MeetRoomView(digest: route.digest, initialScene: route.scene, initialNote: route.note)
        }
    }

    private var header: some View {
        ZStack {
            Text("见面")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(MeetPalette.inkPrimary)

            HStack {
                if showsBack {
                    Button {
                        dismiss()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 13, weight: .bold))
                            Text("返回")
                                .font(.system(size: 15, weight: .bold))
                        }
                        .foregroundStyle(MeetPalette.inkPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .meetGlassChrome(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("meet-home-back")
                } else {
                    Color.clear.frame(width: 64, height: 1)
                }
                Spacer()
                Button {
                    Task { await model.refresh(force: true) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(MeetPalette.inkPrimary)
                        .frame(width: 44, height: 44)
                        .meetGlassChrome(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("刷新")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var content: some View {
        if model.isInitialLoading && model.digests.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                Text("加载角色…")
                    .font(.footnote)
                    .foregroundStyle(MeetPalette.inkSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.loadFailed && model.digests.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(MeetPalette.inkSecondary)
                Text("角色列表加载失败")
                    .font(.subheadline)
                    .foregroundStyle(MeetPalette.inkSecondary)
                Button {
                    Task { await model.refresh(force: true) }
                } label: {
                    Text("重试")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(MeetPalette.inkPrimary)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .meetGlassChrome(Capsule())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if model.digests.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 30, weight: .regular))
                    .foregroundStyle(MeetPalette.inkSecondary)
                Text("还没有角色")
                    .font(.footnote)
                    .foregroundStyle(MeetPalette.inkSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(model.digests) { digest in
                        MeetHomeCard(digest: digest) {
                            sheetDigest = digest
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .refreshable { await model.refresh() }
        }
    }
}

private struct MeetHomeCard: View {
    let digest: ChatDigest
    let onTap: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var tone: MeetCharacterTone { MeetCast.tone(for: digest.charId) }
    private var subtitle: String {
        let scene = (digest.scene ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if digest.mode == "meet" {
            return scene.isEmpty ? "正在见面" : "见面中 · \(scene)"
        }
        return scene.isEmpty ? "还没选过见面地点" : "上次 · \(scene)"
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                MeetAvatar(avatarPath: digest.avatar, name: digest.displayName, tone: tone, size: 50)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(digest.displayName)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(MeetPalette.inkPrimary)
                            .lineLimit(1)
                        if digest.mode == "meet" {
                            Text("见面中")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(tone.ink)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(tone.surface))
                        }
                    }
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundStyle(MeetPalette.glassSecondaryInk)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("见面")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(tone.ink)
                .padding(.horizontal, 12)
                .frame(height: 40)
                .background {
                    ZStack {
                        MeetCrayonSurface(tone: tone, seed: 17)
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [MeetPalette.crayonSheen, Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(MeetPalette.glassFill)
                    shape.fill(tone.surface.opacity(colorScheme == .dark ? 0.20 : 0.26))
                    shape.fill(
                        LinearGradient(
                            colors: [MeetPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: MeetPalette.shadowAmbient, radius: 14, x: 0, y: 7)
            .shadow(color: MeetPalette.shadowContact, radius: 2.5, x: 0, y: 1.2)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("meet-home-row-\(digest.charId)")
        .accessibilityLabel("和\(digest.displayName)见面，\(subtitle)")
    }
}

// MARK: - 见面室 ViewModel

private enum MeetModeError: LocalizedError {
    case rejected

    var errorDescription: String? {
        switch self {
        case .rejected: return "服务端拒绝切换见面状态"
        }
    }
}

@MainActor
final class MeetRoomViewModel: ObservableObject {
    enum ModeState: Equatable {
        case idle
        case entering
        case active
        case enterFailed
        case exiting
        case exited
    }

    struct PrependAnchor: Equatable {
        let id: UUID
        let seq: Int
    }

    let digest: ChatDigest
    var charId: String { digest.charId }

    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var errorBySeq: [Int: String] = [:]
    @Published private(set) var isTyping = false
    @Published private(set) var isInitialLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var isLoadingEarlier = false
    @Published private(set) var hasMoreHistory = false
    @Published private(set) var isSending = false
    @Published private(set) var toast: String?
    @Published private(set) var restoreDraft: String?
    @Published private(set) var prependAnchor: PrependAnchor?
    @Published private(set) var modeState: ModeState = .idle
    @Published private(set) var entryError: String?
    @Published private(set) var scene: String
    @Published private(set) var note: String
    @Published private(set) var isUpdatingScene = false
    /// 进页先用本地缓存秒显、后台拉云端最新窗口期间为 true(UI 标记“同步中”)
    @Published private(set) var isSyncing = false

    private var renderedSeqs = Set<Int>()
    private var sinceSeq = 0
    private var firstRawSeq = 0
    private var hasLoadedOnce = false
    private var optimisticCounter = -1
    private var retryingSeqs = Set<Int>()
    private var retryGuardPollID: [Int: Int] = [:]
    private var pollRequestCounter = 0
    private var toastToken = 0
    private var enterTask: Task<Bool, Never>?
    private var exitTask: Task<Bool, Never>?
    private var sceneUpdateTask: Task<Bool, Never>?
    private var didEnterMeet = false
    private var entryMayHaveApplied = false
    private var exitSent = false
    private var exitSucceeded = false
    private var hasDisappeared = false
    private var hadCacheOnEntry = false
    private var freshSeqsThisSession = Set<Int>()

    private static let pageSize = 20
    private static let latestWindowLimit = CacheStore.meetWindowLimit

    init(digest: ChatDigest, initialScene: String, initialNote: String) {
        self.digest = digest
        self.scene = MeetSceneCatalog.normalizedScene(initialScene)
        self.note = MeetSceneCatalog.normalizedNote(initialNote)
        // 进页先秒显本地见面流缓存(最多 30 条)，run() 并发后台刷新云端最新窗口
        let cached = CacheStore.loadMeetMessages(charId: digest.charId)
        if !cached.isEmpty {
            let visible = ChatDeleteStore.filtering(
                cached,
                deletedSeqs: ChatDeleteStore.deletedSeqs(for: digest.charId)
            )
            messages = visible
            renderedSeqs = Set(visible.map(\.seq))
            // 水位保留原始缓存最大 seq：被本地隐藏的最新行不重复拉取，只在展示层剔除
            sinceSeq = cached.last?.seq ?? 0
            errorBySeq = Self.errors(in: visible)
            firstRawSeq = cached.first?.seq ?? 0
            // 缓存满了 30 条说明可能还有更早记录；云端刷新失败后仍可上滑在线翻旧(不入缓存)
            hasMoreHistory = cached.count >= Self.latestWindowLimit
            isSyncing = true
            hadCacheOnEntry = true
        }
    }

    // MARK: 主循环(进入见面 → 历史 → 统一调度器快档 2.5s poll；后台暂停)

    func run() async {
        if !hasLoadedOnce { hasLoadedOnce = true }
        async let entered: Bool = ensureEntered()
        async let history: Void = loadLatestHistory()
        _ = await entered
        await history
        guard !Task.isCancelled, !loadFailed else { return }
        await SyncScheduler.shared.runPeriodicJob(tier: .fast, module: .meetRoom(charId)) { [weak self] in
            await self?.pollOnce()
        }
    }

    func resetForRetry() {
        loadFailed = false
    }

    // MARK: 模式状态机(进入/重试/切回 chat)

    @discardableResult
    func ensureEntered() async -> Bool {
        if modeState == .active { return true }
        if exitSucceeded || modeState == .exited { return false }
        if let existing = enterTask { return await existing.value }
        modeState = .entering
        entryError = nil
        let task = Task { [weak self] in
            guard let self else { return false }
            return await self.performEnter()
        }
        enterTask = task
        let result = await task.value
        if enterTask == task { enterTask = nil }
        return result
    }

    private func performEnter() async -> Bool {
        do {
            let response = try await ChatService.setMode(
                charId: charId,
                mode: "meet",
                scene: scene,
                note: note,
                quiet: true
            )
            if response.ok == false { throw MeetModeError.rejected }
            if let serverScene = response.scene {
                let normalized = MeetSceneCatalog.normalizedScene(serverScene)
                if !normalized.isEmpty || scene.isEmpty {
                    scene = normalized
                }
            }
            didEnterMeet = true
            entryMayHaveApplied = true
            modeState = .active
            entryError = nil
            MeetNoteStore.save(note, for: charId)
            MeetRecentScenesStore.push(scene)
            MeetPendingExitStore.clear(charId: charId)
            if hasDisappeared {
                Task { _ = await self.requestExit() }
            }
            return true
        } catch {
            modeState = .enterFailed
            entryError = error.localizedDescription
            // 一旦某次尝试可能已落库，后续重试即使 4xx 也不撤销该保守标记
            entryMayHaveApplied = entryMayHaveApplied || Self.modeWriteMayHaveApplied(after: error)
            if entryMayHaveApplied {
                // 网络异常/响应丢失：服务端可能已落库 meet，持久化待纠偏，退出或下次进聊天室补发 chat
                MeetPendingExitStore.markPending(charId: charId)
            }
            return false
        }
    }

    /// 仅 4xx 明确拒绝/ok=false 可确认服务端未切换；超时、断网、5xx、解码失败都可能已落库。
    private static func modeWriteMayHaveApplied(after error: Error) -> Bool {
        if error is MeetModeError { return false }
        if let serviceError = error as? ChatServiceError {
            switch serviceError {
            case .httpStatus(let code, _):
                return !(400...499).contains(code)
            case .badURL, .decoding:
                return true
            }
        }
        return true
    }

    func retryEntry() {
        guard modeState == .enterFailed else { return }
        modeState = .idle
        entryError = nil
        Task { [weak self] in
            _ = await self?.ensureEntered()
        }
    }

    /// 返回/退出：成功后返回 true(可关闭页面)；未成功进入则不补发 POST，直接可关闭。
    func requestExit() async -> Bool {
        if exitSucceeded { return true }
        if let exitTask { return await exitTask.value }
        let task = Task { [weak self] in
            guard let self else { return false }
            return await self.performExit()
        }
        exitTask = task
        let result = await task.value
        if exitTask == task { exitTask = nil }
        return result
    }

    private func performExit() async -> Bool {
        if let enterTask { _ = await enterTask.value }
        if let sceneUpdateTask { _ = await sceneUpdateTask.value }
        if exitSucceeded { return true }
        let needsExitReconcile = didEnterMeet || entryMayHaveApplied || MeetPendingExitStore.isPending(charId: charId)
        guard needsExitReconcile else {
            exitSucceeded = true
            modeState = .exited
            return true
        }
        guard !exitSent else {
            exitSucceeded = true
            modeState = .exited
            MeetPendingExitStore.clear(charId: charId)
            return true
        }
        if modeState == .active || modeState == .enterFailed || modeState == .entering {
            modeState = .exiting
        }
        do {
            let response = try await ChatService.setMode(
                charId: charId,
                mode: "chat",
                scene: "",
                note: "",
                quiet: true
            )
            if response.ok == false { throw MeetModeError.rejected }
            exitSent = true
            exitSucceeded = true
            modeState = .exited
            MeetPendingExitStore.clear(charId: charId)
            return true
        } catch {
            modeState = didEnterMeet ? .active : .enterFailed
            MeetPendingExitStore.markPending(charId: charId)
            showToast("退出见面失败：\(error.localizedDescription)")
            return false
        }
    }

    /// 系统滑返/页面销毁时尽力补一次切回 chat(失败不阻塞离开，下次进入再收口)。
    func handleDisappear() {
        hasDisappeared = true
        guard !exitSucceeded else { return }
        // 强持有到退出请求完成，避免系统滑返后 VM 先释放导致 chat 态没切回
        Task { _ = await self.requestExit() }
    }

    func updateScene(_ newSceneRaw: String, note newNoteRaw: String) async -> Bool {
        if let existing = sceneUpdateTask { _ = await existing.value }
        guard modeState == .active, !isUpdatingScene else { return false }
        let targetScene = MeetSceneCatalog.normalizedScene(newSceneRaw)
        let targetNote = MeetSceneCatalog.normalizedNote(newNoteRaw)
        isUpdatingScene = true
        let task = Task { [weak self] in
            guard let self else { return false }
            return await self.performUpdateScene(scene: targetScene, note: targetNote)
        }
        sceneUpdateTask = task
        let result = await task.value
        if sceneUpdateTask == task { sceneUpdateTask = nil }
        return result
    }

    private func performUpdateScene(scene targetScene: String, note targetNote: String) async -> Bool {
        defer { isUpdatingScene = false }
        do {
            let response = try await ChatService.setMode(
                charId: charId,
                mode: "meet",
                scene: targetScene,
                note: targetNote,
                quiet: true
            )
            if response.ok == false { throw MeetModeError.rejected }
            guard modeState == .active || modeState == .exiting else { return false }
            let resolved = MeetSceneCatalog.normalizedScene(response.scene ?? targetScene)
            scene = resolved
            note = targetNote
            MeetNoteStore.save(targetNote, for: charId)
            MeetRecentScenesStore.push(resolved)
            return true
        } catch {
            showToast("场景未生效：\(error.localizedDescription)")
            return false
        }
    }

    // MARK: 见面历史(原始行 mode=meet → 客户端 meetFilter)

    private func loadLatestHistory() async {
        loadFailed = false
        isInitialLoading = true
        defer {
            isInitialLoading = false
            isSyncing = false
        }

        do {
            var fetched = try await ChatService.fetchHistory(
                charId: charId,
                beforeSeq: nil,
                limit: Self.latestWindowLimit,
                mode: "meet"
            )
            let latestRawMax = fetched.map(\.seq).max() ?? 0
            sinceSeq = max(sinceSeq, latestRawMax)

            var lastPageCount = fetched.count
            var rawFirst = fetched.first?.seq ?? 0
            var visibleRows = fetched.filter { $0.isVisibleInMeet }
            var pages = 1
            // 见面行可能被窗口内的 chat 行挤出：首屏自动多翻几页，避免空白误判为没有见面记录
            while visibleRows.isEmpty, fetched.count >= Self.pageSize, rawFirst > 1,
                  pages < 10, !Task.isCancelled {
                let earlier = try await ChatService.fetchHistory(
                    charId: charId,
                    beforeSeq: rawFirst,
                    limit: Self.pageSize,
                    mode: "meet"
                )
                if earlier.isEmpty { break }
                fetched = earlier + fetched
                rawFirst = earlier.first?.seq ?? rawFirst
                lastPageCount = earlier.count
                visibleRows = fetched.filter { $0.isVisibleInMeet }
                pages += 1
                if earlier.count < Self.pageSize { break }
            }
            guard !Task.isCancelled else { return }

            let cloudVisible = fetched
                .filter { $0.isVisibleInMeet && $0.seq > 0 }
                .sorted { $0.seq < $1.seq }

            // 云端可见行覆盖同 seq；保留缓存中更早的可见行补足窗口，并保留本次会话新到的行(防覆盖竞态)
            var bySeq: [Int: ChatMessage] = [:]
            for message in messages
            where message.seq > 0 && message.isVisibleInMeet
                && (message.seq <= latestRawMax || freshSeqsThisSession.contains(message.seq)) {
                bySeq[message.seq] = message
            }
            for message in cloudVisible {
                bySeq[message.seq] = message
            }
            let mergedVisible = Array(
                ChatDeleteStore.filtering(
                    bySeq.values.sorted { $0.seq < $1.seq },
                    deletedSeqs: ChatDeleteStore.deletedSeqs(for: charId)
                )
                .suffix(Self.latestWindowLimit)
            )
            let pending = messages.filter { $0.seq <= 0 }
            messages = mergedVisible + pending
            renderedSeqs = Set(mergedVisible.map(\.seq))
            errorBySeq = Self.errors(in: mergedVisible, excluding: retryingSeqs)
            firstRawSeq = rawFirst
            hasMoreHistory = lastPageCount >= Self.pageSize && firstRawSeq > 1
            isTyping = false

            CacheStore.saveMeetMessages(mergedVisible, charId: charId)
        } catch {
            if messages.filter({ $0.seq > 0 }).isEmpty {
                loadFailed = true
            } else if !hadCacheOnEntry {
                showToast("加载见面记录失败")
            }
        }
    }

    private static func errors(in messages: [ChatMessage], excluding: Set<Int> = []) -> [Int: String] {
        var errors: [Int: String] = [:]
        for message in messages where !excluding.contains(message.seq) {
            if let raw = message.meta?.error {
                errors[message.seq] = ChatDisplayError.message(from: raw)
            }
        }
        return errors
    }

    func requestLoadEarlier() {
        guard hasLoadedOnce, !isInitialLoading, !loadFailed,
              hasMoreHistory, !isLoadingEarlier, firstRawSeq > 1 else { return }
        isLoadingEarlier = true
        let before = firstRawSeq
        Task { [weak self] in
            await self?.loadEarlier(before: before)
        }
    }

    private func loadEarlier(before: Int) async {
        defer { isLoadingEarlier = false }
        do {
            let deleted = ChatDeleteStore.deletedSeqs(for: charId)
            var cursor = before
            var accumulated: [ChatMessage] = []
            var pages = 0
            while cursor > 1, pages < 10, !Task.isCancelled {
                let fetched = try await ChatService.fetchHistory(
                    charId: charId,
                    beforeSeq: cursor,
                    limit: Self.pageSize,
                    mode: "meet"
                )
                if fetched.isEmpty {
                    hasMoreHistory = false
                    break
                }
                accumulated.append(contentsOf: fetched)
                cursor = fetched.first?.seq ?? cursor
                firstRawSeq = cursor
                pages += 1
                if fetched.count < Self.pageSize {
                    hasMoreHistory = false
                    break
                }
                // 仅把“未渲染过的新可见行”视为命中：缓存合并后旧缓存行可能已渲染，
                // 若把它们当命中会提前结束，导致翻到缓存边界时第一次上滑空翻无新行。
                if accumulated.contains(where: {
                    $0.isVisibleInMeet && $0.seq > 0 && !deleted.contains($0.seq)
                        && !renderedSeqs.contains($0.seq)
                }) {
                    hasMoreHistory = cursor > 1
                    break
                }
            }
            if cursor <= 1 { hasMoreHistory = false }
            guard !accumulated.isEmpty else { return }

            let visible = accumulated
                .filter {
                    $0.isVisibleInMeet && !deleted.contains($0.seq)
                        && !renderedSeqs.contains($0.seq) && $0.seq > 0
                }
                .sorted { $0.seq < $1.seq }
            guard !visible.isEmpty else { return }

            let anchor = messages.first(where: { $0.seq > 0 })?.seq ?? visible.first?.seq ?? 0
            for message in visible {
                renderedSeqs.insert(message.seq)
                if let raw = message.meta?.error {
                    errorBySeq[message.seq] = ChatDisplayError.message(from: raw)
                }
            }
            messages.insert(contentsOf: visible, at: 0)
            sortMessages()
            if anchor > 0 {
                prependAnchor = PrependAnchor(id: UUID(), seq: anchor)
            }
        } catch {
            showToast("加载更早的见面记录失败")
        }
    }

    // MARK: 增量轮询(原始 since 前进；只渲染 meetFilter 行)

    private func pollOnce() async {
        guard !Task.isCancelled else { return }
        pollRequestCounter += 1
        let requestID = pollRequestCounter
        let since = sinceSeq
        do {
            let response = try await ChatService.poll(charId: charId, since: since, full: false)
            guard !Task.isCancelled else { return }
            applyPoll(response, requestID: requestID)
        } catch {
            // 网络抖动静默，下一轮再试
        }
    }

    private func applyPoll(_ response: ChatPollResponse, requestID: Int) {
        if !response.typing {
            for seq in Array(retryingSeqs) {
                if let guardID = retryGuardPollID[seq], requestID > guardID {
                    retryingSeqs.remove(seq)
                    retryGuardPollID.removeValue(forKey: seq)
                }
            }
        }

        var errors: [Int: String] = [:]
        for entry in response.errSeqs where !retryingSeqs.contains(entry.seq) {
            errors[entry.seq] = ChatDisplayError.message(from: entry.error)
        }
        errorBySeq = errors

        let visible = ChatDeleteStore.filtering(
            response.msgs.filter { $0.isVisibleInMeet }.sorted { $0.seq < $1.seq },
            deletedSeqs: ChatDeleteStore.deletedSeqs(for: charId)
        )
        let fresh = visible.filter { !renderedSeqs.contains($0.seq) }
        if !fresh.isEmpty {
            for message in fresh {
                renderedSeqs.insert(message.seq)
                freshSeqsThisSession.insert(message.seq)
            }
            withAnimation(.easeOut(duration: 0.22)) {
                messages.append(contentsOf: fresh)
            }
            sortMessages()
            CacheStore.saveMeetMessages(messages, charId: charId)
        }

        if let lastRaw = response.msgs.map(\.seq).max() {
            sinceSeq = max(sinceSeq, lastRaw)
        }
        if isTyping != response.typing {
            isTyping = response.typing
        }
    }

    // MARK: 发送(乐观 UI)

    func send(text raw: String) {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isSending, modeState == .active else { return }
        isSending = true

        let optimisticSeq = optimisticCounter
        optimisticCounter -= 1
        let optimistic = ChatMessage(
            seq: optimisticSeq,
            charId: charId,
            role: "user",
            kind: "text",
            content: text,
            ts: Date().timeIntervalSince1970
        )
        messages.append(optimistic)

        Task { [weak self] in
            await self?.performSend(text: text, optimisticSeq: optimisticSeq)
        }
    }

    private func performSend(text: String, optimisticSeq: Int) async {
        defer { isSending = false }
        do {
            let response = try await ChatService.sendMessage(charId: charId, text: text)
            if response.isNew == true {
                messages.removeAll { $0.seq == optimisticSeq }
                await pollOnce()
                return
            }

            let realSeq = response.seq
            guard realSeq > 0 else {
                messages.removeAll { $0.seq == optimisticSeq }
                restoreDraft = text
                showToast("发送失败：服务端未返回消息编号")
                return
            }
            freshSeqsThisSession.insert(realSeq)

            if renderedSeqs.contains(realSeq) {
                messages.removeAll { $0.seq == optimisticSeq }
            } else if let index = messages.firstIndex(where: { $0.seq == optimisticSeq }) {
                let serverTs = response.ts ?? Date().timeIntervalSince1970
                // 乐观用户行落地补 meta.mode=meet：与云端 meet 行口径一致，也能进 meet 缓存/断网回看
                messages[index] = messages[index].rebinding(
                    seq: realSeq,
                    ts: serverTs,
                    meta: messages[index].meta ?? ChatMessageMeta(mode: "meet")
                )
                renderedSeqs.insert(realSeq)
                sortMessages()
            }

            sinceSeq = max(sinceSeq, realSeq)
            errorBySeq.removeValue(forKey: realSeq)
            CacheStore.saveMeetMessages(messages, charId: charId)
            await pollOnce()
        } catch {
            messages.removeAll { $0.seq == optimisticSeq }
            restoreDraft = text
            showToast("发送失败：\(error.localizedDescription)")
        }
    }

    // MARK: 本地删除(长按气泡，仅从本地隐藏，不触碰服务器)

    func deleteMessage(seq: Int) {
        guard seq > 0 else {
            // 乐观 pending 行(seq<=0)：仅内存移除，不入隐藏表
            messages.removeAll { $0.seq == seq }
            return
        }
        ChatDeleteStore.add(charId: charId, seq: seq)
        messages.removeAll { $0.seq == seq }
        renderedSeqs.remove(seq)
        freshSeqsThisSession.remove(seq)
        errorBySeq.removeValue(forKey: seq)
        retryingSeqs.remove(seq)
        retryGuardPollID.removeValue(forKey: seq)
        CacheStore.saveMeetMessages(messages, charId: charId)
    }

    // MARK: 失败重试

    func retry(seq: Int) {
        guard seq > 0, !retryingSeqs.contains(seq), modeState == .active else { return }
        let previousError = errorBySeq[seq]
        retryingSeqs.insert(seq)
        errorBySeq.removeValue(forKey: seq)

        Task { [weak self] in
            guard let self else { return }
            do {
                _ = try await ChatService.retry(charId: self.charId, seq: seq)
                self.retryGuardPollID[seq] = self.pollRequestCounter
                self.showToast("已重新发送，等待回复")
                await self.pollOnce()
            } catch {
                self.retryingSeqs.remove(seq)
                self.retryGuardPollID.removeValue(forKey: seq)
                if let previousError {
                    self.errorBySeq[seq] = previousError
                }
                self.showToast("重试失败：\(error.localizedDescription)")
                await self.pollOnce()
            }
        }
    }

    // MARK: 辅助

    private func sortMessages() {
        let pending = messages.filter { $0.seq <= 0 }
        var seen = Set<Int>()
        let server = messages
            .filter { $0.seq > 0 }
            .sorted { $0.seq < $1.seq }
            .filter { seen.insert($0.seq).inserted }
        messages = server + pending
    }

    func showToast(_ text: String) {
        toast = text
        toastToken += 1
        let token = toastToken
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard let self, self.toastToken == token else { return }
            self.toast = nil
        }
    }

    func consumeRestoreDraft() {
        restoreDraft = nil
    }
}

// MARK: - 见面室 View

private struct MeetScrollMetrics: Equatable {
    var offset: CGFloat = 0
    var contentHeight: CGFloat = 0
}

private struct MeetScrollMetricsKey: PreferenceKey {
    static var defaultValue = MeetScrollMetrics()
    static func reduce(value: inout MeetScrollMetrics, nextValue: () -> MeetScrollMetrics) {
        value = nextValue()
    }
}

struct MeetRoomView: View {
    let digest: ChatDigest
    @StateObject private var vm: MeetRoomViewModel
    @ObservedObject private var bgStore = ChatBackgroundStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var inputText = ""
    @State private var deleteTarget: ChatMessage?
    @State private var deleteFeedback = 0
    @State private var runToken = 0
    @State private var sceneSheetPresented = false
    @State private var didScrollDownFromTop = false
    @State private var isNearBottom = true
    @State private var didInitialScroll = false
    @State private var lastContentHeight: CGFloat = 0
    @State private var lastContentOffset: CGFloat = 0
    @FocusState private var inputFocused: Bool

    private var tone: MeetCharacterTone { MeetCast.tone(for: digest.charId) }
    private let bottomAnchorID = "meet-room-bottom-anchor"

    init(digest: ChatDigest, initialScene: String, initialNote: String) {
        self.digest = digest
        _vm = StateObject(wrappedValue: MeetRoomViewModel(
            digest: digest,
            initialScene: initialScene,
            initialNote: initialNote
        ))
    }

    var body: some View {
        ZStack {
            ChatBackgroundBackdropView(charId: digest.charId, store: bgStore, dimsImage: false) {
                MeetCanvasBackground(tone: tone)
            }
            VStack(spacing: 0) {
                header
                if vm.modeState == .enterFailed {
                    entryFailedBanner
                }
                messageArea
                inputBar
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: digest.charId) { await bgStore.prepare(charId: digest.charId) }
        .task(id: runToken) { await vm.run() }
        .onDisappear { vm.handleDisappear() }
        .onChange(of: vm.restoreDraft) { _, draft in
            guard let draft else { return }
            if inputText.isEmpty {
                inputText = draft
            } else if !inputText.contains(draft) {
                inputText = inputText + "\n" + draft
            }
            DispatchQueue.main.async {
                vm.consumeRestoreDraft()
            }
        }
        .sheet(isPresented: $sceneSheetPresented) {
            MeetSceneEditorSheet(
                digest: digest,
                initialScene: vm.scene,
                initialNote: vm.note
            ) { scene, note in
                await vm.updateScene(scene, note: note)
            }
        }
        .confirmationDialog(
            "删除这条消息？",
            isPresented: Binding(
                get: { deleteTarget != nil },
                set: { if !$0 { deleteTarget = nil } }
            ),
            titleVisibility: .visible,
            presenting: deleteTarget
        ) { target in
            Button("删除", role: .destructive) {
                performDelete(target)
            }
            Button("取消", role: .cancel) {}
        } message: { _ in
            Text("仅从本地移除")
        }
        .sensoryFeedback(.success, trigger: deleteFeedback)
        .overlay(alignment: .top) {
            if let toast = vm.toast {
                Text(toast)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(MeetPalette.toastFill)
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.18), radius: 8, x: 0, y: 3)
                    .padding(.top, 10)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.toast)
    }

    // MARK: 顶栏

    private var header: some View {
        HStack(spacing: 10) {
            Button {
                handleBack()
            } label: {
                Group {
                    if vm.modeState == .exiting {
                        ProgressView()
                            .controlSize(.small)
                            .tint(MeetPalette.inkPrimary)
                    } else {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .semibold))
                    }
                }
                .foregroundStyle(MeetPalette.inkPrimary)
                .frame(width: 44, height: 44)
                .meetGlassChrome(Circle())
            }
            .buttonStyle(.plain)
            .disabled(vm.modeState == .exiting)
            .accessibilityIdentifier("meet-back")
            .accessibilityLabel("返回聊天")

            MeetAvatar(avatarPath: digest.avatar, name: digest.displayName, tone: tone, size: 36)

            VStack(alignment: .leading, spacing: 1) {
                Text(digest.displayName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .lineLimit(1)
                Text(subtitleLine)
                    .font(.system(size: 11))
                    .foregroundStyle(MeetPalette.glassSecondaryInk)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button {
                sceneSheetPresented = true
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 11, weight: .semibold))
                    Text(shortSceneTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .foregroundStyle(tone.ink)
                .padding(.horizontal, 12)
                .frame(maxWidth: 122, minHeight: 36)
                .background(
                    Capsule().fill(tone.surface)
                )
                .overlay(
                    Capsule().fill(
                        LinearGradient(
                            colors: [MeetPalette.crayonSheen, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .clipShape(Capsule())
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(vm.modeState != .active || vm.isUpdatingScene)
            .opacity(vm.modeState == .active ? 1 : 0.6)
            .accessibilityIdentifier("meet-scene-button")
            .accessibilityLabel("场景：\(vm.scene.isEmpty ? "未定" : vm.scene)，点按切换")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(MeetPalette.glassChromeFill)
                LinearGradient(
                    colors: [MeetPalette.glassHighlight, Color.clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(edges: .top)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(
                colors: [Color.black.opacity(0.06), Color.clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 6)
            .offset(y: 6)
            .allowsHitTesting(false)
        }
    }

    private var subtitleLine: String {
        if vm.isTyping { return "对方正在输入…" }
        if !vm.note.isEmpty { return "便签 · \(vm.note)" }
        return vm.scene.isEmpty ? "场景 · 未定" : "场景 · \(vm.scene)"
    }

    private var shortSceneTitle: String {
        if vm.scene.isEmpty { return "选场景" }
        if let last = vm.scene.split(separator: "·").last {
            return String(last)
        }
        return vm.scene
    }

    private var entryFailedBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .semibold))
            Text("见面状态同步失败：\(vm.entryError ?? "请重试")")
                .font(.system(size: 12, weight: .medium))
                .lineLimit(2)
            Spacer(minLength: 6)
            Button {
                vm.retryEntry()
            } label: {
                Text("重试")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(Capsule().fill(MeetPalette.chipFill))
                    .clipShape(Capsule())
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("meet-entry-retry")
        }
        .foregroundStyle(MeetPalette.errorText)
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(MeetPalette.errorFill)
        )
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func handleBack() {
        guard vm.modeState != .exiting else { return }
        Task {
            let ok = await vm.requestExit()
            if ok { dismiss() }
        }
    }

    // MARK: 消息流

    private var messageArea: some View {
        GeometryReader { geometry in
            ScrollViewReader { proxy in
                ZStack {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if vm.isLoadingEarlier {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("加载更早的见面记录…")
                                        .font(.system(size: 11))
                                        .foregroundStyle(MeetPalette.glassSecondaryInk)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .meetGlassChrome(Capsule())
                                .padding(.vertical, 8)
                            }

                            ForEach(Array(vm.messages.enumerated()), id: \.element.id) { index, message in
                                VStack(spacing: 0) {
                                    if showsTimePill(at: index) {
                                        MeetTimePill(text: ChatTime.messageTime(from: message.ts))
                                    }

                                    if message.isSystem {
                                        MeetSystemBand(text: message.content)
                                            .id(message.id)
                                    } else {
                                        MeetMessageRow(
                                            message: message,
                                            digest: digest,
                                            tone: tone,
                                            maxBubbleWidth: maxBubbleWidth(for: geometry.size.width),
                                            onRequestDelete: { deleteTarget = $0 }
                                        )
                                        .id(message.id)
                                    }

                                    if message.seq > 0, let error = vm.errorBySeq[message.seq] {
                                        MeetErrorPill(error: error) {
                                            vm.retry(seq: message.seq)
                                        }
                                    }
                                }
                            }

                            if vm.isTyping {
                                MeetTypingRow(digest: digest, tone: tone)
                            }

                            Color.clear
                                .frame(height: 1)
                                .id(bottomAnchorID)
                        }
                        .padding(.horizontal, 12)
                        .padding(.top, 8)
                        .padding(.bottom, 6)
                        .background(
                            GeometryReader { contentGeometry in
                                Color.clear.preference(
                                    key: MeetScrollMetricsKey.self,
                                    value: MeetScrollMetrics(
                                        offset: contentGeometry.frame(in: .named("meet-scroll")).minY,
                                        contentHeight: contentGeometry.size.height
                                    )
                                )
                            }
                        )
                    }
                    .coordinateSpace(name: "meet-scroll")
                    .scrollDismissesKeyboard(.interactively)
                    .onPreferenceChange(MeetScrollMetricsKey.self) { metrics in
                        handleScrollMetrics(metrics, viewportHeight: geometry.size.height)
                    }
                    // initial:true 覆盖“进页已带本地缓存”的首屏(此前无缓存时靠异步加载触发)
                    .onChange(of: vm.messages.last?.id, initial: true) { _, _ in
                        guard let last = vm.messages.last else { return }
                        if !didInitialScroll {
                            didInitialScroll = true
                            scrollToBottom(proxy: proxy, animated: false)
                        } else if last.isUser || isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: vm.isTyping) { _, typing in
                        if typing && isNearBottom {
                            scrollToBottom(proxy: proxy, animated: true)
                        }
                    }
                    .onChange(of: vm.prependAnchor) { _, anchor in
                        guard let anchor else { return }
                        DispatchQueue.main.async {
                            proxy.scrollTo(anchor.seq, anchor: .top)
                        }
                    }
                    .onChange(of: inputFocused) { _, focused in
                        if focused { scrollToBottom(proxy: proxy, animated: true) }
                    }

                    stateOverlay

                    if vm.isSyncing {
                        HStack(spacing: 5) {
                            ProgressView()
                                .controlSize(.mini)
                                .tint(MeetPalette.glassSecondaryInk)
                            Text("同步中…")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(MeetPalette.glassSecondaryInk)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .meetGlassChrome(Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .padding(.top, 8)
                        .allowsHitTesting(false)
                        .accessibilityIdentifier("meet-sync-indicator")
                        .accessibilityLabel("同步中")
                    }
                }
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded { inputFocused = false }
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private var stateOverlay: some View {
        if vm.isInitialLoading && vm.messages.isEmpty {
            VStack(spacing: 12) {
                ProgressView()
                Text("加载见面记录…")
                    .font(.system(size: 13))
                    .foregroundStyle(MeetPalette.glassSecondaryInk)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .meetGlass(cornerRadius: 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .allowsHitTesting(false)
        } else if vm.loadFailed && vm.messages.isEmpty {
            VStack(spacing: 12) {
                Image(systemName: "wifi.exclamationmark")
                    .font(.system(size: 28, weight: .regular))
                    .foregroundStyle(MeetPalette.glassSecondaryInk)
                Text("见面记录加载失败")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                Button {
                    vm.resetForRetry()
                    runToken += 1
                } label: {
                    Text("重试")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(tone.actionInk)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background(Capsule().fill(tone.actionFill))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .meetGlass(cornerRadius: 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if vm.messages.isEmpty && !vm.isTyping {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(tone.surface)
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(tone.ink)
                }
                .frame(width: 56, height: 56)
                .overlay(Circle().fill(LinearGradient(colors: [MeetPalette.crayonSheen, Color.clear], startPoint: .topLeading, endPoint: .bottomTrailing)).clipShape(Circle()))

                Text(vm.hasMoreHistory ? "还没找到见面记录" : "还没开始见面")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(MeetPalette.inkPrimary)
                Text(vm.hasMoreHistory
                     ? "更早的记录里可能还有，继续翻翻看"
                     : "选个地方，和 \(digest.displayName) 待一会儿")
                    .font(.system(size: 13))
                    .foregroundStyle(MeetPalette.glassSecondaryInk)
                    .multilineTextAlignment(.center)

                if vm.isLoadingEarlier {
                    ProgressView()
                        .controlSize(.small)
                } else if vm.hasMoreHistory {
                    Button {
                        vm.requestLoadEarlier()
                    } label: {
                        Text("继续找更早的见面记录")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(MeetPalette.inkPrimary)
                            .padding(.horizontal, 16)
                            .frame(height: 44)
                            .meetGlassChrome(Capsule())
                    }
                    .buttonStyle(.plain)
                } else if vm.modeState == .active {
                    Button {
                        sceneSheetPresented = true
                    } label: {
                        Text("挑个场景")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tone.actionInk)
                            .padding(.horizontal, 18)
                            .frame(height: 44)
                            .background(Capsule().fill(tone.actionFill))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 26)
            .padding(.vertical, 24)
            .meetGlass(cornerRadius: 26)
            .padding(.horizontal, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func maxBubbleWidth(for width: CGFloat) -> CGFloat {
        let contentWidth = max(180, width - 24)
        let available = max(120, contentWidth - 42)
        return min(330, available)
    }

    private func showsTimePill(at index: Int) -> Bool {
        guard vm.messages.indices.contains(index) else { return false }
        let message = vm.messages[index]
        if index == 0 { return message.ts > 0 }
        return message.ts - vm.messages[index - 1].ts > 300
    }

    private func handleScrollMetrics(_ metrics: MeetScrollMetrics, viewportHeight: CGFloat) {
        let heightChanged = abs(metrics.contentHeight - lastContentHeight) > 0.5
        let offsetChanged = abs(metrics.offset - lastContentOffset) > 0.5
        lastContentHeight = metrics.contentHeight
        lastContentOffset = metrics.offset

        let distanceFromBottom = metrics.contentHeight + metrics.offset - viewportHeight
        let nearBottom = distanceFromBottom < 80
        if !(heightChanged && !offsetChanged && isNearBottom) {
            if isNearBottom != nearBottom {
                isNearBottom = nearBottom
            }
        }
        if metrics.offset < -100 {
            didScrollDownFromTop = true
        }
        guard didScrollDownFromTop,
              metrics.offset > -80,
              metrics.contentHeight > viewportHeight + 120,
              vm.hasMoreHistory,
              !vm.isLoadingEarlier,
              !vm.isInitialLoading,
              !vm.loadFailed else { return }
        didScrollDownFromTop = false
        vm.requestLoadEarlier()
    }

    private func scrollToBottom(proxy: ScrollViewProxy, animated: Bool) {
        isNearBottom = true
        DispatchQueue.main.async {
            if animated {
                withAnimation(.easeOut(duration: 0.18)) {
                    proxy.scrollTo(bottomAnchorID, anchor: .bottom)
                }
            } else {
                proxy.scrollTo(bottomAnchorID, anchor: .bottom)
            }
        }
    }

    // MARK: 输入栏

    private var trimmedInput: String {
        inputText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var inputDisabled: Bool {
        vm.modeState != .active
    }

    private var sendDisabled: Bool {
        trimmedInput.isEmpty || vm.isSending || vm.modeState != .active
    }

    private var inputPlaceholder: String {
        switch vm.modeState {
        case .enterFailed:
            return "见面状态未同步，先点上方重试"
        case .entering, .idle:
            return "正在同步见面状态…"
        case .exiting, .exited:
            return "正在回到隔屏…"
        case .active:
            return "说点什么…"
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 8) {
            TextField(
                "",
                text: $inputText,
                prompt: Text(inputPlaceholder).foregroundStyle(MeetPalette.glassSecondaryInk),
                axis: .vertical
            )
            .font(.system(size: 15.5))
            .foregroundStyle(MeetPalette.inkPrimary)
            .lineLimit(1...4)
            .textFieldStyle(.plain)
            .focused($inputFocused)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(minHeight: 44)
            .background {
                let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
                ZStack {
                    shape.fill(MeetPalette.fieldFill)
                    shape.fill(
                        LinearGradient(
                            colors: [MeetPalette.fieldSheen, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .disabled(inputDisabled)
            .opacity(inputDisabled ? 0.72 : 1)
            .accessibilityLabel("发消息")
            .accessibilityIdentifier("meet-input")

            Button {
                sendCurrentInput()
            } label: {
                Text("发送")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(tone.actionInk)
                    .padding(.horizontal, 16)
                    .frame(minWidth: 56, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(tone.actionFill)
                    )
                    .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
            }
            .buttonStyle(.plain)
            .disabled(sendDisabled)
            .opacity(sendDisabled ? 0.5 : 1)
            .accessibilityIdentifier("meet-send")
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background {
            ZStack {
                Rectangle().fill(.ultraThinMaterial)
                Rectangle().fill(MeetPalette.glassChromeFill)
                LinearGradient(
                    colors: [Color.clear, MeetPalette.glassHighlight],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }

    private func performDelete(_ message: ChatMessage) {
        vm.deleteMessage(seq: message.seq)
        vm.showToast("已从本地移除")
        deleteFeedback += 1
        deleteTarget = nil
    }

    private func sendCurrentInput() {
        let text = trimmedInput
        guard !text.isEmpty, !vm.isSending, vm.modeState == .active else { return }
        inputText = ""
        vm.send(text: text)
    }
}

// MARK: - 见面消息行/气泡组件

private func meetSeed(_ seq: Int, _ index: Int) -> UInt64 {
    UInt64(bitPattern: Int64(seq)) &* 0x9E3779B97F4A7C15 &+ UInt64(index + 1) &* 0x517CC1B727220A95
}

private struct MeetMessageRow: View {
    let message: ChatMessage
    let digest: ChatDigest
    let tone: MeetCharacterTone
    let maxBubbleWidth: CGFloat
    let onRequestDelete: (ChatMessage) -> Void

    /// 长按气泡菜单：原生 contextMenu + 破坏性红色「删除」(带垃圾桶图标)。
    @ViewBuilder
    private var deleteMenu: some View {
        Button(role: .destructive) {
            onRequestDelete(message)
        } label: {
            Label("删除", systemImage: "trash")
        }
    }

    var body: some View {
        Group {
            if message.isUser {
                userRow
            } else {
                assistantRow
            }
        }
        .padding(.vertical, 7)
    }

    // MARK: 用户

    private var userRow: some View {
        HStack(alignment: .top, spacing: 8) {
            userContent
                .contextMenu { deleteMenu }
            MeetAvatar(avatarPath: ChatService.userAvatarPath, name: "我", tone: MeetCast.userTone, size: 32)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    @ViewBuilder
    private var userContent: some View {
        if message.isImage {
            imageContent(isUser: true)
        } else if message.isVoice {
            voiceContent(isUser: true)
        } else {
            MeetCrayonBubble(tone: MeetCast.userTone, seed: meetSeed(message.seq, 0), cornerRadius: 18) {
                Text(message.content)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(MeetCast.userTone.ink)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
            .frame(maxWidth: maxBubbleWidth, alignment: .trailing)
        }
    }

    // MARK: 角色

    private var assistantRow: some View {
        HStack(alignment: .top, spacing: 8) {
            MeetAvatar(avatarPath: digest.avatar, name: digest.displayName, tone: tone, size: 34)
            VStack(alignment: .leading, spacing: 7) {
                nameTag
                assistantContent
                    .contextMenu { deleteMenu }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var nameTag: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(tone.accent)
                .frame(width: 6, height: 6)
            Text(digest.displayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(MeetPalette.glassSecondaryInk)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .meetGlassChrome(Capsule(), fill: MeetPalette.glassFill)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var assistantContent: some View {
        if message.isImage {
            imageContent(isUser: false)
        } else if message.isVoice {
            voiceContent(isUser: false)
        } else {
            let parts = MeetBubbleParser.parse(message.content)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(parts.enumerated()), id: \.offset) { index, part in
                    switch part.kind {
                    case .narration:
                        Text(part.text)
                            .font(.system(size: 14.5, weight: .regular))
                            .italic()
                            .foregroundStyle(MeetPalette.narrationInk)
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .meetGlass(cornerRadius: 18)
                            .frame(maxWidth: maxBubbleWidth, alignment: .leading)
                    case .say:
                        MeetCrayonBubble(tone: tone, seed: meetSeed(message.seq, index), cornerRadius: 16) {
                            Text(part.text)
                                .font(.system(size: 15.5, weight: .medium))
                                .foregroundStyle(tone.ink)
                                .lineSpacing(4)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                        }
                        .frame(maxWidth: maxBubbleWidth, alignment: .leading)
                    }
                }
            }
        }
    }

    // MARK: 图片 / 语音

    @ViewBuilder
    private func imageContent(isUser: Bool) -> some View {
        if let url = ChatService.assetURL(for: message.mediaPath) {
            AsyncImage(url: url, transaction: Transaction(animation: .none)) { phase in
                if let image = phase.image {
                    image.resizable()
                        .scaledToFit()
                        .frame(maxWidth: 200, maxHeight: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .shadow(color: MeetPalette.shadowAmbient, radius: 10, x: 0, y: 4)
                        .shadow(color: MeetPalette.shadowContact, radius: 2, x: 0, y: 1)
                } else {
                    imagePlaceholder
                }
            }
            .accessibilityLabel("图片")
        } else {
            imagePlaceholder
        }
    }

    private var imagePlaceholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(MeetPalette.glassFill)
            Image(systemName: "photo")
                .font(.system(size: 22))
                .foregroundStyle(MeetPalette.glassSecondaryInk)
        }
        .frame(width: 140, height: 140)
    }

    @ViewBuilder
    private func voiceContent(isUser: Bool) -> some View {
        let durationText: String = {
            if let dur = message.meta?.dur, dur > 0 { return "\(Int(dur.rounded()))″" }
            return ""
        }()
        if isUser {
            MeetCrayonBubble(tone: MeetCast.userTone, seed: meetSeed(message.seq, 0), cornerRadius: 18) {
                voiceLabel(foreground: MeetCast.userTone.ink, duration: durationText)
            }
            .frame(maxWidth: maxBubbleWidth, alignment: .trailing)
        } else {
            voiceLabel(foreground: MeetPalette.glassSecondaryInk, duration: durationText)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .meetGlass(cornerRadius: 18)
                .frame(maxWidth: maxBubbleWidth, alignment: .leading)
        }
    }

    private func voiceLabel(foreground: Color, duration: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform")
                .font(.system(size: 14, weight: .semibold))
            Text("语音消息")
                .font(.system(size: 14, weight: .medium))
            if !duration.isEmpty {
                Text(duration)
                    .font(.system(size: 12))
            }
        }
        .foregroundStyle(foreground)
        .accessibilityLabel("语音消息\(duration.isEmpty ? "" : " \(duration)")")
    }
}

private struct MeetSystemBand: View {
    let text: String

    var body: some View {
        HStack {
            Spacer(minLength: 24)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(MeetPalette.glassSecondaryInk)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .meetGlassChrome(RoundedRectangle(cornerRadius: 16, style: .continuous))
            Spacer(minLength: 24)
        }
        .padding(.vertical, 10)
    }
}

private struct MeetTypingRow: View {
    let digest: ChatDigest
    let tone: MeetCharacterTone
    @State private var pulse = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            MeetAvatar(avatarPath: digest.avatar, name: digest.displayName, tone: tone, size: 34)
            Text("对方正在输入…")
                .font(.system(size: 14))
                .foregroundStyle(MeetPalette.glassSecondaryInk)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .meetGlass(cornerRadius: 18)
                .opacity(pulse ? 0.5 : 1.0)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.7).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 7)
    }
}

private struct MeetTimePill: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(MeetPalette.glassSecondaryInk)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .meetGlassChrome(Capsule(), fill: MeetPalette.glassFill)
            .padding(.vertical, 10)
    }
}

private struct MeetErrorPill: View {
    let error: String
    let onTap: () -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 30)
            Button(action: onTap) {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .semibold))
                    Text("\(error) · 点击重试")
                        .font(.system(size: 12, weight: .medium))
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                }
                .foregroundStyle(MeetPalette.errorText)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(MeetPalette.errorFill)
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Spacer(minLength: 30)
        }
        .padding(.vertical, 2)
    }
}
