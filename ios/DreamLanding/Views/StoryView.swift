import SwiftUI

// MARK: - 配色与封面(奶油莫兰迪书架 + 磨玻璃卡片；全部动态色，适配深色模式)

/// 单本书的莫兰迪封面色板(浅色/深色成对定义；文字、进度条、徽标共享同一色系，避免灰字压在彩色上)
private struct StoryCoverTone {
    let top: Color
    let bottom: Color
    let ink: Color
    let accent: Color
    let chipFill: Color
    let wash: Color
    let actionFill: Color
    let actionForeground: Color
    let actionShadow: Color
}

private enum StoryPalette {
    // MARK: 奶油画布与文字
    static let canvas = dynamic(light: 0xF7F2E8, dark: 0x171512)
    static let inkPrimary = dynamic(light: 0x25221F, dark: 0xF0EBE0)
    static let inkSecondary = dynamic(light: 0x6A6156, dark: 0xBDB4A8)

    // MARK: 磨玻璃与柔和阴影
    static let glassTint = dynamic(
        light: UIColor(white: 1, alpha: 0.18),
        dark: UIColor(white: 1, alpha: 0.04)
    )
    static let glassHighlight = dynamic(
        light: UIColor(white: 1, alpha: 0.22),
        dark: UIColor(white: 1, alpha: 0.05)
    )
    static let shadowAmbient = dynamic(
        light: UIColor(red: 0.29, green: 0.22, blue: 0.16, alpha: 0.12),
        dark: UIColor(white: 0, alpha: 0.30)
    )
    static let shadowContact = dynamic(
        light: UIColor(red: 0.18, green: 0.13, blue: 0.09, alpha: 0.06),
        dark: UIColor(white: 0, alpha: 0.24)
    )
    static let neutralChipFill = dynamic(
        light: UIColor(white: 1, alpha: 0.55),
        dark: UIColor(white: 1, alpha: 0.08)
    )

    // MARK: 奶油画布上的环境光晕
    static let glowRose = dynamic(light: 0xEAC9C3, dark: 0x6E4A47)
    static let glowBlue = dynamic(light: 0xC9D7DF, dark: 0x445A67)
    static let glowOat = dynamic(light: 0xEAD9C0, dark: 0x6A5641)

    // MARK: 状态卡片的中性主按钮
    static let neutralActionFill = dynamic(light: 0x5E4A38, dark: 0xE5D5BE)
    static let neutralActionForeground = dynamic(light: 0xFBF3EA, dark: 0x2E2318)

    // MARK: 封面莫兰迪五色(按书架顺序循环分配；近邻色相区分，整体低饱和暖调)
    static let coverCount = 5

    private static let coverTones: [StoryCoverTone] = [
        // 灰粉
        makeTone(
            lightTop: 0xE8C6C0, lightBottom: 0xD2A59F, lightInk: 0x5A3A37,
            darkTop: 0x7B5652, darkBottom: 0x5C3D39, darkInk: 0xF7E8E3,
            lightAccent: 0x8A4A46, darkAccent: 0xE7B4AE,
            darkActionForeground: 0x3A211E
        ),
        // 燕麦
        makeTone(
            lightTop: 0xEDE2CF, lightBottom: 0xDCC8AC, lightInk: 0x4E3E2E,
            darkTop: 0x76634F, darkBottom: 0x574737, darkInk: 0xF6ECDE,
            lightAccent: 0x75552C, darkAccent: 0xE3C9A2,
            darkActionForeground: 0x33261A
        ),
        // 灰绿
        makeTone(
            lightTop: 0xCED8C7, lightBottom: 0xADBCA4, lightInk: 0x384533,
            darkTop: 0x5E6E59, darkBottom: 0x455440, darkInk: 0xEBF0E6,
            lightAccent: 0x475F42, darkAccent: 0xB2C9A9,
            darkActionForeground: 0x22301F
        ),
        // 灰蓝
        makeTone(
            lightTop: 0xCBD6DE, lightBottom: 0xA9BBC8, lightInk: 0x33414C,
            darkTop: 0x576975, darkBottom: 0x3F505B, darkInk: 0xE9F0F4,
            lightAccent: 0x405A6C, darkAccent: 0xABC3D2,
            darkActionForeground: 0x1E2C36
        ),
        // 驼色
        makeTone(
            lightTop: 0xE6CDB0, lightBottom: 0xCDAE89, lightInk: 0x543C26,
            darkTop: 0x7A6248, darkBottom: 0x5C4733, darkInk: 0xF6EADA,
            lightAccent: 0x79522A, darkAccent: 0xDFBC93,
            darkActionForeground: 0x2E2115
        )
    ]

    static func cover(_ index: Int) -> StoryCoverTone {
        let count = coverTones.count
        return coverTones[((index % count) + count) % count]
    }

    // 语义色独立定义(不随封面五色顺序变化)：连载中=灰绿，加载失败=灰蓝，空态=燕麦
    static let statusActive = dynamic(light: 0x475F42, dark: 0xB2C9A9)
    static let statusActiveFill = dynamic(
        light: hex(0x475F42, alpha: 0.12),
        dark: hex(0xB2C9A9, alpha: 0.22)
    )
    static let stateErrorTint = dynamic(light: 0xCBD6DE, dark: 0x576975)
    static let stateEmptyTint = dynamic(light: 0xEDE2CF, dark: 0x76634F)

    // MARK: 阅读器纸张(本轮保持原有正文配色)
    /// 阅读器纸张底色：暖米黄护眼(浅色) / 暖墨黑(深色)
    static let readerBackground = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.086, green: 0.082, blue: 0.074, alpha: 1.0)
            : UIColor(red: 0.965, green: 0.945, blue: 0.902, alpha: 1.0)
    })

    static let readerText = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.902, green: 0.878, blue: 0.835, alpha: 1.0)
            : UIColor(red: 0.173, green: 0.157, blue: 0.137, alpha: 1.0)
    })

    static let readerSecondary = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.62, green: 0.59, blue: 0.54, alpha: 1.0)
            : UIColor(red: 0.48, green: 0.44, blue: 0.38, alpha: 1.0)
    })

    static let readerDivider = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.10)
            : UIColor(white: 0.0, alpha: 0.08)
    })

    static let readerButtonFill = Color(UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(white: 1.0, alpha: 0.08)
            : UIColor(white: 0.0, alpha: 0.05)
    })

    // MARK: 色板构造
    private static func makeTone(
        lightTop: UInt32, lightBottom: UInt32, lightInk: UInt32,
        darkTop: UInt32, darkBottom: UInt32, darkInk: UInt32,
        lightAccent: UInt32, darkAccent: UInt32,
        darkActionForeground: UInt32
    ) -> StoryCoverTone {
        let lightChip = hex(lightAccent, alpha: 0.12)
        let darkChip = hex(darkAccent, alpha: 0.22)
        let lightWash = hex(lightAccent, alpha: 0.055)
        let darkWash = hex(darkAccent, alpha: 0.12)
        let lightActionShadow = hex(lightAccent, alpha: 0.26)
        let darkActionShadow = UIColor(red: 0.10, green: 0.07, blue: 0.05, alpha: 0.32)
        return StoryCoverTone(
            top: dynamic(light: lightTop, dark: darkTop),
            bottom: dynamic(light: lightBottom, dark: darkBottom),
            ink: dynamic(light: lightInk, dark: darkInk),
            accent: dynamic(light: lightAccent, dark: darkAccent),
            chipFill: dynamic(light: lightChip, dark: darkChip),
            wash: dynamic(light: lightWash, dark: darkWash),
            actionFill: dynamic(light: lightAccent, dark: darkAccent),
            actionForeground: dynamic(light: 0xFBF3EA, dark: darkActionForeground),
            actionShadow: dynamic(light: lightActionShadow, dark: darkActionShadow)
        )
    }

    private static func hex(_ value: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        dynamic(light: hex(light), dark: hex(dark))
    }

    private static func dynamic(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

private enum StoryCoverStyle {
    /// 稳定哈希(不依赖 Swift 进程随机 hashValue)：书名 → 封面莫兰迪色索引兜底
    static func fallbackIndex(for title: String) -> Int {
        var hash: UInt64 = 5381
        for scalar in title.unicodeScalars {
            hash = (hash &* 33) &+ UInt64(scalar.value)
        }
        return Int(hash % UInt64(StoryPalette.coverCount))
    }

    /// 封面大字：书名第一个字母/汉字(跳过书名号等符号)
    static func initial(for title: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        for character in trimmed where character.isLetter || character.isNumber {
            return String(character)
        }
        if let first = trimmed.first { return String(first) }
        return "书"
    }
}

private extension StoryCast {
    static func color(for slug: String?) -> Color {
        switch (slug ?? "").lowercased() {
        case "xiazhou": return DreamTheme.bentoOrange
        case "shenxinghui": return DreamTheme.bentoBlue
        case "qinche": return DreamTheme.bentoLilac
        case "lishen": return DreamTheme.bentoMint
        case "qiyu": return DreamTheme.bentoPink
        default: return DreamTheme.softSurface
        }
    }
}

// MARK: - 程序化封面(后端无封面图字段：书名首字 + 莫兰迪成对渐变，色板按书架顺序分配、书名哈希兜底)

private struct StoryCover: View {
    let title: String
    let paletteIndex: Int
    @Environment(\.colorScheme) private var colorScheme

    private var tone: StoryCoverTone { StoryPalette.cover(paletteIndex) }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(colors: [tone.top, tone.bottom], startPoint: .topLeading, endPoint: .bottomTrailing)

                Circle()
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.24))
                    .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                    .offset(x: proxy.size.width * 0.36, y: -proxy.size.height * 0.32)

                Circle()
                    .stroke(tone.ink.opacity(colorScheme == .dark ? 0.16 : 0.12), lineWidth: 1)
                    .frame(width: proxy.size.width * 0.62, height: proxy.size.width * 0.62)
                    .offset(x: -proxy.size.width * 0.30, y: proxy.size.height * 0.32)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(tone.ink.opacity(colorScheme == .dark ? 0.16 : 0.09))
                        .frame(width: max(4, proxy.size.width * 0.055))
                    Spacer(minLength: 0)
                }

                Text(StoryCoverStyle.initial(for: title))
                    .font(.system(size: max(20, proxy.size.width * 0.44), weight: .bold, design: .rounded))
                    .foregroundStyle(tone.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 8)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: StoryPalette.shadowAmbient, radius: 10, x: 0, y: 5)
        .shadow(color: StoryPalette.shadowContact, radius: 2, x: 0, y: 1)
        .accessibilityHidden(true)
    }
}

// MARK: - 磨玻璃卡片 / 轻量玻璃控件 / 奶油画布

private struct StoryGlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 26
    var accentTint: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(StoryPalette.glassTint)
                    if let accentTint {
                        shape.fill(accentTint)
                    }
                    shape.fill(
                        LinearGradient(
                            colors: [StoryPalette.glassHighlight, Color.clear],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
            }
            .clipShape(shape)
            .shadow(color: StoryPalette.shadowAmbient, radius: 18, x: 0, y: 10)
            .shadow(color: StoryPalette.shadowContact, radius: 3, x: 0, y: 1.5)
    }
}

private struct StoryGlassChromeModifier<S: Shape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(StoryPalette.glassTint)
                }
            }
            .clipShape(shape)
            .shadow(color: StoryPalette.shadowAmbient, radius: 8, x: 0, y: 3)
            .shadow(color: StoryPalette.shadowContact, radius: 1.5, x: 0, y: 0.8)
    }
}

private extension View {
    func storyGlassCard(cornerRadius: CGFloat = 26, accentTint: Color? = nil) -> some View {
        modifier(StoryGlassCardModifier(cornerRadius: cornerRadius, accentTint: accentTint))
    }

    func storyGlassChrome<S: Shape>(_ shape: S) -> some View {
        modifier(StoryGlassChromeModifier(shape: shape))
    }
}

private struct StoryCanvasBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            StoryPalette.canvas
            GeometryReader { proxy in
                ZStack {
                    Circle()
                        .fill(StoryPalette.glowRose)
                        .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                        .blur(radius: 78)
                        .offset(x: -proxy.size.width * 0.30, y: -proxy.size.height * 0.12)
                    Circle()
                        .fill(StoryPalette.glowBlue)
                        .frame(width: proxy.size.width * 0.92, height: proxy.size.width * 0.92)
                        .blur(radius: 88)
                        .offset(x: proxy.size.width * 0.46, y: proxy.size.height * 0.12)
                    Circle()
                        .fill(StoryPalette.glowOat)
                        .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                        .blur(radius: 96)
                        .offset(x: -proxy.size.width * 0.10, y: proxy.size.height * 0.66)
                }
                .opacity(colorScheme == .dark ? 0.42 : 0.58)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - 通用顶栏 / 状态卡片 / 图标按钮

private struct StoryTopBar<Trailing: View>: View {
    let title: String
    var subtitle: String?
    var showsBack: Bool
    let onBack: () -> Void
    let trailing: () -> Trailing

    init(title: String, subtitle: String? = nil, showsBack: Bool = true,
         onBack: @escaping () -> Void, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.subtitle = subtitle
        self.showsBack = showsBack
        self.onBack = onBack
        self.trailing = trailing
    }

    var body: some View {
        ZStack {
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(StoryPalette.inkPrimary)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(StoryPalette.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, 94)

            HStack(spacing: 0) {
                if showsBack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.bold))
                            Text("返回")
                                .font(.subheadline.weight(.semibold))
                        }
                        .foregroundStyle(StoryPalette.inkPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .storyGlassChrome(Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("story-back")
                } else {
                    Color.clear.frame(width: 44, height: 1)
                }
                Spacer(minLength: 8)
                trailing()
                    .frame(minWidth: 64, alignment: .trailing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
    }
}

private struct StoryIconButton: View {
    let systemName: String
    let label: String
    var identifier: String?
    var isBusy: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(StoryPalette.inkPrimary)
                .frame(width: 40, height: 40)
                .storyGlassChrome(Circle())
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
                .opacity(isBusy ? 0.45 : 1)
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier ?? label)
    }
}

private struct StoryStateCard: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?
    var tint: Color = StoryPalette.stateErrorTint

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint)
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(StoryPalette.inkPrimary)
            }
            .frame(width: 64, height: 64)
            .shadow(color: StoryPalette.shadowContact, radius: 4, x: 0, y: 2)

            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(StoryPalette.inkPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(StoryPalette.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(StoryPalette.neutralActionForeground)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 11)
                        .frame(minHeight: 44)
                        .background(StoryPalette.neutralActionFill, in: Capsule())
                        .shadow(color: StoryPalette.shadowAmbient, radius: 10, x: 0, y: 5)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("story-retry")
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .frame(maxWidth: .infinity)
        .storyGlassCard(cornerRadius: 26)
    }
}

private struct StoryLoadingCard: View {
    let title: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(StoryPalette.inkSecondary)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(StoryPalette.inkSecondary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .storyGlassCard(cornerRadius: 26)
    }
}

// MARK: - 书架 ViewModel

@MainActor
private final class StoryShelfViewModel: ObservableObject {
    @Published var books: [StoryBook] = []
    @Published var isLoading = false
    @Published var loadFailed = false
    /// 首次请求是否已有结果：避免 .task 启动前先闪一帧“书架还空着”
    @Published private(set) var hasLoadedOnce = false
    @Published private(set) var isSyncing = false

    private var didLoad = false

    init() {
        // 进页先秒显书架缓存，再由 .task 后台拉云端替换
        let cached = CacheStore.loadStories()
        if !cached.isEmpty {
            books = cached
            hasLoadedOnce = true
            isSyncing = true
        }
    }

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true
        await load()
        if books.isEmpty && loadFailed { didLoad = false }
    }

    func refresh() async {
        didLoad = true
        await load(force: true)
    }

    /// S5 慢档轮询入口(15s，由统一调度器驱动；进入/回前台立即触发一次)。
    func syncFromScheduler() async {
        if !didLoad {
            await loadIfNeeded()
        } else {
            await load(force: false)
        }
    }

    private func load(force: Bool = false) async {
        guard !isLoading else { return }
        isLoading = true
        defer {
            isLoading = false
            isSyncing = false
            hasLoadedOnce = true
        }
        guard let list = await SyncScheduler.shared.fetchStories(force: force) else {
            // 静默降级：联网失败不弹窗；空书架显示占位 + 重试，已有缓存/列表保留旧数据
            if Task.isCancelled { return }
            if books.isEmpty { loadFailed = true }
            return
        }
        guard !Task.isCancelled else { return }
        books = list
        loadFailed = false
        CacheStore.saveStories(list)
    }
}

// MARK: - 书架卡片

private struct StoryBookCard: View {
    let book: StoryBook
    let paletteIndex: Int
    let progress: StoryProgress?
    let onOpenBook: () -> Void
    let onOpenDirectory: () -> Void

    private var tone: StoryCoverTone { StoryPalette.cover(paletteIndex) }

    private var updateText: String {
        guard book.lastChapterAt != nil else { return "未开笔" }
        let relative = StoryTime.relativeUpdate(from: book.lastChapterAt)
        return relative == "未开笔" ? relative : relative + "更新"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onOpenBook) {
                VStack(alignment: .leading, spacing: 8) {
                    ZStack(alignment: .bottom) {
                        StoryCover(title: book.title, paletteIndex: paletteIndex)
                            .aspectRatio(3.0 / 4.0, contentMode: .fit)
                        if let progress, book.displayChapterCount > 0 {
                            progressBar(progress)
                        }
                    }
                    Text(book.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(StoryPalette.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("story-book-\(book.id)")
            .accessibilityLabel("\(book.title)，\(book.displayChapterCount) 章，\(updateText)")

            (Text("\(book.displayChapterCount) 章")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(StoryPalette.inkPrimary)
             + Text(" · \(updateText)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(StoryPalette.inkSecondary))
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            HStack(spacing: 6) {
                if let progress {
                    Text("读到第\(progress.chapterIdx)章")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(tone.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(tone.chipFill, in: Capsule())
                } else {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(book.enabled ? StoryPalette.statusActive : StoryPalette.inkSecondary.opacity(0.55))
                            .frame(width: 6, height: 6)
                        Text(book.enabled ? "连载中" : "已停更")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StoryPalette.inkSecondary)
                    }
                }
                Spacer(minLength: 2)
                Button(action: onOpenDirectory) {
                    Text("目录")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(tone.accent)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(tone.chipFill, in: Capsule())
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(book.title) 目录")
                .accessibilityIdentifier("story-book-\(book.id)-directory")
            }
        }
    }

    @ViewBuilder
    private func progressBar(_ progress: StoryProgress) -> some View {
        let total = max(book.displayChapterCount, 1)
        let ratio = min(max(Double(progress.chapterIdx) / Double(total), 0.04), 1.0)
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(tone.ink.opacity(0.20))
                Capsule().fill(tone.ink.opacity(0.88))
                    .frame(width: max(6, proxy.size.width * ratio))
            }
        }
        .frame(height: 3)
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }
}

// MARK: - 书架 → 目录 → 阅读器 内部路由

private enum StoryScreen: Equatable {
    case shelf
    case directory(StoryBook)
    case reader(StoryBook, Int?, [StoryChapterSummary]?)
}

// MARK: - 故事书架根视图(替代 GaiaNavigation 中 stories 占位)

struct StoryShelfView: View {
    var showsBack: Bool = true
    @Environment(\.dismiss) private var dismiss
    @StateObject private var model = StoryShelfViewModel()
    @StateObject private var progressStore = StoryProgressStore()
    @State private var screen: StoryScreen = .shelf
    @State private var readerReturnScreen: StoryScreen = .shelf
    @State private var detailCache: [Int: StoryBook] = [:]

    init(showsBack: Bool = true) {
        self.showsBack = showsBack
    }

    var body: some View {
        ZStack {
            switch screen {
            case .shelf:
                shelfContent
                    .transition(.opacity)
            case .directory(let book):
                StoryDirectoryView(
                    book: book,
                    paletteIndex: paletteIndex(for: book),
                    cachedDetail: detailCache[book.id],
                    progressStore: progressStore,
                    onBack: { screen = .shelf },
                    onLoaded: { detail in detailCache[detail.id] = detail },
                    onOpenChapter: { chapters, chapterId in
                        readerReturnScreen = .directory(book)
                        screen = .reader(book, chapterId, chapters)
                    }
                )
                .transition(.opacity)
            case .reader(let book, let initialChapterId, let preloadedChapters):
                StoryReaderHostView(
                    book: book,
                    paletteIndex: paletteIndex(for: book),
                    initialChapterId: initialChapterId,
                    preloadedChapters: preloadedChapters,
                    progressStore: progressStore,
                    onBack: { screen = readerReturnScreen },
                    onOpenDirectory: { screen = .directory(book) }
                )
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: screen)
        .toolbar(.hidden, for: .navigationBar)
    }

    /// 与书架顺序一一对应，保证相邻书封面落在不同莫兰迪色；兜底按书名稳定哈希。
    private func paletteIndex(for book: StoryBook) -> Int {
        if let index = model.books.firstIndex(where: { $0.id == book.id }) {
            return index
        }
        return StoryCoverStyle.fallbackIndex(for: book.title)
    }

    /// 点书：读过 → 直接跳回上次章节；还没读过 → 进目录。
    private func openBook(_ book: StoryBook) {
        if let saved = progressStore.entry(for: book.id) {
            // 已有目录缓存(内存或本地缓存)时直接带入，弱网也能续读；缓存为空则按需重新拉详情
            if detailCache[book.id] == nil, let cached = CacheStore.loadStoryDetail(id: book.id) {
                detailCache[book.id] = cached
            }
            let cached = detailCache[book.id]?.chapterList
            let preloaded = (cached?.isEmpty == false) ? cached : nil
            readerReturnScreen = .shelf
            screen = .reader(book, saved.chapterId, preloaded)
        } else {
            screen = .directory(book)
        }
    }

    private func openDirectory(_ book: StoryBook) {
        screen = .directory(book)
    }

    // MARK: 书架页

    private var shelfContent: some View {
        ZStack {
            StoryCanvasBackground()
            VStack(spacing: 0) {
                StoryTopBar(title: "我们的故事", subtitle: nil, showsBack: showsBack, onBack: { dismiss() }) {
                    StoryIconButton(
                        systemName: "arrow.clockwise",
                        label: "刷新书架",
                        identifier: "story-shelf-refresh",
                        isBusy: model.isLoading
                    ) {
                        Task { await model.refresh() }
                    }
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        shelfHeader
                        shelfBody
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 32)
                }
                .refreshable { await model.refresh() }
            }
        }
        .task {
            await SyncScheduler.shared.runPeriodicJob(tier: .slow, module: .stories) {
                await model.syncFromScheduler()
            }
        }
    }

    private var shelfHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("书架")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(StoryPalette.inkPrimary)
            Text(model.books.isEmpty ? "他们的笔迹，都在这里" : "共 \(model.books.count) 部 · 与家园云端同步")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(StoryPalette.inkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }

    @ViewBuilder
    private var shelfBody: some View {
        if model.books.isEmpty && (model.isLoading || !model.hasLoadedOnce) {
            StoryLoadingCard(title: "正在整理书架…")
                .padding(.top, 20)
        } else if model.loadFailed && model.books.isEmpty {
            StoryStateCard(
                icon: "wifi.exclamationmark",
                title: "书架暂时没连上",
                message: "检查一下网络，再翻一次书架。",
                actionTitle: "重试",
                action: { Task { await model.refresh() } },
                tint: StoryPalette.stateErrorTint
            )
            .padding(.top, 12)
        } else if model.books.isEmpty {
            StoryStateCard(
                icon: "books.vertical",
                title: "书架还空着",
                message: "等第一部故事写下来，这里就会亮起来。",
                actionTitle: "刷新",
                action: { Task { await model.refresh() } },
                tint: StoryPalette.stateEmptyTint
            )
            .padding(.top, 12)
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 132), spacing: 16, alignment: .top)],
                alignment: .leading,
                spacing: 24
            ) {
                ForEach(Array(model.books.enumerated()), id: \.element.id) { index, book in
                    StoryBookCard(
                        book: book,
                        paletteIndex: index,
                        progress: progressStore.entry(for: book.id),
                        onOpenBook: { openBook(book) },
                        onOpenDirectory: { openDirectory(book) }
                    )
                }
            }
            .padding(.top, 4)

            Text("— 我们的故事 · 共 \(model.books.count) 部 —")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(StoryPalette.inkSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }
}

// MARK: - 目录页

private struct StoryDirectoryView: View {
    let book: StoryBook
    let paletteIndex: Int
    @ObservedObject var progressStore: StoryProgressStore
    let onBack: () -> Void
    let onLoaded: (StoryBook) -> Void
    let onOpenChapter: ([StoryChapterSummary], Int?) -> Void

    @State private var detail: StoryBook?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var didLoad = false

    init(book: StoryBook, paletteIndex: Int, cachedDetail: StoryBook?, progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onLoaded: @escaping (StoryBook) -> Void,
         onOpenChapter: @escaping ([StoryChapterSummary], Int?) -> Void) {
        self.book = book
        self.paletteIndex = paletteIndex
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onLoaded = onLoaded
        self.onOpenChapter = onOpenChapter
        // 无内存目录时先显本地详情缓存(含目录)，.task 再后台刷新
        let resolvedDetail = cachedDetail ?? CacheStore.loadStoryDetail(id: book.id)
        _detail = State(initialValue: resolvedDetail)
    }

    /// 只展示 kind=='chapter' 的正文(过滤 master_note 主人纸条)，按 idx 排序。
    private var chapters: [StoryChapterSummary] { detail?.chapterList ?? [] }
    private var savedProgress: StoryProgress? { progressStore.entry(for: book.id) }
    private var tone: StoryCoverTone { StoryPalette.cover(paletteIndex) }

    private var savedChapterId: Int? {
        guard let saved = savedProgress,
              chapters.contains(where: { $0.id == saved.chapterId }) else { return nil }
        return saved.chapterId
    }

    private var displayChapterCount: Int {
        detail != nil ? chapters.count : book.displayChapterCount
    }

    private var updateLabel: String {
        let raw = detail?.lastChapterAt ?? book.lastChapterAt
        guard let raw, StoryTime.date(from: raw) != nil else { return "未开笔" }
        return "更新于 \(StoryTime.relativeUpdate(from: raw))"
    }

    private var continueTitle: String {
        if let saved = savedProgress, chapters.contains(where: { $0.id == saved.chapterId }) {
            return "继续阅读 · 第\(saved.chapterIdx)章"
        }
        return "开始阅读 · 第\(chapters.first?.idx ?? 1)章"
    }

    var body: some View {
        ScrollViewReader { proxy in
            ZStack {
                StoryCanvasBackground()
                VStack(spacing: 0) {
                    StoryTopBar(title: "目录", subtitle: book.title, showsBack: true, onBack: onBack) {
                        Color.clear.frame(width: 1, height: 1)
                    }
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            headerCard
                            directoryBody(proxy: proxy)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 32)
                    }
                    .refreshable { await reload(proxy: proxy) }
                }
            }
            .task { await loadIfNeeded(proxy: proxy) }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                StoryCover(title: book.title, paletteIndex: paletteIndex)
                    .frame(width: 66, height: 88)

                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(StoryPalette.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    let castText = book.cast.map { StoryCast.name(for: $0) }.joined(separator: " · ")
                    if !castText.isEmpty {
                        Text(castText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(StoryPalette.inkSecondary)
                            .lineLimit(2)
                    }

                    metaPills
                }
                Spacer(minLength: 0)
            }

            if !chapters.isEmpty {
                continueButton
            }
        }
        .padding(16)
        .storyGlassCard(cornerRadius: 28)
    }

    private var metaPills: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 6) {
                countPill
                updatePill
                statusPill
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    countPill
                    statusPill
                }
                updatePill
            }
        }
    }

    private var countPill: some View {
        Text("\(displayChapterCount) 章")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(tone.accent)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(tone.chipFill, in: Capsule())
    }

    private var updatePill: some View {
        Text(updateLabel)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(StoryPalette.inkSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(StoryPalette.neutralChipFill, in: Capsule())
    }

    private var statusPill: some View {
        let active = book.enabled
        return Text(active ? "连载中" : "已停更")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(active ? StoryPalette.statusActive : StoryPalette.inkSecondary)
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(active ? StoryPalette.statusActiveFill : StoryPalette.neutralChipFill, in: Capsule())
    }

    private var continueButton: some View {
        Button {
            onOpenChapter(chapters, savedChapterId ?? chapters.first?.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "book.fill")
                    .font(.system(size: 13, weight: .semibold))
                Text(continueTitle)
                    .font(.system(size: 14.5, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .opacity(0.9)
            }
            .foregroundStyle(tone.actionForeground)
            .padding(.horizontal, 16)
            .frame(height: 46)
            .frame(maxWidth: .infinity)
            .background(tone.actionFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: tone.actionShadow, radius: 12, x: 0, y: 6)
            .shadow(color: StoryPalette.shadowContact, radius: 1.5, x: 0, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("story-continue-reading")
        .accessibilityLabel(continueTitle)
    }

    @ViewBuilder
    private func directoryBody(proxy: ScrollViewProxy) -> some View {
        if detail == nil && (isLoading || !didLoad) {
            StoryLoadingCard(title: "正在打开目录…")
                .padding(.top, 4)
        } else if loadFailed && detail == nil {
            StoryStateCard(
                icon: "wifi.exclamationmark",
                title: "目录没加载出来",
                message: "故事还在云端，检查网络后再试一次。",
                actionTitle: "重试",
                action: { Task { await reload(proxy: proxy) } },
                tint: StoryPalette.stateErrorTint
            )
        } else if chapters.isEmpty {
            StoryStateCard(
                icon: "text.book.closed",
                title: "第一章还在路上",
                message: "等角色写下第一笔，目录就会出现在这里。",
                actionTitle: "刷新",
                action: { Task { await reload(proxy: proxy) } },
                tint: StoryPalette.stateEmptyTint
            )
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("章节目录")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(StoryPalette.inkPrimary)
                    Spacer()
                    Text("共 \(chapters.count) 章")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(StoryPalette.inkSecondary)
                }
                .padding(.horizontal, 4)

                LazyVStack(spacing: 10) {
                    ForEach(chapters) { chapter in
                        StoryChapterRow(
                            chapter: chapter,
                            isLastRead: savedProgress?.chapterId == chapter.id,
                            tone: tone,
                            onTap: { onOpenChapter(chapters, chapter.id) }
                        )
                        .id("story-chapter-\(chapter.id)")
                    }
                }
            }
            .padding(.top, 2)
        }
    }

    private func loadIfNeeded(proxy: ScrollViewProxy) async {
        guard !didLoad else { return }
        didLoad = true
        if detail != nil {
            scrollToSavedIfNeeded(proxy: proxy)
        }
        await fetch(proxy: proxy)
    }

    private func reload(proxy: ScrollViewProxy) async {
        didLoad = true
        await fetch(proxy: proxy)
    }

    private func fetch(proxy: ScrollViewProxy) async {
        guard !isLoading else { return }
        isLoading = true
        if detail == nil { loadFailed = false }
        defer { isLoading = false }
        do {
            let fetched = try await StoryService.fetchStory(id: book.id)
            guard !Task.isCancelled, fetched.id == book.id else { return }
            detail = fetched
            loadFailed = false
            CacheStore.saveStoryDetail(fetched)
            onLoaded(fetched)
            scrollToSavedIfNeeded(proxy: proxy)
        } catch {
            // 静默降级：已有缓存目录则保留；首次失败显示占位 + 重试
            if detail == nil { loadFailed = true }
        }
    }

    private func scrollToSavedIfNeeded(proxy: ScrollViewProxy) {
        guard let saved = progressStore.entry(for: book.id),
              chapters.contains(where: { $0.id == saved.chapterId }) else { return }
        let anchor = "story-chapter-\(saved.chapterId)"
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 180_000_000)
            withAnimation(.easeInOut(duration: 0.25)) {
                proxy.scrollTo(anchor, anchor: .center)
            }
        }
    }
}

private struct StoryChapterRow: View {
    let chapter: StoryChapterSummary
    let isLastRead: Bool
    let tone: StoryCoverTone
    let onTap: () -> Void

    private var authorName: String { StoryCast.name(for: chapter.authorSlug) }
    private var authorTint: Color { StoryCast.color(for: chapter.authorSlug) }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .fill(isLastRead ? tone.actionFill : tone.chipFill)
                    Text(StoryFormat.chapterNumber(chapter.idx))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(isLastRead ? tone.actionForeground : tone.accent)
                }
                .frame(width: 36, height: 36)

                VStack(alignment: .leading, spacing: 7) {
                    Text(chapter.displayTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(StoryPalette.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text(authorName)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(StoryPalette.inkPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(authorTint, in: Capsule())
                        Text(StoryFormat.wordCount(chapter.chars))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(StoryPalette.inkSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        if isLastRead {
                            Text("上次读到")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(tone.accent)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(tone.chipFill, in: Capsule())
                                .fixedSize()
                        }
                    }
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .storyGlassCard(cornerRadius: 22, accentTint: isLastRead ? tone.wash : nil)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("story-chapter-\(chapter.id)")
        .accessibilityLabel("第\(chapter.idx)章 \(chapter.displayTitle)，\(authorName)，\(StoryFormat.wordCount(chapter.chars))\(isLastRead ? "，上次读到" : "")")
    }
}

// MARK: - 阅读器宿主(直接续读时按需拉目录)

private struct StoryReaderHostView: View {
    let book: StoryBook
    let paletteIndex: Int
    let initialChapterId: Int?
    let preloadedChapters: [StoryChapterSummary]?
    @ObservedObject var progressStore: StoryProgressStore
    let onBack: () -> Void
    let onOpenDirectory: () -> Void

    @State private var chapters: [StoryChapterSummary]?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var retryToken = 0

    init(book: StoryBook, paletteIndex: Int, initialChapterId: Int?, preloadedChapters: [StoryChapterSummary]?,
         progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onOpenDirectory: @escaping () -> Void) {
        self.book = book
        self.paletteIndex = paletteIndex
        self.initialChapterId = initialChapterId
        self.preloadedChapters = preloadedChapters
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onOpenDirectory = onOpenDirectory
        // 直接续读时没有预加载目录：先显本地详情缓存里的目录，.task 再后台刷新
        let initialChapters: [StoryChapterSummary]?
        if let preloadedChapters {
            initialChapters = preloadedChapters
        } else if let cachedDetail = CacheStore.loadStoryDetail(id: book.id), cachedDetail.chapters != nil {
            initialChapters = cachedDetail.chapterList
        } else {
            // 详情缓存缺失/损坏但正文缓存仍在：用最近章节重建目录，断网也能续读
            let cachedChapters = CacheStore.loadStoryChapters(storyId: book.id)
            if !cachedChapters.isEmpty {
                initialChapters = cachedChapters
                    .map { chapter in
                        StoryChapterSummary(
                            id: chapter.id,
                            idx: chapter.idx,
                            kind: chapter.kind,
                            authorSlug: chapter.authorSlug,
                            title: chapter.title,
                            summary: chapter.summary,
                            createdAt: chapter.createdAt,
                            chars: chapter.content.count
                        )
                    }
                    .sorted { lhs, rhs in
                        if lhs.idx != rhs.idx { return lhs.idx < rhs.idx }
                        return lhs.id < rhs.id
                    }
            } else {
                initialChapters = nil
            }
        }
        _chapters = State(initialValue: initialChapters)
    }

    var body: some View {
        ZStack {
            StoryPalette.readerBackground.ignoresSafeArea()
            if let chapters {
                if chapters.isEmpty {
                    VStack(spacing: 0) {
                        topBar
                        Spacer(minLength: 0)
                        StoryStateCard(
                            icon: "text.book.closed",
                            title: "这一本还没有正文章节",
                            message: "主人纸条会自动过滤，只留下故事正文。",
                            actionTitle: "返回",
                            action: onBack,
                            tint: StoryPalette.stateEmptyTint
                        )
                        .padding(.horizontal, 24)
                        Spacer(minLength: 0)
                    }
                } else {
                    StoryReaderView(
                        book: book,
                        paletteIndex: paletteIndex,
                        chapters: chapters,
                        initialChapterId: initialChapterId,
                        progressStore: progressStore,
                        onBack: onBack,
                        onOpenDirectory: onOpenDirectory
                    )
                }
            } else if loadFailed {
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    StoryStateCard(
                        icon: "wifi.exclamationmark",
                        title: "章节列表没加载出来",
                        message: "网络好像走神了，再试一次。",
                        actionTitle: "重试",
                        action: { retryToken += 1 },
                        tint: StoryPalette.stateErrorTint
                    )
                    .padding(.horizontal, 24)
                    Spacer(minLength: 0)
                }
            } else {
                VStack(spacing: 0) {
                    topBar
                    Spacer(minLength: 0)
                    StoryLoadingCard(title: "正在翻开这本书…")
                        .padding(.horizontal, 24)
                    Spacer(minLength: 0)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: retryToken) { await loadChaptersIfNeeded() }
    }

    private var topBarSubtitle: String {
        if loadFailed { return "载入失败" }
        if let chapters { return chapters.isEmpty ? "暂无正文章节" : "" }
        return "正在载入目录"
    }

    private var topBar: some View {
        StoryTopBar(title: book.title, subtitle: topBarSubtitle, showsBack: true, onBack: onBack) {
            Color.clear.frame(width: 1, height: 1)
        }
    }

    private func loadChaptersIfNeeded() async {
        guard !isLoading else { return }
        isLoading = true
        if chapters == nil { loadFailed = false }
        defer { isLoading = false }
        do {
            let detail = try await StoryService.fetchStory(id: book.id)
            guard !Task.isCancelled, detail.id == book.id else { return }
            CacheStore.saveStoryDetail(detail)
            let fresh = detail.chapterList
            loadFailed = false
            if chapters == nil || chapters != fresh {
                chapters = fresh
            }
        } catch {
            // 已有缓存目录则继续使用(先显后刷)；首次无目录才显示失败状态
            if chapters == nil { loadFailed = true }
        }
    }
}

// MARK: - 阅读器(全文排版 + 上/下一章 + 退出记进度)

private struct StoryReaderView: View {
    let book: StoryBook
    let paletteIndex: Int
    let chapters: [StoryChapterSummary]
    @ObservedObject var progressStore: StoryProgressStore
    let onBack: () -> Void
    let onOpenDirectory: () -> Void

    @State private var index: Int
    @State private var current: StoryChapterFull?
    @State private var loadFailed = false
    @State private var cache: [Int: StoryChapterFull] = [:]
    @State private var retryToken = 0
    @AppStorage("dl_story_font_step") private var fontStep = 1

    init(book: StoryBook, paletteIndex: Int, chapters: [StoryChapterSummary], initialChapterId: Int?,
         progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onOpenDirectory: @escaping () -> Void) {
        self.book = book
        self.paletteIndex = paletteIndex
        self.chapters = chapters
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onOpenDirectory = onOpenDirectory
        let saved = progressStore.entry(for: book.id)
        let startIndex = Self.resolveStartIndex(
            chapters: chapters,
            initialChapterId: initialChapterId,
            saved: saved
        )
        _index = State(initialValue: startIndex)
        // 进页先秒显该书的最近章节缓存(每本最多 3 章)，.task 再后台拉云端新版覆盖
        let cachedChapters = CacheStore.loadStoryChapters(storyId: book.id)
        var cachedMap: [Int: StoryChapterFull] = [:]
        for chapter in cachedChapters {
            cachedMap[chapter.id] = chapter
        }
        _cache = State(initialValue: cachedMap)
        if chapters.indices.contains(startIndex), let cached = cachedMap[chapters[startIndex].id] {
            _current = State(initialValue: cached)
        } else {
            _current = State(initialValue: nil)
        }
    }

    private static func resolveStartIndex(chapters: [StoryChapterSummary],
                                          initialChapterId: Int?,
                                          saved: StoryProgress?) -> Int {
        guard !chapters.isEmpty else { return 0 }
        if let initialChapterId, let found = chapters.firstIndex(where: { $0.id == initialChapterId }) {
            return found
        }
        if let saved {
            if let found = chapters.firstIndex(where: { $0.id == saved.chapterId }) {
                return found
            }
            if let found = chapters.lastIndex(where: { $0.idx <= saved.chapterIdx }) {
                return found
            }
        }
        return 0
    }

    private var currentChapter: StoryChapterSummary {
        chapters[min(max(index, 0), chapters.count - 1)]
    }

    private var canGoPrev: Bool { index > 0 }
    private var canGoNext: Bool { index < chapters.count - 1 }

    private var fontSize: CGFloat {
        switch fontStep {
        case 0: return 16
        case 2: return 21
        default: return 18
        }
    }

    private var lineSpacing: CGFloat {
        switch fontStep {
        case 0: return 10
        case 2: return 13
        default: return 11
        }
    }

    private var accent: Color {
        StoryPalette.cover(paletteIndex).accent
    }

    private var loadKey: String {
        "\(currentChapter.id)-\(retryToken)"
    }

    var body: some View {
        ZStack {
            StoryPalette.readerBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                contentArea
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .toolbar(.hidden, for: .navigationBar)
        .task(id: loadKey) { await loadCurrentChapter() }
        .onAppear { recordCurrentProgress() }
        .onChange(of: index) { _, _ in recordCurrentProgress() }
        .onDisappear { recordCurrentProgress() }
    }

    private var topBar: some View {
        StoryTopBar(
            title: book.title,
            subtitle: "第\(currentChapter.idx)章 · 共\(chapters.count)章",
            showsBack: true,
            onBack: {
                recordCurrentProgress()
                onBack()
            }
        ) {
            HStack(spacing: 6) {
                StoryIconButton(
                    systemName: "list.bullet",
                    label: "目录",
                    identifier: "story-reader-directory"
                ) {
                    recordCurrentProgress()
                    onOpenDirectory()
                }

                Button(action: cycleFontSize) {
                    Text("Aa")
                        .font(.system(size: fontStep == 0 ? 11 : (fontStep == 2 ? 15 : 13), weight: .bold))
                        .foregroundStyle(StoryPalette.readerText)
                        .frame(width: 40, height: 40)
                        .storyGlassChrome(Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("切换字号")
                .accessibilityIdentifier("story-reader-font")
            }
        }
    }

    @ViewBuilder
    private var contentArea: some View {
        if loadFailed {
            ScrollView {
                StoryStateCard(
                    icon: "wifi.exclamationmark",
                    title: "这一章没加载出来",
                    message: "网络好像走神了，再试一次。",
                    actionTitle: "重试",
                    action: { retryToken += 1 },
                    tint: StoryPalette.stateErrorTint
                )
                .padding(.horizontal, 24)
                .padding(.top, 32)
            }
        } else if let full = current {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    chapterHeader(full)
                    Rectangle()
                        .fill(StoryPalette.readerDivider)
                        .frame(height: 1)
                        .padding(.vertical, 24)
                    chapterBody(full)
                    Text("— 本章完 —")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(StoryPalette.readerSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 34)
                }
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 44)
            }
            .id(full.id)
        } else {
            VStack(spacing: 12) {
                ProgressView()
                    .tint(StoryPalette.readerSecondary)
                Text("正在翻开第\(currentChapter.idx)章…")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(StoryPalette.readerSecondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func chapterHeader(_ full: StoryChapterFull) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("第\(full.idx)章")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(accent)

            Text(full.displayTitle)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(StoryPalette.readerText)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                Text(StoryCast.name(for: full.authorSlug))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(StoryPalette.readerText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(StoryCast.color(for: full.authorSlug))
                    .clipShape(Capsule())

                Text(StoryFormat.wordCount(full.content.count))
                    .font(.system(size: 11.5))
                    .foregroundStyle(StoryPalette.readerSecondary)

                let dateText = StoryTime.shortDate(from: full.createdAt)
                if !dateText.isEmpty {
                    Text("·")
                        .font(.system(size: 11.5))
                        .foregroundStyle(StoryPalette.readerSecondary)
                    Text(dateText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(StoryPalette.readerSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private func chapterBody(_ full: StoryChapterFull) -> some View {
        let paragraphs = StoryFormat.paragraphs(from: full.content)
        if paragraphs.isEmpty {
            Text("（本章内容为空）")
                .font(.system(size: 15))
                .foregroundStyle(StoryPalette.readerSecondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 40)
        } else {
            VStack(alignment: .leading, spacing: lineSpacing + 10) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    Text("\u{3000}\u{3000}" + paragraph)
                        .font(.system(size: fontSize, weight: .regular))
                        .foregroundStyle(StoryPalette.readerText)
                        .lineSpacing(lineSpacing)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button(action: { goTo(index - 1) }) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("上一章")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(StoryPalette.readerText.opacity(canGoPrev ? 1 : 0.3))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(StoryPalette.readerButtonFill)
                .clipShape(Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canGoPrev)
            .accessibilityIdentifier("story-prev-chapter")

            Text("\(index + 1) / \(chapters.count)")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(StoryPalette.readerSecondary)
                .frame(minWidth: 46)

            Button(action: { goTo(index + 1) }) {
                HStack(spacing: 4) {
                    Text("下一章")
                        .font(.system(size: 14, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                }
                .foregroundStyle(StoryPalette.readerText.opacity(canGoNext ? 1 : 0.3))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(StoryPalette.readerButtonFill)
                .clipShape(Capsule())
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canGoNext)
            .accessibilityIdentifier("story-next-chapter")
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(StoryPalette.readerBackground)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(StoryPalette.readerDivider)
                .frame(height: 1)
        }
    }

    private func goTo(_ newIndex: Int) {
        guard chapters.indices.contains(newIndex), newIndex != index else { return }
        index = newIndex
        // 切换章节先清掉上一章内容，避免旧正文在新章节标题下闪现；命中缓存则立即呈现
        if let cached = cache[chapters[newIndex].id] {
            current = cached
            loadFailed = false
        } else {
            current = nil
            loadFailed = false
        }
        recordCurrentProgress()
    }

    private func cycleFontSize() {
        withAnimation(.easeInOut(duration: 0.15)) {
            fontStep = (fontStep + 1) % 3
        }
    }

    private func recordCurrentProgress() {
        guard chapters.indices.contains(index) else { return }
        progressStore.record(storyId: book.id, chapter: chapters[index])
    }

    private func loadCurrentChapter() async {
        guard chapters.indices.contains(index) else { return }
        let chapter = chapters[index]
        let cached = cache[chapter.id]
        if let cached {
            current = cached
            loadFailed = false
            // 命中缓存也刷新“最近读”顺序(断网续读同样计入最近 3 章)
            CacheStore.storeRecentChapter(cached, storyId: book.id)
        } else {
            loadFailed = false
            current = nil
        }
        do {
            let full = try await StoryService.fetchChapter(storyId: book.id, chapterId: chapter.id)
            // 双重校验：任务未取消，且返回时仍停留在同一章（防切换章节时旧任务回写）
            guard !Task.isCancelled,
                  chapters.indices.contains(index),
                  chapters[index].id == chapter.id else { return }
            cache[chapter.id] = full
            // 云端新版为准覆盖同章旧缓存，并移到最近 3 章最前(超 3 删最旧)
            CacheStore.storeRecentChapter(full, storyId: book.id)
            current = full
            loadFailed = false
            recordCurrentProgress()
        } catch {
            guard !Task.isCancelled,
                  chapters.indices.contains(index),
                  chapters[index].id == chapter.id else { return }
            // 有缓存则继续展示缓存(断网可续读、不报错)；完全无缓存才显示加载失败
            if cached == nil { loadFailed = true }
        }
    }
}
