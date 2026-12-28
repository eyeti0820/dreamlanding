import SwiftUI

enum DreamTab: String, CaseIterable, Identifiable {
    case home
    case parcels
    case settings
    case moments
    case stories
    case chat
    case meet

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return AppBranding.homeTabName
        case .parcels: return "取件码"
        case .settings: return "设置"
        case .moments: return GaiaRoute.moments.title
        case .stories: return GaiaRoute.stories.title
        case .chat: return GaiaRoute.chat.title
        case .meet: return GaiaRoute.meet.title
        }
    }

    var subtitle: String {
        switch self {
        case .home: return AppBranding.homeTabSubtitle
        case .parcels: return "快递取件码看板"
        case .settings: return "连接、权限与围栏"
        case .moments: return GaiaRoute.moments.subtitle
        case .stories: return GaiaRoute.stories.subtitle
        case .chat: return GaiaRoute.chat.subtitle
        case .meet: return GaiaRoute.meet.subtitle
        }
    }

    var iconName: String {
        switch self {
        case .home: return "sparkles"
        case .parcels: return "shippingbox.fill"
        case .settings: return "slider.horizontal.3"
        case .moments: return GaiaRoute.moments.iconName
        case .stories: return GaiaRoute.stories.iconName
        case .chat: return GaiaRoute.chat.iconName
        case .meet: return GaiaRoute.meet.iconName
        }
    }

    var accentColor: Color {
        switch self {
        case .home: return DreamTheme.bentoBlue
        case .parcels: return DreamTheme.bentoButter
        case .settings: return DreamTheme.bentoLilac
        case .moments: return GaiaRoute.moments.accentColor
        case .stories: return GaiaRoute.stories.accentColor
        case .chat: return GaiaRoute.chat.accentColor
        case .meet: return GaiaRoute.meet.accentColor
        }
    }

    var gaiaRoute: GaiaRoute? {
        switch self {
        case .moments: return .moments
        case .stories: return .stories
        case .chat: return .chat
        case .meet: return .meet
        default: return nil
        }
    }

    static let primaryTabs: [DreamTab] = [.home, .parcels, .settings]
    static let gaiaTabs: [DreamTab] = [.moments, .stories, .chat, .meet]
}

struct ContentView: View {
    @State private var selectedTab: DreamTab = .home
    @State private var isDrawerOpen = false
    @StateObject private var router = AppRouter.shared

    var body: some View {
        ZStack(alignment: .leading) {
            // 主页面内容（无底部悬浮 Tab 栏遮挡）
            Group {
                switch selectedTab {
                case .home:
                    HomeView(onSwitchTab: { tab in
                        withAnimation(.easeInOut(duration: 0.2)) { selectedTab = tab }
                    })
                case .parcels:
                    ParcelsView(onBackHome: {
                        withAnimation(.easeInOut(duration: 0.2)) { selectedTab = .home }
                    })
                case .settings:
                    SettingsView(onBackHome: {
                        withAnimation(.easeInOut(duration: 0.2)) { selectedTab = .home }
                    })
                case .moments:
                    GaiaContainerView(root: .moments)
                case .stories:
                    GaiaContainerView(root: .stories)
                case .chat:
                    GaiaContainerView(root: .chat)
                case .meet:
                    GaiaContainerView(root: .meet)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeInOut(duration: 0.2), value: selectedTab)
            .onReceive(NotificationCenter.default.publisher(for: .dreamNavigateToTab)) { note in
                if let tab = note.object as? DreamTab {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isDrawerOpen = false
                        selectedTab = tab
                    }
                }
            }
            .onChange(of: router.routeRequest, initial: true) { _, request in
                guard let request else { return }
                // S5 deep_link：通知点击/外部 URL 统一 App 内切换 tab；聊天室直达由 ChatListView 消费 chatOpenRequest
                let targetTab: DreamTab
                switch request.route {
                case .tab(let tab):
                    targetTab = tab
                case .chat:
                    targetTab = .chat
                }
                withAnimation(.easeInOut(duration: 0.2)) {
                    isDrawerOpen = false
                    selectedTab = targetTab
                }
                router.consumeRouteRequest(request.id)
            }

            // 收起状态：贴边小书签标签，点一下弹出侧边栏
            if !isDrawerOpen {
                VStack {
                    Spacer()
                    Button {
                        let impact = UIImpactFeedbackGenerator(style: .light)
                        impact.impactOccurred()
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            isDrawerOpen = true
                        }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal")
                                .font(.system(size: 12, weight: .bold))
                            Text("菜单")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                        }
                        .foregroundStyle(DreamTheme.inkPrimary.opacity(0.85))
                        .frame(width: 24, height: 56)
                        .background(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 0,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 14,
                                topTrailingRadius: 14
                            )
                            .fill(DreamTheme.cardBackground.opacity(0.96))
                        )
                        .overlay(
                            UnevenRoundedRectangle(
                                topLeadingRadius: 0,
                                bottomLeadingRadius: 0,
                                bottomTrailingRadius: 14,
                                topTrailingRadius: 14
                            )
                            .stroke(DreamTheme.inkBorder, lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.08), radius: 5, x: 2, y: 2)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                        .frame(height: 44)
                }
                .transition(.move(edge: .leading).combined(with: .opacity))
                .zIndex(2)
            }

            // 展开状态：柔和半透明遮罩 + 侧边抽屉
            if isDrawerOpen {
                Color.black.opacity(0.22)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                            isDrawerOpen = false
                        }
                    }
                    .transition(.opacity)
                    .zIndex(3)

                sideDrawer
                    .transition(.move(edge: .leading))
                    .zIndex(4)
            }
        }
    }

    private var sideDrawer: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(AppBranding.appName)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary)
                    Text("选一个页面切过去")
                        .font(.caption)
                        .foregroundStyle(DreamTheme.inkSecondary)
                }
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                        isDrawerOpen = false
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(DreamTheme.inkPrimary)
                        .frame(width: 30, height: 30)
                        .background(Color.white.opacity(0.75))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))
                }
            }
            .padding(.top, 18)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(spacing: 10) {
                        ForEach(DreamTab.primaryTabs) { tab in
                            drawerButton(tab)
                        }
                    }

                    HStack(spacing: 5) {
                        Image(systemName: "house.and.flag.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("家园")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(DreamTheme.inkSecondary)
                    .padding(.top, 4)
                    .padding(.leading, 4)

                    VStack(spacing: 10) {
                        ForEach(DreamTab.gaiaTabs) { tab in
                            drawerButton(tab)
                        }
                    }
                }
                .padding(.bottom, 8)
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Image(systemName: "moon.stars")
                    .font(.caption2)
                Text("轻点右侧空白处即可收起")
                    .font(.caption2)
            }
            .foregroundStyle(DreamTheme.inkSecondary)
            .padding(.bottom, 14)
        }
        .padding(.horizontal, 18)
        .padding(.top, 46)
        .padding(.bottom, 24)
        .frame(width: 268)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(
            DreamTheme.paperBackground
                .ignoresSafeArea()
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(DreamTheme.inkBorder)
                .frame(width: 1)
                .ignoresSafeArea()
        }
        .shadow(color: Color.black.opacity(0.14), radius: 18, x: 6, y: 0)
    }

    private func drawerButton(_ tab: DreamTab) -> some View {
        let isSelected = (selectedTab == tab)
        return Button {
            let impact = UIImpactFeedbackGenerator(style: .soft)
            impact.impactOccurred()
            selectedTab = tab
            withAnimation(.spring(response: 0.3, dampingFraction: 0.88)) {
                isDrawerOpen = false
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: tab.iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(DreamTheme.inkPrimary)
                    .frame(width: 34, height: 34)
                    .background(Color.white.opacity(isSelected ? 0.9 : 0.6))
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DreamTheme.inkBorder, lineWidth: 1))

                VStack(alignment: .leading, spacing: 2) {
                    Text(tab.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.inkPrimary)
                    Text(tab.subtitle)
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.inkSecondary)
                }
                Spacer()
                if isSelected {
                    Circle()
                        .fill(DreamTheme.inkPrimary)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .background(isSelected ? tab.accentColor : Color.white.opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? DreamTheme.inkPrimary.opacity(0.35) : DreamTheme.inkBorder, lineWidth: isSelected ? 1.2 : 1)
            )
        }
        .buttonStyle(.plain)
    }
}
