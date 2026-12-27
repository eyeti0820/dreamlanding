import SwiftUI

// MARK: - 配色与封面(微信读书风；全部动态色，适配深色模式)

private enum StoryPalette {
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
}

private enum StoryCoverStyle {
    /// 稳定哈希(不依赖 Swift 进程随机 hashValue)：书名 → 色相 0..<1
    static func hue(for title: String) -> Double {
        var hash: UInt64 = 5381
        for scalar in title.unicodeScalars {
            hash = (hash &* 33) &+ UInt64(scalar.value)
        }
        return Double(hash % 360) / 360.0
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

    static func colors(for title: String, colorScheme: ColorScheme) -> (Color, Color) {
        let h1 = hue(for: title)
        let h2 = (h1 + 0.085).truncatingRemainder(dividingBy: 1)
        if colorScheme == .dark {
            return (
                Color(hue: h1, saturation: 0.44, brightness: 0.50),
                Color(hue: h2, saturation: 0.62, brightness: 0.30)
            )
        }
        return (
            Color(hue: h1, saturation: 0.46, brightness: 0.88),
            Color(hue: h2, saturation: 0.64, brightness: 0.62)
        )
    }

    static func accent(for title: String, colorScheme: ColorScheme) -> Color {
        Color(
            hue: hue(for: title),
            saturation: colorScheme == .dark ? 0.55 : 0.62,
            brightness: colorScheme == .dark ? 0.82 : 0.55
        )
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

// MARK: - 程序化封面(后端无封面图字段：书名首字 + 渐变色，色相由书名 hash 派生)

private struct StoryCover: View {
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            let palette = StoryCoverStyle.colors(for: title, colorScheme: colorScheme)
            ZStack {
                LinearGradient(colors: [palette.0, palette.1], startPoint: .topLeading, endPoint: .bottomTrailing)

                Circle()
                    .fill(Color.white.opacity(0.10))
                    .frame(width: proxy.size.width * 1.05, height: proxy.size.width * 1.05)
                    .offset(x: proxy.size.width * 0.34, y: -proxy.size.height * 0.30)

                Circle()
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    .frame(width: proxy.size.width * 0.62, height: proxy.size.width * 0.62)
                    .offset(x: -proxy.size.width * 0.28, y: proxy.size.height * 0.30)

                HStack(spacing: 0) {
                    Rectangle()
                        .fill(Color.black.opacity(0.14))
                        .frame(width: max(4, proxy.size.width * 0.055))
                    Spacer(minLength: 0)
                }

                Text(StoryCoverStyle.initial(for: title))
                    .font(.system(size: max(20, proxy.size.width * 0.44), weight: .bold, design: .rounded))
                    .foregroundStyle(Color.white.opacity(0.94))
                    .shadow(color: Color.black.opacity(0.18), radius: 4, x: 0, y: 2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .padding(.horizontal, 8)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.22), lineWidth: 0.8)
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.14), radius: 8, x: 0, y: 4)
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
            VStack(spacing: 1) {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .foregroundStyle(DreamTheme.inkPrimary)
                    .lineLimit(1)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(DreamTheme.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }
            .padding(.horizontal, 84)

            HStack(spacing: 0) {
                if showsBack {
                    Button(action: onBack) {
                        HStack(spacing: 4) {
                            Image(systemName: "chevron.left")
                                .font(.caption.weight(.bold))
                            Text("返回")
                                .font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(DreamTheme.cardBackground)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(DreamTheme.inkBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("story-back")
                } else {
                    Color.clear.frame(width: 64, height: 1)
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
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(DreamTheme.inkPrimary)
                .frame(width: 36, height: 36)
                .background(DreamTheme.cardBackground)
                .clipShape(Circle())
                .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))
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
    var tint: Color = DreamTheme.bentoBlue

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.75))
                Image(systemName: icon)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(DreamTheme.inkPrimary)
            }
            .frame(width: 64, height: 64)
            .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))

            Text(title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(DreamTheme.inkPrimary)
                .multilineTextAlignment(.center)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(DreamTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(DreamTheme.pillDarkFg)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 10)
                        .background(DreamTheme.pillDarkBg)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("story-retry")
                .padding(.top, 2)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 26)
        .frame(maxWidth: .infinity)
        .background(DreamTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(DreamTheme.inkBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

private struct StoryLoadingCard: View {
    let title: String

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(DreamTheme.inkSecondary)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(DreamTheme.inkSecondary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
        .background(DreamTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(DreamTheme.inkBorder, lineWidth: 1)
        )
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

    private var didLoad = false

    func loadIfNeeded() async {
        guard !didLoad else { return }
        didLoad = true
        await load()
        if books.isEmpty && loadFailed { didLoad = false }
    }

    func refresh() async {
        didLoad = true
        await load()
    }

    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let list = try await StoryService.fetchStories()
            books = list
            loadFailed = false
        } catch {
            // 静默降级：联网失败不弹窗；空书架显示占位 + 重试，已有列表保留旧数据
            if books.isEmpty { loadFailed = true }
        }
        hasLoadedOnce = true
    }
}

// MARK: - 书架卡片

private struct StoryBookCard: View {
    let book: StoryBook
    let progress: StoryProgress?
    let onOpenBook: () -> Void
    let onOpenDirectory: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var accent: Color {
        StoryCoverStyle.accent(for: book.title, colorScheme: colorScheme)
    }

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
                        StoryCover(title: book.title)
                            .aspectRatio(3.0 / 4.0, contentMode: .fit)
                        if let progress, book.displayChapterCount > 0 {
                            progressBar(progress)
                        }
                    }
                    Text(book.title)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 38, alignment: .topLeading)
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("story-book-\(book.id)")
            .accessibilityLabel("\(book.title)，\(book.displayChapterCount) 章，\(updateText)")

            Text("\(book.displayChapterCount) 章 · \(updateText)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(DreamTheme.inkSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            HStack(spacing: 6) {
                if let progress {
                    Text("读到第\(progress.chapterIdx)章")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } else if !book.enabled {
                    Text("已停更")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(DreamTheme.inkSecondary.opacity(0.9))
                } else {
                    Text("连载中")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(DreamTheme.inkSecondary.opacity(0.9))
                }
                Spacer(minLength: 2)
                Button(action: onOpenDirectory) {
                    Text("目录")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(DreamTheme.softSurface)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(DreamTheme.inkBorder, lineWidth: 0.8))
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
                Capsule().fill(Color.white.opacity(0.28))
                Capsule().fill(Color.white.opacity(0.92))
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

    /// 点书：读过 → 直接跳回上次章节；还没读过 → 进目录。
    private func openBook(_ book: StoryBook) {
        if let saved = progressStore.entry(for: book.id) {
            // 已有目录缓存时直接带入，弱网也能续读；缓存为空则按需重新拉详情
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
            DreamTheme.paperBackground.ignoresSafeArea()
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
        .task { await model.loadIfNeeded() }
    }

    private var shelfHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("书架")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(DreamTheme.inkPrimary)
            Text(model.books.isEmpty ? "他们的笔迹，都在这里" : "共 \(model.books.count) 部 · 与家园云端同步")
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(DreamTheme.inkSecondary)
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
                tint: DreamTheme.bentoBlue
            )
            .padding(.top, 12)
        } else if model.books.isEmpty {
            StoryStateCard(
                icon: "books.vertical",
                title: "书架还空着",
                message: "等第一部故事写下来，这里就会亮起来。",
                actionTitle: "刷新",
                action: { Task { await model.refresh() } },
                tint: DreamTheme.bentoButter
            )
            .padding(.top, 12)
        } else {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 104, maximum: 140), spacing: 16, alignment: .top)],
                alignment: .leading,
                spacing: 22
            ) {
                ForEach(model.books) { book in
                    StoryBookCard(
                        book: book,
                        progress: progressStore.entry(for: book.id),
                        onOpenBook: { openBook(book) },
                        onOpenDirectory: { openDirectory(book) }
                    )
                }
            }
            .padding(.top, 4)

            Text("— 我们的故事 · 共 \(model.books.count) 部 —")
                .font(.system(size: 11))
                .foregroundStyle(DreamTheme.inkSecondary.opacity(0.7))
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
        }
    }
}

// MARK: - 目录页

private struct StoryDirectoryView: View {
    let book: StoryBook
    @ObservedObject var progressStore: StoryProgressStore
    let onBack: () -> Void
    let onLoaded: (StoryBook) -> Void
    let onOpenChapter: ([StoryChapterSummary], Int?) -> Void

    @State private var detail: StoryBook?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var didLoad = false
    @Environment(\.colorScheme) private var colorScheme

    init(book: StoryBook, cachedDetail: StoryBook?, progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onLoaded: @escaping (StoryBook) -> Void,
         onOpenChapter: @escaping ([StoryChapterSummary], Int?) -> Void) {
        self.book = book
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onLoaded = onLoaded
        self.onOpenChapter = onOpenChapter
        _detail = State(initialValue: cachedDetail)
    }

    /// 只展示 kind=='chapter' 的正文(过滤 master_note 主人纸条)，按 idx 排序。
    private var chapters: [StoryChapterSummary] { detail?.chapterList ?? [] }
    private var savedProgress: StoryProgress? { progressStore.entry(for: book.id) }
    private var accent: Color { StoryCoverStyle.accent(for: book.title, colorScheme: colorScheme) }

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
                DreamTheme.paperBackground.ignoresSafeArea()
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
                StoryCover(title: book.title)
                    .frame(width: 62, height: 82)

                VStack(alignment: .leading, spacing: 6) {
                    Text(book.title)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    let castText = book.cast.map { StoryCast.name(for: $0) }.joined(separator: " · ")
                    if !castText.isEmpty {
                        Text(castText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(DreamTheme.inkSecondary)
                            .lineLimit(2)
                    }

                    HStack(spacing: 6) {
                        metaPill("\(displayChapterCount) 章")
                        metaPill(updateLabel)
                        metaPill(book.enabled ? "连载中" : "已停更")
                    }
                }
                Spacer(minLength: 0)
            }

            if !chapters.isEmpty {
                Button {
                    onOpenChapter(chapters, savedChapterId ?? chapters.first?.id)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "book.fill")
                            .font(.system(size: 13, weight: .semibold))
                        Text(continueTitle)
                            .font(.system(size: 14, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .opacity(0.8)
                    }
                    .foregroundStyle(DreamTheme.pillDarkFg)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .frame(maxWidth: .infinity)
                    .background(DreamTheme.pillDarkBg)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("story-continue-reading")
                .accessibilityLabel(continueTitle)
            }
        }
        .padding(14)
        .background(DreamTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(DreamTheme.inkBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(DreamTheme.inkSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(DreamTheme.softSurface)
            .clipShape(Capsule())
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
                tint: DreamTheme.bentoBlue
            )
        } else if chapters.isEmpty {
            StoryStateCard(
                icon: "text.book.closed",
                title: "第一章还在路上",
                message: "等角色写下第一笔，目录就会出现在这里。",
                actionTitle: "刷新",
                action: { Task { await reload(proxy: proxy) } },
                tint: DreamTheme.bentoButter
            )
        } else {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    Text("章节目录")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary)
                    Spacer()
                    Text("共 \(chapters.count) 章")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(DreamTheme.inkSecondary)
                }
                .padding(.horizontal, 2)

                LazyVStack(spacing: 10) {
                    ForEach(chapters) { chapter in
                        StoryChapterRow(
                            chapter: chapter,
                            isLastRead: savedProgress?.chapterId == chapter.id,
                            accent: accent,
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
            detail = fetched
            loadFailed = false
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
    let accent: Color
    let onTap: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var authorName: String { StoryCast.name(for: chapter.authorSlug) }
    private var authorTint: Color { StoryCast.color(for: chapter.authorSlug) }

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(accent.opacity(colorScheme == .dark ? 0.28 : 0.14))
                    Text(StoryFormat.chapterNumber(chapter.idx))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(accent)
                }
                .frame(width: 34, height: 34)

                VStack(alignment: .leading, spacing: 6) {
                    Text(chapter.displayTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        Text(authorName)
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(DreamTheme.inkPrimary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(authorTint)
                            .clipShape(Capsule())
                        Text(StoryFormat.wordCount(chapter.chars))
                            .font(.system(size: 11))
                            .foregroundStyle(DreamTheme.inkSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 2)
                        if isLastRead {
                            Text("上次读到")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(accent.opacity(colorScheme == .dark ? 0.20 : 0.10))
                                .clipShape(Capsule())
                                .fixedSize()
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DreamTheme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isLastRead ? accent.opacity(0.55) : DreamTheme.inkBorder, lineWidth: isLastRead ? 1.4 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("story-chapter-\(chapter.id)")
        .accessibilityLabel("第\(chapter.idx)章 \(chapter.displayTitle)，\(authorName)，\(StoryFormat.wordCount(chapter.chars))\(isLastRead ? "，上次读到" : "")")
    }
}

// MARK: - 阅读器宿主(直接续读时按需拉目录)

private struct StoryReaderHostView: View {
    let book: StoryBook
    let initialChapterId: Int?
    let preloadedChapters: [StoryChapterSummary]?
    @ObservedObject var progressStore: StoryProgressStore
    let onBack: () -> Void
    let onOpenDirectory: () -> Void

    @State private var chapters: [StoryChapterSummary]?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var retryToken = 0

    init(book: StoryBook, initialChapterId: Int?, preloadedChapters: [StoryChapterSummary]?,
         progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onOpenDirectory: @escaping () -> Void) {
        self.book = book
        self.initialChapterId = initialChapterId
        self.preloadedChapters = preloadedChapters
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onOpenDirectory = onOpenDirectory
        _chapters = State(initialValue: preloadedChapters)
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
                            tint: DreamTheme.bentoButter
                        )
                        .padding(.horizontal, 24)
                        Spacer(minLength: 0)
                    }
                } else {
                    StoryReaderView(
                        book: book,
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
                        tint: DreamTheme.bentoBlue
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
        guard chapters == nil, !isLoading else { return }
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        do {
            let detail = try await StoryService.fetchStory(id: book.id)
            chapters = detail.chapterList
        } catch {
            if chapters == nil { loadFailed = true }
        }
    }
}

// MARK: - 阅读器(全文排版 + 上/下一章 + 退出记进度)

private struct StoryReaderView: View {
    let book: StoryBook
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
    @Environment(\.colorScheme) private var colorScheme

    init(book: StoryBook, chapters: [StoryChapterSummary], initialChapterId: Int?,
         progressStore: StoryProgressStore,
         onBack: @escaping () -> Void,
         onOpenDirectory: @escaping () -> Void) {
        self.book = book
        self.chapters = chapters
        _progressStore = ObservedObject(wrappedValue: progressStore)
        self.onBack = onBack
        self.onOpenDirectory = onOpenDirectory
        let saved = progressStore.entry(for: book.id)
        _index = State(initialValue: Self.resolveStartIndex(
            chapters: chapters,
            initialChapterId: initialChapterId,
            saved: saved
        ))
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
        case 0: return 8
        case 2: return 11
        default: return 9
        }
    }

    private var accent: Color {
        StoryCoverStyle.accent(for: book.title, colorScheme: colorScheme)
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
            HStack(spacing: 8) {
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
                        .frame(width: 36, height: 36)
                        .background(DreamTheme.cardBackground)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))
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
                    tint: DreamTheme.bentoBlue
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
                        .padding(.vertical, 20)
                    chapterBody(full)
                    Text("— 本章完 —")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(StoryPalette.readerSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 34)
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)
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
            VStack(alignment: .leading, spacing: lineSpacing + 6) {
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
        if let cached = cache[chapter.id] {
            current = cached
            loadFailed = false
            return
        }
        loadFailed = false
        current = nil
        do {
            let full = try await StoryService.fetchChapter(storyId: book.id, chapterId: chapter.id)
            // 双重校验：任务未取消，且返回时仍停留在同一章（防切换章节时旧任务回写）
            guard !Task.isCancelled,
                  chapters.indices.contains(index),
                  chapters[index].id == chapter.id else { return }
            cache[chapter.id] = full
            current = full
            recordCurrentProgress()
        } catch {
            guard !Task.isCancelled,
                  chapters.indices.contains(index),
                  chapters[index].id == chapter.id else { return }
            loadFailed = true
        }
    }
}
