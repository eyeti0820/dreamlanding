import SwiftUI

// MARK: - 家园路由(仿 HomeView.HomeRoute 模式)

enum GaiaRoute: String, CaseIterable, Identifiable, Hashable {
    case moments
    case stories
    case chat
    case meet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .moments: return "朋友圈"
        case .stories: return "我们的故事"
        case .chat: return "聊天"
        case .meet: return "见面"
        }
    }

    var subtitle: String {
        switch self {
        case .moments: return "角色们的日常动态"
        case .stories: return "微信读书风 · 书架与阅读"
        case .chat: return "和角色们聊天"
        case .meet: return "见面模式 · 重设计"
        }
    }

    /// 本切片尚未实现的页面标注。
    var sliceTag: String? {
        switch self {
        case .moments, .stories, .chat: return nil
        case .meet: return "S4 切片实现"
        }
    }

    var placeholderDescription: String {
        switch self {
        case .moments, .stories, .chat: return ""
        case .meet: return "奶油磨玻璃卡片风格的见面模式，将在 S4 切片实现。"
        }
    }

    var iconName: String {
        switch self {
        case .moments: return "photo.on.rectangle.angled"
        case .stories: return "books.vertical.fill"
        case .chat: return "bubble.left.and.bubble.right.fill"
        case .meet: return "person.2.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .moments: return DreamTheme.bentoPink
        case .stories: return DreamTheme.bentoBlue
        case .chat: return DreamTheme.bentoButter
        case .meet: return DreamTheme.bentoMint
        }
    }
}

/// 统一路由落点：设置页 NavigationLink / 抽屉容器共用。
struct GaiaDestinationView: View {
    let route: GaiaRoute

    var body: some View {
        switch route {
        case .moments:
            MomentsView()
        case .stories:
            StoryShelfView()
        case .chat:
            ChatListView()
        case .meet:
            GaiaPlaceholderView(route: route)
        }
    }
}

/// 抽屉切入家园页时的根容器：NavigationStack + GaiaRoute 路由挂接。
struct GaiaContainerView: View {
    let root: GaiaRoute
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                switch root {
                case .moments:
                    MomentsView(showsBack: false)
                case .stories:
                    StoryShelfView(showsBack: false)
                case .chat:
                    ChatListView(showsBack: false)
                case .meet:
                    GaiaPlaceholderView(route: root, showsBack: false)
                }
            }
            .navigationDestination(for: GaiaRoute.self) { route in
                GaiaDestinationView(route: route)
            }
        }
    }
}

// MARK: - 设置页入口卡

struct GaiaEntryCard: View {
    let route: GaiaRoute

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 4) {
                ZStack {
                    Circle()
                        .fill(Color.white.opacity(0.72))
                    Image(systemName: route.iconName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(DreamTheme.inkPrimary)
                }
                .frame(width: 36, height: 36)
                .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))

                Spacer(minLength: 2)

                if let tag = route.sliceTag {
                    Text(tag)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary.opacity(0.78))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.65))
                        .clipShape(Capsule())
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(route.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(DreamTheme.inkPrimary)
                Text(route.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(DreamTheme.inkSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
        .background(route.accentColor)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(DreamTheme.inkBorder, lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - 占位页(S3/S4)

struct GaiaPlaceholderView: View {
    let route: GaiaRoute
    var showsBack: Bool = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            DreamTheme.paperBackground.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                placeholderCard
                Spacer(minLength: 0)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            if showsBack {
                Button {
                    dismiss()
                } label: {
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
            } else {
                Color.clear.frame(width: 64, height: 1)
            }

            Spacer()
            Text(route.title)
                .font(.headline.weight(.bold))
                .foregroundStyle(DreamTheme.inkPrimary)
            Spacer()
            Color.clear.frame(width: 64, height: 1)
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    private var placeholderCard: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(route.accentColor)
                Image(systemName: route.iconName)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(DreamTheme.inkPrimary)
            }
            .frame(width: 92, height: 92)
            .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))

            Text(route.title)
                .font(.system(size: 24, weight: .bold, design: .rounded))
                .foregroundStyle(DreamTheme.inkPrimary)

            if let tag = route.sliceTag {
                Text(tag)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(DreamTheme.inkPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(route.accentColor.opacity(0.85))
                    .clipShape(Capsule())
            }

            Text(route.placeholderDescription)
                .font(.footnote)
                .foregroundStyle(DreamTheme.inkSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            Text("占位页 · \(route.sliceTag ?? "后续切片")")
                .font(.caption2)
                .foregroundStyle(DreamTheme.inkSecondary.opacity(0.8))
        }
        .padding(24)
        .frame(maxWidth: 320)
        .background(DreamTheme.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(DreamTheme.inkBorder, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.06), radius: 12, x: 0, y: 4)
        .padding(.horizontal, 24)
    }
}
