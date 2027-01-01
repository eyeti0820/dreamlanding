import SwiftUI

struct HomeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    private var controlBorder: Color {
        colorScheme == .dark ? DreamTheme.inkBorder : DreamTheme.inkBorder.opacity(0.38)
    }

    @ObservedObject var config = DreamConfigStore.shared
    @ObservedObject var collector = SignalCollector.shared
    @ObservedObject var calendarReader = CalendarReader.shared
    /// 由 ContentView 注入：点首页卡片时切到对应标签页
    var onSwitchTab: ((DreamTab) -> Void)? = nil

    private enum HomeRoute: Hashable {
        case calendar
        case calendarDate(Date)
        case periods
        case shifts
        case weather
        case smartHome
        case groupChat
    }

    @State private var summary: StateSummaryResponse?
    @State private var smartHome: SmartHomeStateResponse?
    @State private var isLoading = false
    @State private var errorMsg: String?
    @State private var toastMsg: String?
    @State private var pokeBounce = false
    @State private var pokeBubbleText: String?
    @State private var pokeIndex = 0
    @State private var isHeroExpanded = false
    @State private var route: [HomeRoute] = []
    @State private var groupUnread = 0

    private let pokeLines = [
        "戳我干嘛，再戳要收费了",
        "在呢，刚想你来着",
        "……嗯？想我了？",
        AppBranding.pokeMessages.first ?? "戳太快啦～",
        "电量满格，随时待命",
        "轻点轻点，头发又要翘起来了"
    ]

    private var activeSummary: StateSummaryResponse? {
        summary ?? config.cachedSummary
    }

    private var chibiAssetName: String {
        DreamTheme.dutyChibiAssetName(
            dutyName: activeSummary?.dutyName ?? AppBranding.companionShortName,
            pose: activeSummary?.chibiPose
        )
    }

    private var poseLabel: String {
        switch activeSummary?.chibiPose ?? "waiting" {
        case "parcel_wait", "parcel": return "有快递在等你抱回家"
        case "nap", "low_battery", "late_candle": return "趴在桌上打个盹"
        case "busy", "on_the_way": return AppBranding.busyStatusText
        case "snack", "cozy_home": return "盘腿吃小零食等你"
        default: return "坐好乖乖等你回来"
        }
    }

    private var pendingCount: Int {
        activeSummary?.pendingParcelsCount ?? 0
    }

    var body: some View {
        NavigationStack(path: $route) {
            ScrollView {
                VStack(spacing: 14) {
                    topHeader

                    if !config.isConfigured {
                        configBanner
                    }

                    groupChatBentoCard

                    heroBentoCard

                    companionNoteCard

                    bentoQuickRow

                    shiftPeriodRow

                    calendarBentoCard

                    healthBentoCard

                    smartHomeBentoCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .background(DreamTheme.homePaperBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HomeRoute.self) { r in
                switch r {
                case .calendar: CalendarDayView()
                case .calendarDate(let date): CalendarDayView(date: date)
                case .periods: PeriodsView()
                case .shifts: ShiftsView()
                case .weather: WeatherView(weather: activeSummary?.weather, placeLabel: collector.currentPlaceLabel)
                case .smartHome: SmartHomeView(homeSummary: activeSummary?.home, smartHomeState: smartHome)
                case .groupChat: GroupChatView()
                }
            }
            .refreshable { await refreshAll() }
            .onAppear { refreshGroupBadge() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    refreshGroupBadge()
                    Task { await CalendarReader.shared.refresh() }
                }
            }
            .onChange(of: route) { _, _ in refreshGroupBadge() }
            .task {
                if config.isConfigured { await refreshAll() }
            }
            .task {
                await CalendarReader.shared.refresh()
            }
            .task {
                // S5: 首页归入慢档(15s)/回前台秒同步摘要(天气/值班/纸条)，与 .task 首刷共享单飞请求
                await SyncScheduler.shared.runPeriodicJob(tier: .slow, module: .home) {
                    await refreshSummaryFromScheduler()
                    await CalendarReader.shared.refresh()
                }
            }
            .overlay(alignment: .bottom) {
                if let toastMsg {
                    Text(toastMsg)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(DreamTheme.pillDarkFg)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 9)
                        .background(DreamTheme.pillDarkBg)
                        .clipShape(Capsule())
                        .shadow(color: Color.black.opacity(0.12), radius: 8, y: 3)
                        .padding(.bottom, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private var isHomePlaceFixed: Bool {
        config.manualPlaceMode == .home
    }

    private var isCompanyPlaceFixed: Bool {
        config.manualPlaceMode == .company
    }

    /// 顶部「在家」快捷开关：仅切换 .home ↔ .auto（当前 .company 时点按切到 .home）
    private var homeQuickChip: some View {
        Button {
            config.setManualPlaceMode(isHomePlaceFixed ? .auto : .home)
            collector.updateFencesMonitoring(config.fences)
            collector.refreshPlaceLabel()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isHomePlaceFixed ? "house.fill" : "house")
                    .font(.system(size: 11, weight: .semibold))
                Text("在家")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(isHomePlaceFixed ? DreamTheme.pillDarkFg : DreamTheme.inkSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isHomePlaceFixed ? DreamTheme.pillDarkBg : DreamTheme.creamSurface)
            )
            .overlay(
                Capsule()
                    .stroke(isHomePlaceFixed ? Color.clear : controlBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("在家")
        .accessibilityValue(isHomePlaceFixed ? "已固定在家" : "自动识别")
    }

    /// 顶部「单位」快捷开关：仅切换 .company ↔ .auto（当前 .home 时点按切到 .company）
    private var companyQuickChip: some View {
        Button {
            config.setManualPlaceMode(isCompanyPlaceFixed ? .auto : .company)
            collector.updateFencesMonitoring(config.fences)
            collector.refreshPlaceLabel()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isCompanyPlaceFixed ? "building.2.fill" : "building.2")
                    .font(.system(size: 11, weight: .semibold))
                Text("单位")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(isCompanyPlaceFixed ? DreamTheme.pillDarkFg : DreamTheme.inkSecondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(isCompanyPlaceFixed ? DreamTheme.pillDarkBg : DreamTheme.creamSurface)
            )
            .overlay(
                Capsule()
                    .stroke(isCompanyPlaceFixed ? Color.clear : controlBorder, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("单位")
        .accessibilityValue(isCompanyPlaceFixed ? "已固定在单位" : "自动识别")
    }

    private var topHeader: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(AppBranding.appName)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(DreamTheme.inkPrimary)
                Text(AppBranding.greetingLine)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(DreamTheme.inkSecondary)
            }
            Spacer()
            homeQuickChip
            companyQuickChip
            Button {
                Task { await refreshAll() }
            } label: {
                Group {
                    if isLoading {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(DreamTheme.inkPrimary)
                            .scaleEffect(0.85)
                    } else {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(DreamTheme.inkPrimary)
                    }
                }
                .frame(width: 40, height: 40)
                .background(colorScheme == .dark ? DreamTheme.creamSurface : Color(white: 0.965))
                .clipShape(Circle())
                .overlay(Circle().stroke(controlBorder, lineWidth: 1))
            }
            .disabled(isLoading)
        }
        .padding(.vertical, 4)
    }

    private var configBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "link.badge.plus")
                .foregroundStyle(DreamTheme.terracotta)
            Text("请先在「设置」页填入 Mac 服务端地址与 Token")
                .font(.footnote.weight(.medium))
                .foregroundStyle(DreamTheme.inkPrimary)
            Spacer()
        }
        .padding(14)
        .homeCard(color: DreamTheme.bentoButter, cornerRadius: 18)
    }

    private var heroBentoCard: some View {
        let rawSummary = activeSummary?.summaryText ?? ""
        let summaryItems = rawSummary
            .components(separatedBy: " | ")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .bottom, spacing: 10) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.caption2.weight(.bold))
                        Text(AppBranding.heroStatusLabel)
                            .font(.caption.weight(.semibold))
                    }
                    .foregroundStyle(DreamTheme.bentoInkText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.6))
                    .clipShape(Capsule())

                    Text(poseLabel)
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.bentoInkText)
                        .fixedSize(horizontal: false, vertical: true)

                    if !rawSummary.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(rawSummary)
                                .font(.caption)
                                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.78))
                                .lineLimit(2)

                            HStack(spacing: 3) {
                                Text(isHeroExpanded ? "收起详情" : "点击展开详情")
                                Image(systemName: isHeroExpanded ? "chevron.up" : "chevron.down")
                            }
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(DreamTheme.bentoInkText.opacity(0.68))
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        Task { await refreshAll() }
                    } label: {
                        Text(pendingCount > 0 ? "待取 \(pendingCount) 件" : "同步状态")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(DreamTheme.pillDarkFg)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(DreamTheme.pillDarkBg)
                            .clipShape(Capsule())
                    }
                    .disabled(!config.isConfigured || isLoading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture {
                    guard !rawSummary.isEmpty else { return }
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                        isHeroExpanded.toggle()
                    }
                }

                // 无底透明贴纸感 Q 版小人（居中于右侧区域，支持 APNG 动图 + 戳一戳互动）
                ZStack(alignment: .top) {
                    AnimatedChibiView(name: chibiAssetName)
                        .frame(width: 148, height: 184, alignment: .bottom)
                        .scaleEffect(pokeBounce ? 1.07 : 1.0, anchor: .bottom)
                        .rotationEffect(.degrees(pokeBounce ? -3.5 : 0), anchor: .bottom)
                        .shadow(color: Color.black.opacity(0.08), radius: 8, x: 0, y: 4)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            triggerPoke()
                        }

                    if let pokeBubbleText {
                        Text(pokeBubbleText)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(DreamTheme.inkPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.95))
                            .clipShape(Capsule())
                            .overlay(Capsule().stroke(DreamTheme.inkBorder, lineWidth: 1))
                            .shadow(color: Color.black.opacity(0.08), radius: 4, y: 2)
                            .offset(y: -16)
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                            .allowsHitTesting(false)
                    }
                }
            }

            if isHeroExpanded {
                VStack(alignment: .leading, spacing: 8) {
                    if !summaryItems.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            ForEach(Array(summaryItems.enumerated()), id: \.offset) { _, line in
                                HStack(alignment: .top, spacing: 6) {
                                    Circle()
                                        .fill(DreamTheme.bentoInkText.opacity(0.45))
                                        .frame(width: 4, height: 4)
                                        .padding(.top, 6)
                                    Text(line)
                                        .font(.caption)
                                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.9))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }

                    Divider().opacity(0.25)

                    VStack(alignment: .leading, spacing: 4) {
                        heroDigestRow(icon: "location.fill", label: "位置", value: collector.currentPlaceLabel)
                        if let w = activeSummary?.weather, w.ok {
                            let tempStr = w.temp.map { "\(Int($0.rounded()))°" } ?? "--"
                            let rangeStr = (w.tempMin != nil && w.tempMax != nil)
                                ? " (\(Int(w.tempMin!.rounded()))°~\(Int(w.tempMax!.rounded()))°)"
                                : ""
                            heroDigestRow(icon: w.icon, label: "天气", value: "\(w.condition) \(tempStr)\(rangeStr)")
                        } else {
                            heroDigestRow(icon: "cloud.sun", label: "天气", value: "同步位置后显示")
                        }
                        heroDigestRow(
                            icon: "shippingbox.fill",
                            label: "快递",
                            value: (activeSummary?.pendingParcelsCount ?? 0) > 0
                                ? "待取 \(activeSummary?.pendingParcelsCount ?? 0) 件"
                                : "暂无待取"
                        )
                        heroDigestRow(
                            icon: "calendar",
                            label: "日程",
                            value: calendarDigestText
                        )
                        if let homeLine = activeSummary?.home?.line, !homeLine.isEmpty {
                            heroDigestRow(icon: "house.fill", label: "家里", value: homeLine)
                        }
                        heroDigestRow(icon: "clock", label: "同步", value: collector.lastSyncAt)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.55))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onTapGesture {
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.85)) {
                        isHeroExpanded = false
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, 20)
        .padding(.top, 14)
        .padding(.bottom, 16)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .homeCard(color: DreamTheme.bentoBlue, cornerRadius: 26)
    }

    private func heroDigestRow(icon: String, label: String, value: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.68))
                .frame(width: 14)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.65))
            Text(value)
                .font(.caption2.weight(.medium))
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.92))
                .lineLimit(1)
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private func homeIcon(systemName: String, size: CGFloat) -> some View {
        if colorScheme == .dark {
            SketchIconBadge(systemName: systemName, size: size)
        } else {
            Image(systemName: systemName)
                .font(.system(size: size * 0.44, weight: .medium))
                .foregroundStyle(DreamTheme.inkPrimary)
                .frame(width: size, height: size)
                .background {
                    Circle().fill(.white.opacity(0.61))
                        .overlay(Circle().strokeBorder(.white.opacity(0.86), lineWidth: 0.9))
                        .shadow(color: Color.indigo.opacity(0.065), radius: 1.5, y: 1)
                }
        }
    }

    private var bentoQuickRow: some View {
        let w = activeSummary?.weather
        let hasWeather = (w?.ok == true)
        let weatherIcon = hasWeather ? (w?.icon ?? "cloud.sun") : "cloud.sun"
        let tempText = w?.temp.map { "\(Int($0.rounded()))°" } ?? "--°"
        let condText: String = {
            guard hasWeather, let w else { return "点同步获取天气" }
            if let lo = w.tempMin, let hi = w.tempMax {
                return "\(w.condition) · \(Int(lo.rounded()))°~\(Int(hi.rounded()))°"
            }
            return w.condition
        }()

        return HStack(spacing: 12) {
            // 左卡：柔和粉紫 - 实时天气（点击进入天气详情页）
            Button {
                route.append(.weather)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        homeIcon(systemName: weatherIcon, size: 34)
                        Spacer()
                        Text("天气")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.55))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }

                    Spacer(minLength: 6)

                    Text(tempText)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.bentoInkText)
                        .lineLimit(1)
                    Text(condText)
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.75))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .homeCard(color: DreamTheme.bentoLilac, cornerRadius: 24)
            }
            .buttonStyle(.plain)

            // 右卡：暖杏橙 - 待取快递（点一下切到「取件码」页）
            Button {
                onSwitchTab?(.parcels)
            } label: {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        homeIcon(systemName: "shippingbox", size: 34)
                        Spacer()
                        Text(pendingCount > 0 ? "\(pendingCount) 待取" : "已清空")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.55))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }

                    Spacer(minLength: 6)

                    Text(pendingCount > 0 ? "有 \(pendingCount) 件快递" : "暂无待取件")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundStyle(DreamTheme.bentoInkText)
                        .lineLimit(1)
                    Text("点这里 → 取件码")
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .homeCard(color: DreamTheme.bentoOrange, cornerRadius: 24)
            }
            .buttonStyle(.plain)
        }
    }

    /// S17:群聊 bento 直达入口(静态入口 + 本地缓存只读红点;不为此新增轮询)。
    private var groupChatBentoCard: some View {
        NavigationLink(value: HomeRoute.groupChat) {
            HStack(spacing: 12) {
                GroupCollageAvatar(size: 40)

                Text("相亲相爱一家人")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(DreamTheme.bentoInkText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 8)

                if groupUnread > 0 {
                    GroupUnreadBadge(unread: groupUnread)
                        .contentTransition(.numericText())
                        .accessibilityHidden(true)
                }

                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.42))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .homeCard(color: DreamTheme.bentoPink, cornerRadius: 24)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-group-chat")
        .accessibilityLabel(groupChatAccessibilityLabel)
        .animation(.snappy(duration: 0.22), value: groupUnread)
    }

    private var groupChatAccessibilityLabel: String {
        if groupUnread > 0 {
            return "相亲相爱一家人，\(groupUnread) 条未读"
        }
        return "相亲相爱一家人"
    }

    private func refreshGroupBadge() {
        groupUnread = GroupChatService.cachedUnreadCount()
    }

    private var shiftPeriodRow: some View {
        HStack(spacing: 12) {
            // 左卡：排班（沿用原小待办海盐壳子）
            NavigationLink(value: HomeRoute.shifts) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        homeIcon(systemName: "calendar.badge.clock", size: 34)
                        Spacer()
                        Text(shiftTodayText)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.55))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }
                    Text("排班")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Text(shiftSubtitleText)
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .homeCard(color: DreamTheme.bentoSeaSalt, cornerRadius: 24)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("home-shift-card")

            // 右卡：经期
            NavigationLink(value: HomeRoute.periods) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        homeIcon(systemName: "calendar", size: 34)
                        Spacer()
                        Text(periodBadgeText)
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.55))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }
                    Text("生理期")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Text(periodSubText)
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                        .lineLimit(1)
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: 118, alignment: .leading)
                .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .homeCard(color: DreamTheme.bentoPink, cornerRadius: 24)
            }
            .buttonStyle(.plain)
        }
    }

    private var shiftTodayText: String {
        if let today = activeSummary?.shiftSummary?.today {
            return "今日 \(today.displayLabel)"
        }
        return "暂无"
    }

    private var shiftSubtitleText: String {
        if let tomorrow = activeSummary?.shiftSummary?.tomorrow {
            return "明天 \(tomorrow.displayLabel)"
        }
        return "点击查看排班"
    }

    private var periodBadgeText: String {
        if let p = activeSummary?.periodSummary?.predictedNextStart, !p.isEmpty {
            return String(p.prefix(10))
        }
        return "未记录"
    }

    private var periodSubText: String {
        if let s = activeSummary?.periodSummary, s.count > 0 {
            if let avg = s.avgCycleDays, avg > 0 { return "平均周期 \(avg) 天" }
            return "已记录 \(s.count) 次"
        }
        return "点进来记一下"
    }

    private var calendarDigestText: String {
        let total = calendarReader.events.count + calendarReader.reminders.count
        return total > 0 ? "\(total) 项日程" : "今日无日程"
    }

    private var calendarBadgeText: String {
        let total = calendarReader.events.count + calendarReader.reminders.count
        return total > 0 ? "\(total) 项" : "空空的"
    }

    /// 大卡小字：今日事件 + 提醒按时间序拼接（定时项优先，无时间项排末尾），单行截断
    private var calendarSummaryText: String {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? Date()
        var items: [(sortKey: Date, text: String)] = []

        for event in calendarReader.events {
            if event.isAllDay {
                items.append((startOfDay, "全天 \(event.title)"))
            } else {
                items.append((event.startDate, "\(Self.clockText(event.startDate)) \(event.title)"))
            }
        }
        for reminder in calendarReader.reminders {
            if let timeText = reminder.timeText {
                let sortDate = reminder.dueDate ?? startOfDay
                items.append((sortDate, "\(timeText) \(reminder.title)"))
            } else {
                items.append((endOfDay, reminder.title))
            }
        }

        items.sort { lhs, rhs in
            if lhs.sortKey != rhs.sortKey { return lhs.sortKey < rhs.sortKey }
            return lhs.text.localizedStandardCompare(rhs.text) == .orderedAscending
        }
        let parts = items.map(\.text)
        if calendarReader.remindersUnavailable {
            if parts.isEmpty { return "提醒未授权 · 点开去开启" }
            return (["提醒未授权"] + parts).joined(separator: " · ")
        }
        return parts.isEmpty ? "今日无日程" : parts.joined(separator: " · ")
    }

    private static func clockText(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private var calendarBentoCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            calendarCardHeader
            VStack(spacing: 4) {
                calendarWeekdayHeader
                Rectangle()
                    .fill(DreamTheme.bentoInkText.opacity(0.15))
                    .frame(height: 0.5)
                calendarMonthGrid
            }
            Text(calendarSummaryText)
                .font(.caption2)
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.82))
                .lineLimit(1)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .homeCard(color: DreamTheme.bentoLatte, cornerRadius: 22)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home-calendar-card")
    }

    private var calendarCardHeader: some View {
        NavigationLink(value: HomeRoute.calendar) {
            HStack(spacing: 10) {
                homeIcon(systemName: "calendar", size: 34)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text("日历")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Text(Self.monthTitle(calendarReader.monthAnchor))
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                }
                Spacer(minLength: 8)
                Text(calendarBadgeText)
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.6))
                    .clipShape(Capsule())
                    .foregroundStyle(DreamTheme.bentoInkText)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("home-calendar-header")
    }

    private var calendarWeekdayHeader: some View {
        let calendar = Calendar.current
        let firstWeekday = calendar.firstWeekday
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        // weekday 1=周日 ... 7=周六；按系统周首动态起排，周末两列随列位置取红（不硬编码索引）
        let ordered = (0..<7).map { offset -> (symbol: String, isWeekend: Bool) in
            let weekdayIndex = (offset + firstWeekday - 1) % 7
            let weekday = weekdayIndex + 1
            return (symbols[weekdayIndex], weekday == 1 || weekday == 7)
        }
        return LazyVGrid(columns: calendarColumns, alignment: .center, spacing: 0) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, column in
                Text(column.symbol)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(
                        column.isWeekend
                            ? DreamTheme.calendarFestivalRed
                            : DreamTheme.calendarWeekdayBrown
                    )
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarMonthGrid: some View {
        let calendar = Calendar.current
        let monthStart = calendarReader.monthAnchor
        let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
        let firstWeekday = calendar.component(.weekday, from: monthStart)
        let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7
        let today = Date()
        let lunarNames = LunarCalendarHelper.monthNames(forMonthAt: monthStart, calendar: calendar)
        return LazyVGrid(columns: calendarColumns, alignment: .center, spacing: 2) {
            ForEach(0..<(leadingBlanks + dayCount), id: \.self) { index in
                if index < leadingBlanks {
                    Color.clear
                        .frame(height: Self.calendarDayCellHeight)
                } else {
                    let day = index - leadingBlanks + 1
                    if let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) {
                        calendarDayCell(
                            day: day,
                            date: date,
                            today: today,
                            calendar: calendar,
                            lunarText: lunarNames[calendar.startOfDay(for: date)] ?? ""
                        )
                    }
                }
            }
        }
    }

    private var calendarColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(minimum: 0), spacing: 0), count: 7)
    }

    private static let calendarDayCellHeight: CGFloat = 44

    private func calendarDayCell(
        day: Int,
        date: Date,
        today: Date,
        calendar: Calendar,
        lunarText: String
    ) -> some View {
        let isToday = calendar.isDate(date, inSameDayAs: today)
        let isRest = calendarReader.isRestDay(date)
        let isBusy = calendarReader.monthBusyDays.contains(calendar.startOfDay(for: date))
        let numberColor: Color = isToday
            ? Color.white
            : (isRest ? DreamTheme.calendarFestivalRed : DreamTheme.bentoInkText)
        let lunarColor: Color = isRest
            ? DreamTheme.calendarFestivalRed.opacity(0.82)
            : DreamTheme.bentoInkText.opacity(0.58)
        return NavigationLink(value: HomeRoute.calendarDate(date)) {
            VStack(spacing: 0) {
                ZStack {
                    if isToday {
                        Circle()
                            .fill(DreamTheme.terracotta)
                            .frame(width: 22, height: 22)
                    }
                    Text("\(day)")
                        // S22.1: 密集历网格几何固定（格高 44 / 今天圆 22 / 数字框 18），
                        // 数字必须用固定字号：.footnote 随 Dynamic Type 放大（大字号/辅助功能
                        // 档位可达 30pt+），两位数会撑破 18pt 框截成「…」（真机大字号病灶）。
                        // 13pt = 默认档 footnote 原值；放大档网格不膨胀不截断，
                        // 与农历 8pt 固定字号同策略；语义由完整 a11y label 承担。
                        // S22.2: 圆/框 26→22 + spacing 1→0 + 格高 46→44（数字↔农历行距收紧）。
                        .font(.system(size: 13, weight: .bold))
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                        .foregroundStyle(numberColor)
                        .frame(width: 18, height: 18)
                        .overlay(alignment: .topTrailing) {
                            Circle()
                                .fill(DreamTheme.terracotta)
                                .frame(width: 3.5, height: 3.5)
                                // S22.2: 今天圆 26→22，busy 点今天分支 offset 3.5→2.1 同步贴圆（外漂回归修复）
                                .offset(x: isToday ? 2.1 : 2.5, y: isToday ? -2.1 : -2.5)
                                .opacity(isBusy ? 1 : 0)
                        }
                }
                .frame(width: 22, height: 22)
                Text(lunarText)
                    .font(.system(size: 8, weight: .light))
                    .foregroundStyle(lunarColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.calendarDayCellHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            Self.calendarDayAccessibilityLabel(
                day: day,
                isToday: isToday,
                isBusy: isBusy,
                lunarText: lunarText
            )
        )
        .accessibilityIdentifier("home-calendar-day-\(day)")
    }

    private static func monthTitle(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.year, .month], from: date)
        return "\(comps.year ?? 2027)年\(comps.month ?? 1)月"
    }

    private static func calendarDayAccessibilityLabel(
        day: Int,
        isToday: Bool,
        isBusy: Bool,
        lunarText: String
    ) -> String {
        var parts = ["\(day)日"]
        if isToday { parts.append("今天") }
        if isBusy { parts.append("有日程") }
        if !lunarText.isEmpty { parts.append("农历\(lunarText)") }
        return parts.joined(separator: "，")
    }

    /// 农历日名/月名本地计算（不走 EventKit、不联网、无权限）：
    /// Calendar 与两个 DateFormatter 只建一次复用；整月结果按 startOfDay 键缓存，月锚点变化才重算。
    private enum LunarCalendarHelper {
        private static let dayNames: [String] = [
            "初一", "初二", "初三", "初四", "初五", "初六", "初七", "初八", "初九", "初十",
            "十一", "十二", "十三", "十四", "十五", "十六", "十七", "十八", "十九", "二十",
            "廿一", "廿二", "廿三", "廿四", "廿五", "廿六", "廿七", "廿八", "廿九", "三十"
        ]

        private static let chineseCalendar: Calendar = {
            var calendar = Calendar(identifier: .chinese)
            calendar.locale = Locale(identifier: "zh_CN")
            calendar.timeZone = .current
            return calendar
        }()

        private static let dayFormatter: DateFormatter = {
            let formatter = DateFormatter()
            formatter.calendar = chineseCalendar
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.timeZone = .current
            formatter.dateFormat = "d"
            return formatter
        }()

        private static let monthFormatter: DateFormatter = {
            let formatter = DateFormatter()
            formatter.calendar = chineseCalendar
            formatter.locale = Locale(identifier: "zh_CN")
            formatter.timeZone = .current
            formatter.dateFormat = "MMMM"
            return formatter
        }()

        private static var cachedMonthAnchor: Date?
        private static var cachedMonthNames: [Date: String] = [:]

        static func monthNames(forMonthAt anchor: Date, calendar: Calendar) -> [Date: String] {
            guard let monthStart = calendar.date(
                from: calendar.dateComponents([.year, .month], from: anchor)
            ) else { return [:] }
            if cachedMonthAnchor == monthStart, !cachedMonthNames.isEmpty {
                return cachedMonthNames
            }
            let dayCount = calendar.range(of: .day, in: .month, for: monthStart)?.count ?? 0
            var names: [Date: String] = [:]
            names.reserveCapacity(dayCount)
            for offset in 0..<dayCount {
                guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { continue }
                names[calendar.startOfDay(for: date)] = lunarName(for: date)
            }
            cachedMonthAnchor = monthStart
            cachedMonthNames = names
            return names
        }

        private static func lunarName(for date: Date) -> String {
            let day = Int(dayFormatter.string(from: date)) ?? 1
            if day == 1 {
                return monthFormatter.string(from: date)
            }
            let index = day - 1
            return dayNames.indices.contains(index) ? dayNames[index] : "\(day)"
        }
    }

    private var healthBentoCard: some View {
        let h = collector.latestHealth
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "figure.walk.circle.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(DreamTheme.bentoInkText)
                VStack(alignment: .leading, spacing: 1) {
                    Text("健康与运动")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Text(h.hasAnyData ? "来自 iPhone / Apple Watch 健康" : "点击授权并同步步数、睡眠与锻炼")
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.75))
                        .lineLimit(1)
                }
                Spacer()
                Button {
                    Task {
                        let ok = await collector.requestHealthPermission()
                        await collector.refreshHealthSnapshot()
                        if ok {
                            try? await collector.buildAndSendReport(triggerReason: "manual")
                            showToast("健康数据已同步")
                        } else {
                            showToast("未获取健康权限")
                        }
                    }
                } label: {
                    Text(h.hasAnyData ? "刷新" : "授权")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.6))
                        .clipShape(Capsule())
                        .foregroundStyle(DreamTheme.bentoInkText)
                }
            }

            HStack(spacing: 8) {
                healthMetricTile(
                    icon: "shoeprints.fill",
                    label: "今日步数",
                    value: h.steps.map { "\($0)" } ?? "--",
                    unit: "步"
                )
                healthMetricTile(
                    icon: "flame.fill",
                    label: "活动能量",
                    value: h.activeEnergyKcal.map { "\($0)" } ?? "--",
                    unit: "千卡"
                )
                healthMetricTile(
                    icon: "timer",
                    label: "锻炼时长",
                    value: h.exerciseMinutes.map { "\($0)" } ?? "--",
                    unit: "分钟"
                )
            }

            HStack(spacing: 8) {
                healthMetricTile(
                    icon: "heart.fill",
                    label: "最近心率",
                    value: h.heartRateBpm.map { "\($0)" } ?? "--",
                    unit: "bpm"
                )
                let slp = summary?.sleepStatus
                let fallbackHours = slp?.lastNight?.hours
                let sleepLabel: String = {
                    if h.sleepHours != nil { return "昨晚睡眠" }
                    if let src = slp?.lastNight?.source {
                        if src == "healthkit" { return "昨晚睡眠" }
                        return slp?.lastNight?.isInferred == true ? "昨晚睡眠·推测" : "昨晚睡眠·手动"
                    }
                    return "昨晚睡眠"
                }()
                let sleepValue: String = {
                    if let hrs = h.sleepHours { return String(format: "%.1f", hrs) }
                    if let hrs = fallbackHours { return String(format: "%.1f", hrs) }
                    if slp?.state == "asleep" { return "已入睡" }
                    if slp?.state == "probably_asleep" { return "疑已睡" }
                    return "--"
                }()
                let sleepUnit: String = (h.sleepHours != nil || fallbackHours != nil) ? "小时" : ""
                healthMetricTile(
                    icon: "bed.double.fill",
                    label: sleepLabel,
                    value: sleepValue,
                    unit: sleepUnit
                )
            }

            if config.isConfigured {
                HStack(spacing: 8) {
                    let slp = summary?.sleepStatus
                    let statusTag: String = {
                        guard let slp else { return "手机静默推测已启用" }
                        if slp.state == "asleep", let hm = slp.stateSinceHm, !hm.isEmpty {
                            return "已标记入睡（\(hm) 起）"
                        }
                        if slp.state == "probably_asleep", let hm = slp.stateSinceHm, !hm.isEmpty {
                            return "可能睡着了（\(hm) 起）"
                        }
                        if let ln = slp.lastNight, let s = ln.startHm, let e = ln.endHm, !s.isEmpty, !e.isEmpty {
                            let tag = ln.isInferred == true ? "推测" : (ln.source == "healthkit" ? "手表" : "手动")
                            let wakes = (ln.wakesCount ?? 0) > 0 ? " · 醒\(ln.wakesCount!)次" : ""
                            return "\(tag) \(s)→\(e)\(wakes)"
                        }
                        return "无手表时可点右侧快捷打卡"
                    }()
                    Image(systemName: slp?.state == "asleep" || slp?.state == "probably_asleep" ? "moon.zzz.fill" : "moon.stars")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                    Text(statusTag)
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.78))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Button {
                        Task { await sendSleepEvent("sleep_start", toast: "晚安，已记下入睡") }
                    } label: {
                        Text("睡啦")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(slp?.state == "asleep" ? 0.92 : 0.62))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }
                    Button {
                        Task { await sendSleepEvent("wake_up", toast: "早安，已记下起床") }
                    } label: {
                        Text("醒啦")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.62))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                    }
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "figure.run")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.75))
                if let wName = h.latestWorkoutName, let wMin = h.latestWorkoutMinutes {
                    Text("最近锻炼：\(wName) · \(wMin) 分钟" + (h.latestWorkoutDateText.map { "（\($0)）" } ?? ""))
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.85))
                        .lineLimit(1)
                } else {
                    Text("暂无近期锻炼记录，戴上手表运动后会自动显示。")
                        .font(.caption2)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                        .lineLimit(1)
                }
                Spacer()
            }
        }
        .padding(14)
        .homeCard(color: DreamTheme.bentoMint, cornerRadius: 24)
    }

    private func healthMetricTile(icon: String, label: String, value: String, unit: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2)
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                    .lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(DreamTheme.bentoInkText)
                    .monospacedDigit()
                    .lineLimit(1)
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.68))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.5))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// home.line 形如「家：灯全关，扫地机在充电座，...」，卡片里去掉「家：」前缀（快照缺失时兜底用）
    private var homeLineText: String? {
        guard let line = activeSummary?.home?.line, !line.isEmpty else { return nil }
        return line.hasPrefix("家：") ? String(line.dropFirst(2)) : line
    }

    private enum HomeTileTone {
        case normal
        case notice
        case alert
    }

    private var smartHomeBentoCard: some View {
        Button {
            route.append(.smartHome)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center, spacing: 8) {
                    homeIcon(systemName: "house", size: 32)
                    Text(AppBranding.smartHomeTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.bentoInkText)
                    Spacer(minLength: 4)
                    if activeSummary?.home?.snapshot?.tv?.state == "playing" {
                        HStack(spacing: 3) {
                            Image(systemName: "tv.fill")
                                .font(.caption2)
                            Text("在播放")
                                .font(.caption2.weight(.bold))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(DreamTheme.starGold.opacity(0.28))
                        .clipShape(Capsule())
                        .foregroundStyle(DreamTheme.bentoInkText)
                    }
                    HStack(spacing: 4) {
                        Text(activeSummary?.home?.ok == true ? "在看着呢" : "未连接")
                            .font(.caption2.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.58))
                            .clipShape(Capsule())
                            .foregroundStyle(DreamTheme.bentoInkText)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(DreamTheme.bentoInkText.opacity(0.45))
                    }
                }

                if let snap = activeSummary?.home?.snapshot {
                    let petkitTile = makePetkitTile(snap.petkitSummary)
                    let vacuumTile = makeVacuumTile(snap.vacuum)
                    let windowTile = makeWindowTile(snap.windows)
                    let lightDoorbellTile = makeLightDoorbellTile(lights: snap.lights, doorbell: snap.doorbellSummary)

                    VStack(spacing: 8) {
                        HStack(spacing: 8) {
                            homeStatusTile(
                                icon: petkitTile.icon,
                                title: petkitTile.title,
                                primary: petkitTile.primary,
                                secondary: petkitTile.secondary,
                                tone: petkitTile.tone
                            )
                            homeStatusTile(
                                icon: vacuumTile.icon,
                                title: vacuumTile.title,
                                primary: vacuumTile.primary,
                                secondary: vacuumTile.secondary,
                                tone: vacuumTile.tone
                            )
                        }
                        HStack(spacing: 8) {
                            homeStatusTile(
                                icon: windowTile.icon,
                                title: windowTile.title,
                                primary: windowTile.primary,
                                secondary: windowTile.secondary,
                                tone: windowTile.tone
                            )
                            homeStatusTile(
                                icon: lightDoorbellTile.icon,
                                title: lightDoorbellTile.title,
                                primary: lightDoorbellTile.primary,
                                secondary: lightDoorbellTile.secondary,
                                tone: lightDoorbellTile.tone
                            )
                        }
                    }
                } else {
                    Text(homeLineText ?? "正在同步家居状态...")
                        .font(.footnote)
                        .foregroundStyle(DreamTheme.bentoInkText.opacity(0.82))
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .homeCard(color: DreamTheme.bentoButter, cornerRadius: 24)
        }
        .buttonStyle(.plain)
        .opacity(activeSummary?.home?.ok == true ? 1.0 : 0.72)
    }

    private func makePetkitTile(_ p: HomePetkitSummary?) -> (icon: String, title: String, primary: String, secondary: String, tone: HomeTileTone) {
        guard let p = p else {
            return ("pawprint.fill", "猫厕所", "暂无数据", "等待同步", .normal)
        }
        var alerts = p.alerts ?? []
        if alerts.isEmpty {
            if p.wastebinFilled == true { alerts.append("集便仓满") }
            if p.sandLack == true { alerts.append("缺砂") }
        }
        let subParts: [String] = [
            p.lastUsedBy.flatMap { $0.isEmpty ? nil : "\($0)刚去过" },
            p.timesUsed.map { "今日\($0)次" }
        ].compactMap { $0 }
        let secondary = subParts.isEmpty ? "一切正常" : subParts.joined(separator: " · ")

        if !alerts.isEmpty {
            return ("pawprint.fill", "猫厕所", alerts.joined(separator: " · "), secondary, .alert)
        }
        if p.occupied == true {
            return ("pawprint.fill", "猫厕所", "使用中", secondary, .notice)
        }
        return ("pawprint.fill", "猫厕所", "状态正常", secondary, .normal)
    }

    private func makeVacuumTile(_ v: HomeVacuumInfo?) -> (icon: String, title: String, primary: String, secondary: String, tone: HomeTileTone) {
        guard let v = v else {
            return ("circle.dashed.inset.filled", "扫地机器人", "暂无数据", "等待同步", .normal)
        }
        let stateText: String = {
            switch v.state {
            case "docked": return "充电座"
            case "cleaning": return "清扫中"
            case "returning": return "回充中"
            case "paused": return "已暂停"
            case "error": return "异常"
            case "idle": return "待机"
            default: return v.state ?? "未知"
            }
        }()
        let overdue = v.cleanOverdue == true
        let secondary: String = {
            if let days = v.lastCleanDays {
                return overdue ? "\(days)天未扫 · 该打扫了" : "上次\(days)天前"
            }
            return "随时待命"
        }()
        let tone: HomeTileTone = (v.state == "error" || overdue) ? .alert : (v.state == "cleaning" ? .notice : .normal)
        return ("circle.dashed.inset.filled", "扫地机器人", stateText, secondary, tone)
    }

    private func makeWindowTile(_ w: HomeWindowsInfo?) -> (icon: String, title: String, primary: String, secondary: String, tone: HomeTileTone) {
        guard let w = w else {
            return ("macwindow", "窗户", "暂无数据", "等待同步", .normal)
        }
        let openCount = w.open ?? 0
        if openCount > 0 {
            let shortNames = (w.openNames ?? []).map { $0.replacingOccurrences(of: "开窗器", with: "") }
            let detail = shortNames.isEmpty ? "留意关窗" : shortNames.joined(separator: "、")
            return ("macwindow", "窗户", "开着 \(openCount) 扇", detail, .notice)
        }
        let total = w.total ?? 0
        let detail = total > 0 ? "共 \(total) 扇监测中" : "均已关闭"
        return ("macwindow", "窗户", "全部已关", detail, .normal)
    }

    private func makeLightDoorbellTile(lights: HomeLightsInfo?, doorbell: HomeDoorbellSummary?) -> (icon: String, title: String, primary: String, secondary: String, tone: HomeTileTone) {
        let onCount = lights?.on ?? 0
        let lightText = onCount > 0 ? "开着 \(onCount) 盏灯" : "灯全关"
        let battery = doorbell?.battery
        let lowBattery = (battery ?? 100) <= 20
        let doorbellText: String = {
            guard let b = battery else { return "门铃电量未知" }
            return lowBattery ? "门铃 \(b)% · 快充电" : "门铃电量 \(b)%"
        }()
        let icon = onCount > 0 ? "lightbulb.fill" : "lightbulb"
        let tone: HomeTileTone = lowBattery ? .alert : (onCount > 0 ? .notice : .normal)
        return (icon, "灯光 · 门铃", lightText, doorbellText, tone)
    }

    private func homeStatusTile(
        icon: String,
        title: String,
        primary: String,
        secondary: String,
        tone: HomeTileTone
    ) -> some View {
        let bg: Color = {
            switch tone {
            case .alert: return DreamTheme.terracotta.opacity(0.16)
            case .notice, .normal: return Color.white.opacity(0.55)
            }
        }()
        let border: Color = {
            switch tone {
            case .alert: return DreamTheme.terracotta.opacity(0.45)
            case .notice, .normal: return Color.white.opacity(0.35)
            }
        }()
        let accent: Color = {
            switch tone {
            case .alert: return DreamTheme.terracotta
            case .notice: return Color(red: 0.72, green: 0.48, blue: 0.14)
            case .normal: return DreamTheme.bentoInkText.opacity(0.65)
            }
        }()

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DreamTheme.bentoInkText.opacity(0.72))
                    .lineLimit(1)
                Spacer(minLength: 2)
                if tone == .alert {
                    Circle()
                        .fill(DreamTheme.terracotta)
                        .frame(width: 6, height: 6)
                } else if tone == .notice {
                    Circle()
                        .fill(DreamTheme.starGold)
                        .frame(width: 6, height: 6)
                }
            }
            Text(primary)
                .font(.footnote.weight(.bold))
                .foregroundStyle(tone == .alert ? DreamTheme.terracotta : DreamTheme.bentoInkText)
                .lineLimit(2)
                .minimumScaleFactor(0.88)
                .fixedSize(horizontal: false, vertical: true)
            Text(secondary)
                .font(.caption2)
                .foregroundStyle(DreamTheme.bentoInkText.opacity(0.68))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(bg)
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
    }

    private var companionNoteCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "envelope.open.fill")
                        .font(.caption)
                        .foregroundStyle(DreamTheme.sageGreen)
                    Text(AppBranding.noteCardTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(DreamTheme.inkPrimary)
                }
                Spacer()
                if let ts = activeSummary?.companionNote?.createdAt {
                    Text(String(ts.prefix(16)).replacingOccurrences(of: "T", with: " "))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(DreamTheme.inkSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(DreamTheme.softSurface)
                        .clipShape(Capsule())
                }
            }

            Text(activeSummary?.companionNote?.message ?? AppBranding.defaultNote)
                .font(.subheadline)
                .lineSpacing(3)
                .foregroundStyle(DreamTheme.inkPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let errorMsg {
                Text(errorMsg)
                    .font(.caption)
                    .foregroundStyle(DreamTheme.terracotta)
            }
        }
        .padding(16)
        .homeCard(color: DreamTheme.noteCardGreen, cornerRadius: 22)
    }

    private func refreshAll() async {
        guard config.isConfigured else { return }
        if isLoading { return }
        isLoading = true
        errorMsg = nil
        defer { isLoading = false }
        do {
            async let sumTask = SyncScheduler.shared.refreshSummary(force: true)
            async let shTask = DreamAPIClient.shared.fetchSmartHome()
            summary = try await sumTask
            smartHome = try? await shTask
        } catch {
            let isCancellation = error is CancellationError || (error as? URLError)?.code == .cancelled
            if !Task.isCancelled, !isCancellation {
                errorMsg = error.localizedDescription
            }
        }
        // 健康快照单独异步刷新，避免 HealthKit 回调挂起时右上角刷新图标一直转圈
        Task { @MainActor in
            await collector.refreshHealthSnapshot()
        }
    }

    /// 调度器慢档/回前台触发的摘要刷新(不重复拉智能家居/健康，避免 15s 级额外开销)
    private func refreshSummaryFromScheduler() async {
        guard config.isConfigured else { return }
        if let fresh = try? await SyncScheduler.shared.refreshSummaryInForeground(force: false) {
            summary = fresh
            errorMsg = nil
        }
    }

    private func toggleSmartHome(_ device: SmartHomeDevice) async {
        do {
            try await DreamAPIClient.shared.triggerSmartHomeAction(entityId: device.entityId)
            showToast("已触发 \(device.name)")
            smartHome = try? await DreamAPIClient.shared.fetchSmartHome()
        } catch {
            errorMsg = error.localizedDescription
        }
    }

    private func triggerPoke() {
        let impact = UIImpactFeedbackGenerator(style: .soft)
        impact.impactOccurred()
        let line = pokeLines[pokeIndex % pokeLines.count]
        pokeIndex += 1

        withAnimation(.spring(response: 0.18, dampingFraction: 0.42)) {
            pokeBounce = true
            pokeBubbleText = line
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) {
                pokeBounce = false
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if pokeBubbleText == line {
                withAnimation(.easeOut(duration: 0.25)) {
                    pokeBubbleText = nil
                }
            }
        }
    }

    private func showToast(_ text: String) {
        withAnimation { toastMsg = text }
        Task {
            try? await Task.sleep(for: .seconds(2))
            await MainActor.run { withAnimation { toastMsg = nil } }
        }
    }

    private func sendSleepEvent(_ event: String, toast: String) async {
        do {
            _ = try await DreamAPIClient.shared.sendSleepSignal(event: event, source: "manual")
            showToast(toast)
            if let fresh = try? await DreamAPIClient.shared.fetchSummary() {
                summary = fresh
            }
        } catch {
            errorMsg = error.localizedDescription
        }
    }
}
