import Foundation
import Combine
import CoreLocation
import HealthKit
import UIKit
import Network
import NetworkExtension
import EventKit
import UserNotifications

@MainActor
final class SignalCollector: NSObject, ObservableObject {
    static let shared = SignalCollector()

    @Published var currentPlaceLabel: String = "未知"
    @Published var healthAuthorized: Bool = false
    @Published var locationStatus: CLAuthorizationStatus = .notDetermined
    @Published var lastSyncAt: String = "尚未同步"
    @Published var activeMonitoredRegionCount: Int = 0
    @Published var latestHealth: HealthSnapshot = HealthSnapshot()
    /// 最近一次读取到的当前 WiFi SSID；nil 表示读不到（无 WiFi/未授权/系统限制/超时），判定自动回退 GPS 围栏
    @Published private(set) var currentWiFiSSID: String? = nil

    struct HealthSnapshot: Equatable {
        var steps: Int? = nil
        var heartRateBpm: Int? = nil
        var sleepHours: Double? = nil
        var activeEnergyKcal: Int? = nil
        var exerciseMinutes: Int? = nil
        var latestWorkoutName: String? = nil
        var latestWorkoutMinutes: Int? = nil
        var latestWorkoutDateText: String? = nil
        var updatedAt: Date? = nil

        var hasAnyData: Bool {
            steps != nil || heartRateBpm != nil || sleepHours != nil ||
            activeEnergyKcal != nil || exerciseMinutes != nil || latestWorkoutName != nil
        }
    }

    private let locationManager = CLLocationManager()
    private let healthStore = HKHealthStore()
    private let pathMonitor = NWPathMonitor()
    private var currentNetworkType: String = "unknown"
    private var lastLocation: CLLocation?
    private var lastReportedLocation: CLLocation?
    private var lastAutoReportAt: Date?
    private let geocoder = CLGeocoder()
    private var wifiRefreshGeneration = 0
    private var wifiFetchTask: Task<String?, Never>?
    private var cachedGeo: (lat: Double, lon: Double, city: String?, district: String?, poi: String?, at: Date)?
    private var stationRegions: [String: (name: String, radius: Double)] = [:]
    private var homeFeedTimerCancellable: AnyCancellable?
    private var homeFeedActiveObserver: NSObjectProtocol?

    override private init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        locationManager.distanceFilter = 120
        locationStatus = locationManager.authorizationStatus
        configureBackgroundLocationIfAvailable()
        UNUserNotificationCenter.current().delegate = self
        startHomeFeedMonitor()
        UIDevice.current.isBatteryMonitoringEnabled = true
        startNetworkMonitor()
        updateFencesMonitoring(DreamConfigStore.shared.fences)
    }

    private func configureBackgroundLocationIfAvailable() {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String] ?? []
        if modes.contains("location") {
            locationManager.allowsBackgroundLocationUpdates = true
            locationManager.pausesLocationUpdatesAutomatically = false
        }
        let status = locationManager.authorizationStatus
        if status == .authorizedAlways || status == .authorizedWhenInUse {
            if CLLocationManager.significantLocationChangeMonitoringAvailable() {
                locationManager.startMonitoringSignificantLocationChanges()
            }
        }
    }

    private func startNetworkMonitor() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            let kind: String
            if path.status != .satisfied {
                kind = "offline"
            } else if path.usesInterfaceType(.wifi) {
                kind = "wifi"
            } else if path.usesInterfaceType(.cellular) {
                kind = "cellular"
            } else {
                kind = "other"
            }
            Task { @MainActor in
                guard let self else { return }
                let changed = self.currentNetworkType != kind
                self.currentNetworkType = kind
                // 网络类型变化时顺带刷新 SSID；WiFi 下每次路径回调也刷新以捕捉换网
                if changed || kind == "wifi" {
                    await self.refreshCurrentWiFiSSID()
                }
            }
        }
        pathMonitor.start(queue: DispatchQueue(label: "dl.netmon"))
    }

    /// 读取当前 WiFi SSID 并刷新缓存，返回**最新一次**刷新的结果（nil 表示读不到）。
    /// 定位未授权/非精确授权、无 WiFi、系统返回 nil、空串、超时等任何失败都只置 nil，不抛错不弹窗不阻塞。
    /// 并发刷新采用“最新代次优先”：被更新刷新抢占的调用不会返回旧缓存，而是跟随等待最新任务的结果。
    @discardableResult
    func refreshCurrentWiFiSSID() async -> String? {
        wifiRefreshGeneration += 1
        let generation = wifiRefreshGeneration
        let newTask: Task<String?, Never>
        if canReadWiFiSSID {
            newTask = Task { await WiFiSSIDReader.fetchCurrentSSID() }
        } else {
            currentWiFiSSID = nil
            newTask = Task { nil }
        }
        wifiFetchTask = newTask

        var task = newTask
        var awaitedGeneration = generation
        while true {
            let value = await task.value
            if awaitedGeneration == wifiRefreshGeneration {
                currentWiFiSSID = value
                return value
            }
            // 期间已有更新的刷新启动：改等最新任务，绝不把旧缓存或旧结果交给调用方
            awaitedGeneration = wifiRefreshGeneration
            task = wifiFetchTask ?? task
        }
    }

    /// SSID 读取前置条件：沿用现有定位授权，不新增权限申请；系统要求精确位置授权
    private var canReadWiFiSSID: Bool {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            return locationManager.accuracyAuthorization == .fullAccuracy
        default:
            return false
        }
    }

    func requestLocationPermission() {
        locationManager.requestAlwaysAuthorization()
        configureBackgroundLocationIfAvailable()
        locationManager.requestLocation()
    }

    /// App 回到前台时静默刷新围栏与节流上报
    func handleAppDidBecomeActive() {
        configureBackgroundLocationIfAvailable()
        updateFencesMonitoring(DreamConfigStore.shared.fences)
        locationManager.requestLocation()
        guard DreamConfigStore.shared.isConfigured else { return }
        if let last = lastAutoReportAt, Date().timeIntervalSince(last) < 90 {
            return
        }
        lastAutoReportAt = Date()
        Task {
            try? await self.buildAndSendReport(triggerReason: "app_active")
        }
    }

    func requestNotificationPermission() async -> Bool {
        await withCheckedContinuation { cont in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                cont.resume(returning: granted)
            }
        }
    }

    func requestHealthPermission(includeWrite: Bool = true) async -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { return false }
        var readTypes = Set<HKObjectType>()
        var shareTypes = Set<HKSampleType>()
        if let step = HKObjectType.quantityType(forIdentifier: .stepCount) { readTypes.insert(step) }
        if let hr = HKObjectType.quantityType(forIdentifier: .heartRate) { readTypes.insert(hr) }
        if let sleep = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) { readTypes.insert(sleep) }
        if let energy = HKObjectType.quantityType(forIdentifier: .activeEnergyBurned) { readTypes.insert(energy) }
        if let exTime = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) { readTypes.insert(exTime) }
        readTypes.insert(HKObjectType.workoutType())
        if let cycle = HKObjectType.categoryType(forIdentifier: .menstrualFlow) {
            readTypes.insert(cycle)
            if includeWrite {
                shareTypes.insert(cycle)
            }
        }
        do {
            try await healthStore.requestAuthorization(toShare: shareTypes, read: readTypes)
            healthAuthorized = true
            return true
        } catch {
            return false
        }
    }

    /// 申请日历（今日日程）读取权限
    func requestCalendarPermission() async -> Bool {
        let store = EKEventStore()
        do {
            let ok = try await store.requestFullAccessToEvents()
            return ok
        } catch {
            return false
        }
    }

    /// 统一调度 iOS 单 App 最多 20 个地理围栏配额：
    /// 优先级：1) 家 & 当前有待取快递的驿站 -> 2) 高频自定义地点 -> 3) 其余启用驿站 -> 4) 普通自定义地点
    func updateFencesMonitoring(_ fences: [FencePlace]) {
        for region in locationManager.monitoredRegions {
            locationManager.stopMonitoring(for: region)
        }
        stationRegions.removeAll()

        let maxQuota = 20
        var remaining = maxQuota
        let pendingMap = DreamConfigStore.shared.cachedSummary?.pendingByStation ?? [:]
        let enabledPlaces = fences.filter { $0.enabled }
        let enabledStations = DreamConfigStore.shared.stationFences.filter {
            $0.enabled && (abs($0.latitude) > 0.0001 || abs($0.longitude) > 0.0001)
        }

        enum Candidate {
            case place(FencePlace, Int)
            case station(StationFence, Int)
            var score: Int {
                switch self {
                case .place(_, let s), .station(_, let s): return s
                }
            }
        }

        var candidates: [Candidate] = []
        for p in enabledPlaces {
            let score = p.isHome ? 100 : (p.priority >= 2 ? 70 : 40)
            candidates.append(.place(p, score))
        }
        for st in enabledStations {
            let hasPending = pendingMap.contains { key, val in
                !val.isEmpty && Self.stationNameMatches(fenceName: st.stationName, parcelStation: key)
            }
            let score = hasPending ? 95 : 55
            candidates.append(.station(st, score))
        }
        candidates.sort { $0.score > $1.score }

        let current = (lastLocation ?? locationManager.location)?.coordinate
        for item in candidates {
            guard remaining > 0 else { break }
            switch item {
            case .place(let fence, _):
                let center = CLLocationCoordinate2D(latitude: fence.latitude, longitude: fence.longitude)
                guard CLLocationCoordinate2DIsValid(center) else { continue }
                let region = CLCircularRegion(
                    center: center,
                    radius: max(50, min(fence.radiusMeters, locationManager.maximumRegionMonitoringDistance > 0 ? locationManager.maximumRegionMonitoringDistance : 5000)),
                    identifier: fence.id.uuidString
                )
                region.notifyOnEntry = true
                region.notifyOnExit = true
                locationManager.startMonitoring(for: region)
                remaining -= 1
            case .station(let f, _):
                let center = CLLocationCoordinate2D(latitude: f.latitude, longitude: f.longitude)
                guard CLLocationCoordinate2DIsValid(center) else { continue }
                let region = CLCircularRegion(
                    center: center,
                    radius: max(50, min(f.radiusMeters, 2000)),
                    identifier: "station-\(f.id.uuidString)"
                )
                region.notifyOnEntry = true
                region.notifyOnExit = false
                locationManager.startMonitoring(for: region)
                stationRegions[region.identifier] = (f.stationName, f.radiusMeters)
                if let c = current,
                   CLLocation(latitude: center.latitude, longitude: center.longitude)
                    .distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude)) <= max(50, f.radiusMeters) {
                    stationRegions["inside-station-\(f.id.uuidString)"] = (f.stationName, f.radiusMeters)
                }
                remaining -= 1
            }
        }
        activeMonitoredRegionCount = maxQuota - remaining
    }

    func currentCoordinate() -> CLLocationCoordinate2D? {
        locationManager.requestLocation()
        return lastLocation?.coordinate ?? locationManager.location?.coordinate
    }

    func buildAndSendReport(triggerReason: String = "manual") async throws {
        let nowISO = ISO8601DateFormatter().string(from: Date())
        let dev = UIDevice.current
        let batteryLevel = dev.batteryLevel >= 0 ? Int((dev.batteryLevel * 100).rounded()) : -1
        let batteryStateStr: String
        switch dev.batteryState {
        case .charging: batteryStateStr = "charging"
        case .full: batteryStateStr = "full"
        case .unplugged: batteryStateStr = "unplugged"
        default: batteryStateStr = "unknown"
        }

        // 每次判定前实时读一次 SSID（失败安全置 nil，回退 GPS 围栏）；直接使用本次最新返回值判定
        let freshSSID = await refreshCurrentWiFiSSID()
        let placeInfo = resolvePlaceSemantic(ssid: freshSSID)
        let healthSnap = await refreshHealthSnapshot()
        let steps = healthSnap.steps.map(Double.init)
        let hr = healthSnap.heartRateBpm.map(Double.init)
        let sleepHours = healthSnap.sleepHours
        let cycle = await fetchCycleInfo()
        let calEvents = await fetchTodayCalendarEvents()
        let geo = await reverseGeocodeCurrent()

        var signals: [String: SignalPayload] = [
            "device.battery": SignalPayload(
                status: batteryLevel >= 0 ? "ok" : "unavailable",
                value: batteryLevel >= 0 ? AnyCodable(["level": batteryLevel, "state": batteryStateStr]) : nil,
                observedAt: nowISO
            ),
            "device.network": SignalPayload(
                status: "ok",
                value: AnyCodable(["type": currentNetworkType]),
                observedAt: nowISO
            ),
            "location.place": SignalPayload(
                status: placeInfo.status,
                value: AnyCodable(["place_name": placeInfo.name, "is_home": placeInfo.isHome]),
                observedAt: nowISO
            )
        ]

        if let steps {
            signals["health.steps"] = SignalPayload(
                status: "ok",
                value: AnyCodable(["steps": Int(steps)]),
                observedAt: nowISO
            )
        } else {
            signals["health.steps"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        if let hr {
            signals["health.heart_rate"] = SignalPayload(
                status: "ok",
                value: AnyCodable(["bpm": Int(hr.rounded())]),
                observedAt: nowISO
            )
        }

        // 昨晚睡眠
        if let sleepHours {
            signals["health.sleep"] = SignalPayload(
                status: "ok",
                value: AnyCodable(["hours": (sleepHours * 10).rounded() / 10]),
                observedAt: nowISO
            )
        } else {
            signals["health.sleep"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        // 今日活动能量与锻炼时长（Apple Watch / 手机健康）
        if healthSnap.activeEnergyKcal != nil || healthSnap.exerciseMinutes != nil {
            var actVal: [String: Any] = [:]
            if let kcal = healthSnap.activeEnergyKcal { actVal["active_energy_kcal"] = kcal }
            if let exMin = healthSnap.exerciseMinutes { actVal["exercise_minutes"] = exMin }
            signals["health.activity"] = SignalPayload(
                status: "ok",
                value: AnyCodable(actVal),
                observedAt: nowISO
            )
        } else {
            signals["health.activity"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        // 最近一次锻炼记录
        if let wName = healthSnap.latestWorkoutName {
            var wVal: [String: Any] = ["type": wName]
            if let wMin = healthSnap.latestWorkoutMinutes { wVal["minutes"] = wMin }
            if let wDate = healthSnap.latestWorkoutDateText { wVal["date"] = wDate }
            signals["health.workout"] = SignalPayload(
                status: "ok",
                value: AnyCodable(wVal),
                observedAt: nowISO
            )
        } else {
            signals["health.workout"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        // 生理期（HealthKit menstrualFlow）
        if let cycle {
            signals["health.cycle"] = SignalPayload(
                status: "ok",
                value: AnyCodable(["in_period": cycle.inPeriod, "last_start": cycle.lastStart ?? ""]),
                observedAt: nowISO
            )
        } else {
            signals["health.cycle"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        // 今日日程
        if let calEvents {
            signals["calendar.today"] = SignalPayload(
                status: "ok",
                value: AnyCodable(["count": calEvents.count, "events": calEvents]),
                observedAt: nowISO
            )
        } else {
            signals["calendar.today"] = SignalPayload(status: "no_data", value: nil, observedAt: nowISO)
        }

        // 地名语义补充（城市/区/POI + 约 1km 粗坐标供服务端拉取天气）
        if let geo {
            var placeDict: [String: Any] = [
                "place_name": placeInfo.name,
                "is_home": placeInfo.isHome,
                "city": geo.city ?? "",
                "district": geo.district ?? "",
                "poi": geo.poi ?? ""
            ]
            if let loc = lastLocation ?? locationManager.location {
                placeDict["lat_approx"] = (loc.coordinate.latitude * 100).rounded() / 100
                placeDict["lon_approx"] = (loc.coordinate.longitude * 100).rounded() / 100
            }
            signals["location.place"] = SignalPayload(
                status: placeInfo.status,
                value: AnyCodable(placeDict),
                observedAt: nowISO
            )
        } else if let loc = lastLocation ?? locationManager.location {
            signals["location.place"] = SignalPayload(
                status: placeInfo.status,
                value: AnyCodable([
                    "place_name": placeInfo.name,
                    "is_home": placeInfo.isHome,
                    "lat_approx": (loc.coordinate.latitude * 100).rounded() / 100,
                    "lon_approx": (loc.coordinate.longitude * 100).rounded() / 100
                ]),
                observedAt: nowISO
            )
        }

        let env = ReportEnvelope(
            schemaVersion: "1.0",
            reportId: UUID().uuidString,
            deviceId: DreamConfigStore.shared.deviceID,
            ts: nowISO,
            triggerReason: triggerReason,
            signals: signals
        )
        try await DreamAPIClient.shared.sendReport(env)
        lastSyncAt = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
    }

    private func resolvePlaceSemantic() -> (status: String, name: String, isHome: Bool) {
        resolvePlaceSemantic(ssid: currentWiFiSSID)
    }

    /// `ssid` 直接由调用方传入：buildAndSendReport 传本次刷新的最新结果（绝不用并发旧缓存）；
    /// 其他场景（位置更新刷新标签）传缓存值。nil / 未登记一律走原 GPS 围栏判定。
    private func resolvePlaceSemantic(ssid: String?) -> (status: String, name: String, isHome: Bool) {
        let fences = DreamConfigStore.shared.fences
            .filter { $0.enabled }
            .sorted { a, b in
                if a.isHome != b.isHome { return a.isHome && !b.isHome }
                return a.radiusMeters < b.radiusMeters
            }

        // 优先级 SSID > GPS 围栏：仅当读到当前 SSID 且已登记为家/公司 WiFi 时命中。
        // 读不到 / 未登记 / 蜂窝 / 未授权等全部落到下方原 GPS 围栏判定。
        if let ssid,
           let kind = DreamConfigStore.shared.wifiKind(for: ssid) {
            let name: String
            let isHome: Bool
            switch kind {
            case .home:
                // 取 isHome 围栏的名字；无家围栏则用「家」
                name = Self.nonEmptyName(fences.first(where: { $0.isHome })?.name) ?? "家"
                isHome = true
            case .company:
                // 公司围栏：显式 category=="company"，或非家且名称含「公司」的启用围栏；都没有则用「公司」
                let companyFence = fences.first(where: { !$0.isHome && $0.category == "company" })
                    ?? fences.first(where: { !$0.isHome && $0.name.contains("公司") })
                name = Self.nonEmptyName(companyFence?.name) ?? "公司"
                isHome = false
            }
            currentPlaceLabel = name
            return ("ok", name, isHome)
        }

        guard let loc = lastLocation ?? locationManager.location else {
            return ("no_data", "未定位", false)
        }
        for f in fences {
            let target = CLLocation(latitude: f.latitude, longitude: f.longitude)
            if loc.distance(from: target) <= max(50, f.radiusMeters) {
                currentPlaceLabel = f.name
                return ("ok", f.name, f.isHome)
            }
        }
        currentPlaceLabel = "外出中"
        return ("ok", "外出中", false)
    }

    private static func nonEmptyName(_ raw: String?) -> String? {
        guard let raw,
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return raw
    }

    /// 刷新本机 HealthKit 健康快照（不主动弹窗；未授权时各指标安全返回 nil）
    @discardableResult
    func refreshHealthSnapshot() async -> HealthSnapshot {
        async let steps = fetchTodaySteps()
        async let hr = fetchLatestHeartRate()
        async let sleep = fetchLastNightSleepHours()
        async let energy = fetchTodayActiveEnergy()
        async let exMin = fetchTodayExerciseMinutes()
        async let workout = fetchLatestWorkout()

        let (s, h, sl, e, ex, w) = await (steps, hr, sleep, energy, exMin, workout)
        let snap = HealthSnapshot(
            steps: s.map { Int($0) },
            heartRateBpm: h.map { Int($0.rounded()) },
            sleepHours: sl.map { ($0 * 10).rounded() / 10 },
            activeEnergyKcal: e.map { Int($0.rounded()) },
            exerciseMinutes: ex.map { Int($0.rounded()) },
            latestWorkoutName: w?.name,
            latestWorkoutMinutes: w?.minutes,
            latestWorkoutDateText: w?.dateText,
            updatedAt: Date()
        )
        latestHealth = snap
        return snap
    }

    private func fetchTodayActiveEnergy() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: .kilocalorie()))
            }
            healthStore.execute(q)
        }
    }

    private func fetchTodayExerciseMinutes() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .appleExerciseTime) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: .minute()))
            }
            healthStore.execute(q)
        }
    }

    private func fetchLatestWorkout() async -> (name: String, minutes: Int, dateText: String)? {
        guard HKHealthStore.isHealthDataAvailable() else { return nil }
        let start = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date().addingTimeInterval(-14 * 86400)
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: HKObjectType.workoutType(), predicate: pred, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                guard let w = samples?.first as? HKWorkout else {
                    cont.resume(returning: nil)
                    return
                }
                let mins = max(1, Int((w.duration / 60.0).rounded()))
                let df = DateFormatter()
                df.locale = Locale(identifier: "zh_CN")
                df.dateFormat = "MM-dd HH:mm"
                let name = Self.workoutTypeLabel(w.workoutActivityType)
                cont.resume(returning: (name: name, minutes: mins, dateText: df.string(from: w.startDate)))
            }
            healthStore.execute(q)
        }
    }

    private static func workoutTypeLabel(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: return "跑步"
        case .walking: return "步行"
        case .hiking: return "徒步"
        case .cycling: return "骑行"
        case .swimming: return "游泳"
        case .yoga: return "瑜伽"
        case .pilates: return "普拉提"
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "力量训练"
        case .highIntensityIntervalTraining: return "HIIT"
        case .jumpRope: return "跳绳"
        case .badminton: return "羽毛球"
        case .tableTennis: return "乒乓球"
        case .tennis: return "网球"
        case .elliptical: return "椭圆机"
        case .rowing: return "划船机"
        case .dance, .cardioDance: return "舞蹈"
        default: return "运动"
        }
    }

    private func fetchTodaySteps() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .stepCount) else { return nil }
        let start = Calendar.current.startOfDay(for: Date())
        let pred = HKQuery.predicateForSamples(withStart: start, end: Date(), options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: pred, options: .cumulativeSum) { _, stats, _ in
                cont.resume(returning: stats?.sumQuantity()?.doubleValue(for: .count()))
            }
            healthStore.execute(q)
        }
    }

    private func fetchLatestHeartRate() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKQuantityType.quantityType(forIdentifier: .heartRate) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, _ in
                let sample = samples?.first as? HKQuantitySample
                let bpm = sample?.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute()))
                cont.resume(returning: bpm)
            }
            healthStore.execute(q)
        }
    }

    // MARK: - 昨晚睡眠时长（hours）
    /// 1227 fix: 旧实现窗口是 [昨日12:00, 今日00:00) + .strictStartDate —— 凌晨0点后开始的 asleep 样本
    /// 全部匹配不到（常见作息 00:30~08:00 → 恒 nil）。改为：回溯 36h 取 asleep*，按 ≥90min 间隔切段，
    /// 选与"夜间窗"[昨日20:00, 今日12:00]重叠最大的那一整段，只累加落在窗内的部分。
    private func fetchLastNightSleepHours() async -> Double? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return nil }
        let cal = Calendar.current
        let now = Date()
        let todayStart = cal.startOfDay(for: now)
        guard let nightStart = cal.date(byAdding: .hour, value: -4, to: todayStart),   // 昨日 20:00
              let nightEnd = cal.date(byAdding: .hour, value: 12, to: todayStart),     // 今日 12:00
              let lookback = cal.date(byAdding: .hour, value: -36, to: now) else { return nil }
        let pred = HKQuery.predicateForSamples(withStart: lookback, end: now, options: .strictStartDate)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: nil) { _, samples, _ in
                let cats = ((samples as? [HKCategorySample]) ?? []).sorted { $0.startDate < $1.startDate }
                // asleepCore / asleepDeep / asleepREM / asleepUnspecified （iOS16+）
                let asleep: Set<Int> = [
                    HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
                    HKCategoryValueSleepAnalysis.asleepCore.rawValue,
                    HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
                    HKCategoryValueSleepAnalysis.asleepREM.rawValue,
                ]
                // 按 ≥90min 间隔切段（把夜间主睡眠与白天的碎片小睡分开）
                var sessions: [[HKCategorySample]] = []
                for s in cats where asleep.contains(s.value) {
                    if let lastEnd = sessions.last?.last?.endDate, s.startDate.timeIntervalSince(lastEnd) > 90 * 60 {
                        sessions.append([s])
                    } else if sessions.isEmpty {
                        sessions.append([s])
                    } else {
                        sessions[sessions.count - 1].append(s)
                    }
                }
                // 夜里那一整段：与夜间窗重叠最大者（窗内夹取，防跨窗溢出）
                var best: TimeInterval = 0
                for session in sessions {
                    var overlap: TimeInterval = 0
                    for s in session {
                        let a = max(s.startDate, nightStart)
                        let b = min(s.endDate, nightEnd)
                        if b > a { overlap += b.timeIntervalSince(a) }
                    }
                    best = max(best, overlap)
                }
                cont.resume(returning: best > 0 ? best / 3600.0 : nil)
            }
            healthStore.execute(q)
        }
    }

    // MARK: - 生理期（menstrualFlow，最近一条是否在经期）
    private struct CycleInfo { let inPeriod: Bool; let lastStart: String? }

    private func fetchCycleInfo() async -> CycleInfo? {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .menstrualFlow) else { return nil }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: nil, limit: 8, sortDescriptors: [sort]) { _, samples, _ in
                guard let cats = samples as? [HKCategorySample], !cats.isEmpty else {
                    cont.resume(returning: nil)
                    return
                }
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                // 最近一次经期开始日
                let latestStart = cats.first { $0.value != HKCategoryValueMenstrualFlow.none.rawValue }?.startDate ?? cats.first!.startDate
                // 若最近一条记录在 5 天内且不为 none，视为在经期
                let days = Date().timeIntervalSince(latestStart) / 86400.0
                let active = cats.first?.value != HKCategoryValueMenstrualFlow.none.rawValue
                let inPeriod = active && days <= 5.0
                cont.resume(returning: CycleInfo(inPeriod: inPeriod, lastStart: fmt.string(from: latestStart)))
            }
            healthStore.execute(q)
        }
    }

    /// 读取 iPhone「健康」App 近 N 个月的经期样本并聚合为周期起止日（用于与服务端双向幂等同步）
    func fetchHealthKitPeriodCycles(monthsBack: Int = 12) async -> [DreamAPIClient.PeriodSyncItem] {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .menstrualFlow) else { return [] }
        _ = await requestHealthPermission(includeWrite: false)
        let cal = Calendar.current
        let startBound = cal.date(byAdding: .month, value: -monthsBack, to: Date()) ?? Date.distantPast
        let pred = HKQuery.predicateForSamples(withStart: startBound, end: Date().addingTimeInterval(86400), options: [])
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return await withCheckedContinuation { cont in
            let q = HKSampleQuery(sampleType: type, predicate: pred, limit: HKObjectQueryNoLimit, sortDescriptors: [sort]) { _, samples, _ in
                guard let cats = samples as? [HKCategorySample] else {
                    cont.resume(returning: [])
                    return
                }
                let flowSamples = cats.filter { $0.value != HKCategoryValueMenstrualFlow.none.rawValue }
                guard !flowSamples.isEmpty else {
                    cont.resume(returning: [])
                    return
                }

                struct Episode {
                    var start: Date
                    var end: Date
                }
                var episodes: [Episode] = []
                for s in flowSamples {
                    let sDay = cal.startOfDay(for: s.startDate)
                    let eDay = cal.startOfDay(for: max(s.startDate, s.endDate.addingTimeInterval(-60)))
                    let isExplicitStart = (s.metadata?[HKMetadataKeyMenstrualCycleStart] as? Bool) == true
                    if var last = episodes.last {
                        let gapDays = cal.dateComponents([.day], from: last.end, to: sDay).day ?? 99
                        if gapDays <= 3 && !(isExplicitStart && gapDays >= 2) {
                            if eDay > last.end { last.end = eDay }
                            episodes[episodes.count - 1] = last
                            continue
                        }
                    }
                    episodes.append(Episode(start: sDay, end: eDay))
                }

                let fmt = DateFormatter()
                fmt.dateFormat = "yyyy-MM-dd"
                let today = cal.startOfDay(for: Date())
                let items: [DreamAPIClient.PeriodSyncItem] = episodes.map { ep in
                    let daysSinceEnd = cal.dateComponents([.day], from: ep.end, to: today).day ?? 0
                    // 若最后一天距离今天超过 2 天，说明该次经期已结束，记录 end_date；若刚在最近两天内且仅单日打卡则留空代表进行中
                    let endStr: String? = (daysSinceEnd <= 2 && ep.start == ep.end) ? nil : fmt.string(from: ep.end)
                    return DreamAPIClient.PeriodSyncItem(
                        start_date: fmt.string(from: ep.start),
                        end_date: endStr,
                        note: "iPhone健康同步"
                    )
                }
                cont.resume(returning: items)
            }
            healthStore.execute(q)
        }
    }

    /// 将 App 内新增的经期记录同步写回 iPhone「健康」App
    func savePeriodToHealthKit(startDate: Date, endDate: Date?) async throws {
        guard HKHealthStore.isHealthDataAvailable(),
              let type = HKObjectType.categoryType(forIdentifier: .menstrualFlow) else { return }
        _ = await requestHealthPermission(includeWrite: true)
        let cal = Calendar.current
        let firstDay = cal.startOfDay(for: startDate)
        let lastDay = cal.startOfDay(for: max(startDate, endDate ?? startDate))
        let totalDays = min(14, max(0, cal.dateComponents([.day], from: firstDay, to: lastDay).day ?? 0))

        var samples: [HKCategorySample] = []
        for offset in 0...totalDays {
            guard let dayStart = cal.date(byAdding: .day, value: offset, to: firstDay),
                  let dayEnd = cal.date(byAdding: .hour, value: 12, to: dayStart) else { continue }
            let meta: [String: Any] = [HKMetadataKeyMenstrualCycleStart: (offset == 0)]
            let sample = HKCategorySample(
                type: type,
                value: HKCategoryValueMenstrualFlow.unspecified.rawValue,
                start: dayStart,
                end: dayEnd,
                metadata: meta
            )
            samples.append(sample)
        }
        guard !samples.isEmpty else { return }
        try await healthStore.save(samples)
    }

    // MARK: - 今日日程（EventKit）
    private func fetchTodayCalendarEvents() async -> [[String: Any]]? {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .event)
        guard status == .fullAccess || status == .authorized else { return nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return nil }
        let pred = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        let evs = store.events(matching: pred).sorted { $0.startDate < $1.startDate }
        guard !evs.isEmpty else { return [] }
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        return evs.prefix(10).map { ev in
            [
                "title": ev.title ?? "未命名",
                "start": fmt.string(from: ev.startDate),
                "end": fmt.string(from: ev.endDate),
                "all_day": ev.isAllDay
            ]
        }
    }

    // MARK: - 反向地理编码（城市/区/POI，带缓存，避免频繁请求）
    private func reverseGeocodeCurrent() async -> (city: String?, district: String?, poi: String?)? {
        guard let loc = lastLocation ?? locationManager.location else { return nil }
        if let c = cachedGeo,
           abs(c.lat - loc.coordinate.latitude) < 0.005,
           abs(c.lon - loc.coordinate.longitude) < 0.005,
           Date().timeIntervalSince(c.at) < 1800 {
            return (c.city, c.district, c.poi)
        }
        let placemarks: [CLPlacemark] = await withCheckedContinuation { cont in
            geocoder.reverseGeocodeLocation(loc) { ps, _ in
                cont.resume(returning: ps ?? [])
            }
        }
        guard let p = placemarks.first else { return nil }
        let poiName = p.areasOfInterest?.first ?? p.name
        let result = (city: p.locality ?? p.administrativeArea, district: p.subLocality, poi: poiName)
        cachedGeo = (loc.coordinate.latitude, loc.coordinate.longitude, result.city, result.district, result.poi, Date())
        return result
    }

    // MARK: - 驿站围栏名与提取地址双向包含匹配
    static func stationNameMatches(fenceName: String, parcelStation: String) -> Bool {
        let f = fenceName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let p = parcelStation.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !f.isEmpty, !p.isEmpty else { return false }
        return p.contains(f) || f.contains(p)
    }

    // MARK: - 驿站到达本地通知
    private func notifyStationEntry(stationName: String) {
        Task { @MainActor in
            // 从最新摘要里查与该围栏匹配的待取件数（兼容完整地址与围栏简称）
            var pendingCount = 0
            if let summary = DreamConfigStore.shared.cachedSummary {
                for (key, list) in summary.pendingByStation where Self.stationNameMatches(fenceName: stationName, parcelStation: key) {
                    pendingCount += list.count
                }
            }
            let content = UNMutableNotificationContent()
            content.title = "快递驿站到了"
            content.body = pendingCount > 0
                ? "\(stationName) 有 \(pendingCount) 件待取快递，点我直接查看取件码"
                : "\(stationName) 到了，记得看看有没有快递"
            content.sound = .default
            content.userInfo = ["deep_link": "dreamlanding://parcels"]
            let req = UNNotificationRequest(identifier: "station-\(UUID().uuidString)", content: content, trigger: nil)
            try? await UNUserNotificationCenter.current().add(req)
        }
    }

    // MARK: - Home Feed Monitor 触发点（新朋友圈/新评论/新故事）

    /// 生产版 SignalCollector 无 start() 方法，故在唯一初始化入口 init() 调用本方法：
    /// ① App 活跃期每 300s 轮询一次 ② didBecomeActive（回前台）立即刷新一次。
    private func startHomeFeedMonitor() {
        guard homeFeedTimerCancellable == nil, homeFeedActiveObserver == nil else { return }
        homeFeedTimerCancellable = Timer.publish(every: 300, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                Task { @MainActor in
                    try? await self?.refreshHomeFeed()
                }
            }
        homeFeedActiveObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                try? await self?.refreshHomeFeed()
            }
        }
    }

    /// 拉取家园动态增量并发一条横幅；网络/解析异常向上抛，由触发点 `try?` 静默吞掉（fail-open）。
    /// 1227 fix(audit3): 300s Timer 与 didBecomeActive 双触发并发时防重复拉取/双横幅
    private var homeFeedRefreshing = false

    func refreshHomeFeed() async throws {
        guard !homeFeedRefreshing else { return }
        homeFeedRefreshing = true
        defer { homeFeedRefreshing = false }
        try await HomeFeedMonitor.refresh()
    }
}

extension Notification.Name {
    static let dreamNavigateToTab = Notification.Name("dreamNavigateToTab")
}

extension SignalCollector: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let link = response.notification.request.content.userInfo["deep_link"] as? String
        if link == "dreamlanding://parcels" {
            Task { @MainActor in
                NotificationCenter.default.post(name: .dreamNavigateToTab, object: DreamTab.parcels)
            }
        } else if link == "home" {
            let urlStr = AppBranding.homeFeedBaseURL
            if let url = URL(string: urlStr) {
                Task { @MainActor in UIApplication.shared.open(url) }
            }
        }
        completionHandler()
    }
}

extension SignalCollector: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.locationStatus = status
            self.configureBackgroundLocationIfAvailable()
            // 授权/精度变化时立即刷新：不再满足条件会递增代次并清空缓存，防止旧 SSID 继续生效
            await self.refreshCurrentWiFiSSID()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            let prev = self.lastReportedLocation
            self.lastLocation = latest
            _ = self.resolvePlaceSemantic()

            // 后台显著位置变化或位移超过 200 米时自动静默上报（3 分钟节流）
            guard DreamConfigStore.shared.isConfigured else { return }
            let movedFar = prev.map { latest.distance(from: $0) >= 200 } ?? true
            let cooldownOK = self.lastAutoReportAt.map { Date().timeIntervalSince($0) >= 180 } ?? true
            if movedFar && cooldownOK {
                self.lastReportedLocation = latest
                self.lastAutoReportAt = Date()
                try? await self.buildAndSendReport(triggerReason: "significant_location")
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        let rid = region.identifier
        Task { @MainActor in
            // 驿站围栏（identifier 以 station- 开头）→ 发本地取件提醒 + 正常上报
            if rid.hasPrefix("station-") {
                if let info = self.stationRegions[rid] {
                    self.notifyStationEntry(stationName: info.name)
                }
                try? await self.buildAndSendReport(triggerReason: "station_geofence_enter")
            } else {
                try? await self.buildAndSendReport(triggerReason: "geofence_enter")
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        Task { @MainActor in
            try? await self.buildAndSendReport(triggerReason: "geofence_exit")
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

// MARK: - HomeFeedMonitor（任务4：新朋友圈/新评论/新故事 → 本地横幅）

/// 纯 API 消费者：只读 `{homeFeedBaseURL}/api/posts?limit=5` 与 `/api/stories?limit=3`，
/// 用 UserDefaults 三基线做增量判定；一次 refresh 最多发一条通知。
private struct HomeFeedMonitor {
    static let lastSeenPostIDKey = "last_seen_post_id"
    static let lastSeenCommentIDKey = "last_seen_comment_id"
    static let lastStorySignatureKey = "last_story_signature"
    private static let requestTimeout: TimeInterval = 8
    private static let notificationDeepLink = "home"

    // MARK: 响应模型（字段与 7842 实际 GET 对齐）

    struct PostsResponse: Decodable {
        let posts: [Post]
    }

    struct Post: Decodable {
        let id: Int
        let content: String
        let authorName: String
        let comments: [Comment]

        enum CodingKeys: String, CodingKey {
            case id, content, comments
            case authorName = "author_name"
        }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            id = try box.decode(Int.self, forKey: .id)
            content = try box.decodeIfPresent(String.self, forKey: .content) ?? ""
            authorName = try box.decodeIfPresent(String.self, forKey: .authorName) ?? ""
            comments = try box.decodeIfPresent([Comment].self, forKey: .comments) ?? []
        }
    }

    struct Comment: Decodable {
        let id: Int
        let authorName: String

        enum CodingKeys: String, CodingKey {
            case id
            case authorName = "author_name"
        }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            id = try box.decode(Int.self, forKey: .id)
            authorName = try box.decodeIfPresent(String.self, forKey: .authorName) ?? ""
        }
    }

    struct StoriesResponse: Decodable {
        let stories: [Story]
    }

    struct Story: Decodable {
        let id: Int
        let title: String
        let background: String
        let lastChapterAt: String?
        let bibleUpdatedAt: String?
        let chapterCount: Int?

        enum CodingKeys: String, CodingKey {
            case id, title, background
            case lastChapterAt = "last_chapter_at"
            case bibleUpdatedAt = "bible_updated_at"
            case chapterCount = "chapter_count"
        }

        init(from decoder: Decoder) throws {
            let box = try decoder.container(keyedBy: CodingKeys.self)
            id = try box.decode(Int.self, forKey: .id)
            title = try box.decodeIfPresent(String.self, forKey: .title) ?? ""
            background = try box.decodeIfPresent(String.self, forKey: .background) ?? ""
            lastChapterAt = try box.decodeIfPresent(String.self, forKey: .lastChapterAt)
            bibleUpdatedAt = try box.decodeIfPresent(String.self, forKey: .bibleUpdatedAt)
            chapterCount = try box.decodeIfPresent(Int.self, forKey: .chapterCount)
        }
    }

    // MARK: 主流程

    static func refresh() async throws {
        let defaults = UserDefaults.standard
        let hadPostBaseline = defaults.object(forKey: lastSeenPostIDKey) != nil
        let hadCommentBaseline = defaults.object(forKey: lastSeenCommentIDKey) != nil
        let hadStoryBaseline = defaults.object(forKey: lastStorySignatureKey) != nil
        let lastPostID = defaults.integer(forKey: lastSeenPostIDKey)
        let lastCommentID = defaults.integer(forKey: lastSeenCommentIDKey)
        let lastStorySignature = defaults.string(forKey: lastStorySignatureKey) ?? ""

        // 两路均成功后才更新基线/发通知；任一抛错由调用方 try? 静默丢弃（fail-open）。
        let posts = try await fetch(PostsResponse.self, path: "/posts?limit=5").posts
        let stories = try await fetch(StoriesResponse.self, path: "/stories?limit=3").stories

        // 1) 新朋友圈：id > last_seen_post_id；取最新一条（id 最大）。
        let newestNewPost: Post? = hadPostBaseline
            ? posts.filter { $0.id > lastPostID }.max { $0.id < $1.id }
            : nil

        // 2) 新评论：任一 post.comments 里 id > last_seen_comment_id；取全局最新一条。
        var newestNewComment: (comment: Comment, post: Post)?
        if hadCommentBaseline {
            for post in posts {
                for comment in post.comments where comment.id > lastCommentID {
                    if let current = newestNewComment {
                        if comment.id > current.comment.id {
                            newestNewComment = (comment, post)
                        }
                    } else {
                        newestNewComment = (comment, post)
                    }
                }
            }
        }

        // 3) 新故事：top1（id DESC）signature 与基线比较；首次只记基线。
        let topStory = stories.first
        let topSignature = topStory.map { storySignature($0) }
        let hasNewStory: Bool
        if hadStoryBaseline, let signature = topSignature {
            hasNewStory = signature != lastStorySignature
        } else {
            hasNewStory = false
        }

        // 4) 无论是否发通知，三类基线都前推到本次观测值，防重复轰炸。
        if let maxPostID = posts.map({ $0.id }).max() {
            if !hadPostBaseline || maxPostID > lastPostID {
                defaults.set(maxPostID, forKey: lastSeenPostIDKey)
            }
        } else if !hadPostBaseline {
            defaults.set(0, forKey: lastSeenPostIDKey)
        }

        if let maxCommentID = posts.flatMap({ $0.comments }).map({ $0.id }).max() {
            if !hadCommentBaseline || maxCommentID > lastCommentID {
                defaults.set(maxCommentID, forKey: lastSeenCommentIDKey)
            }
        } else if !hadCommentBaseline {
            defaults.set(0, forKey: lastSeenCommentIDKey)
        }

        if let signature = topSignature {
            if !hadStoryBaseline || signature != lastStorySignature {
                defaults.set(signature, forKey: lastStorySignatureKey)
            }
        } else if !hadStoryBaseline {
            defaults.set("", forKey: lastStorySignatureKey)
        }

        // 5) 合并为一条：优先级 新朋友圈 > 仅新评论 > 仅新故事。
        var payload: (title: String, body: String)?
        if let post = newestNewPost {
            let author = sanitizedText(post.authorName)
            let excerpt = String(sanitizedText(post.content).prefix(40))
            payload = ("家园·新朋友圈", "\(author)：\(excerpt)…")
        } else if let newComment = newestNewComment {
            let commenter = sanitizedText(newComment.comment.authorName)
            let author = sanitizedText(newComment.post.authorName)
            payload = ("家园·新评论", "\(commenter)在\(author)的圈里评论了")
        } else if hasNewStory, let story = topStory {
            let title = sanitizedText(story.title)
            payload = ("家园·故事更新", "《\(title)》有了新内容")
        }

        guard let payload else { return }
        await postNotification(title: payload.title, body: payload.body)
    }

    // MARK: 网络

    private static func fetch<T: Decodable>(_ type: T.Type, path: String) async throws -> T {
        guard let url = URL(string: AppBranding.homeFeedAPIPrefix + path) else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = requestTimeout
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(type, from: data)
    }

    // MARK: 通知

    private static func postNotification(title: String, body: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.userInfo = ["deep_link": notificationDeepLink]
        let request = UNNotificationRequest(
            identifier: "homefeed-\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        try? await UNUserNotificationCenter.current().add(request)
    }

    // MARK: 故事签名

    /// 基础签名 = "id:hash(background前500字)"。
    /// 实测 /api/stories 带 last_chapter_at / bible_updated_at / chapter_count，
    /// 有这些字段时追加到签名后（新章节/圣经更新也能判新）；三字段全缺时退化为 id:hash。
    static func storySignature(_ story: Story) -> String {
        let backgroundPrefix = String(story.background.prefix(500))
        let base = "\(story.id):\(stableHash(backgroundPrefix))"
        if story.lastChapterAt == nil && story.bibleUpdatedAt == nil && story.chapterCount == nil {
            return base
        }
        let lastChapter = story.lastChapterAt ?? ""
        let bible = story.bibleUpdatedAt ?? ""
        let count = story.chapterCount ?? 0
        return "\(base):\(lastChapter):\(bible):\(count)"
    }

    /// 稳定 FNV-1a 64 位哈希（不能用 Swift 随机化的 hashValue，否则每次启动都误判新故事）。
    static func stableHash(_ text: String) -> String {
        var hash: UInt64 = 14695981039346656037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return String(format: "%016llx", hash)
    }

    // MARK: 文案清洗

    /// 去换行/竖线（含全角）与 task3 纸条契约同款泄漏清洗：URL / 绝对路径 / 长 hex / 系统内部词。
    static func sanitizedText(_ raw: String) -> String {
        var text = raw
        text = text.replacingOccurrences(of: "|", with: " ")
        text = text.replacingOccurrences(of: "｜", with: " ")
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        let leakPatterns = [
            "https?://\\S+",
            "(?:/(?:Users|home|tmp|var|private|etc|opt|usr|Library|Applications))[^\\s，。；！？、：:;!?]*",
            "(?<![0-9A-Fa-f])[0-9A-Fa-f]{24,}(?![0-9A-Fa-f])",
            "(?<![A-Za-z0-9_])(?:bearer|token|authorization|api[_-]?key|api|http|https|json|launchctl|launchd|launchagent|plist|sqlite3?|chat\\.db|dream_bridge|dreamlanding|localhost|127\\.0\\.0\\.1|_dsh_work|staging/|ops/|config\\.json|state|summary|endpoint|webhook)(?![A-Za-z0-9_])"
        ]
        for pattern in leakPatterns {
            text = text.replacingOccurrences(of: pattern, with: " ", options: [.regularExpression, .caseInsensitive])
        }
        text = text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: "|", with: "")
        text = text.replacingOccurrences(of: "｜", with: "")
        return text
    }
}

// MARK: - WiFi SSID 读取（NEHotspotNetwork）

/// 读取当前 WiFi SSID 的系统封装。
/// 说明：Xcode 27 / iOS 19+ SDK 下 CNCopyCurrentNetworkInfo 恒返回 NULL 且已废弃，
/// 故使用官方替代 NEHotspotNetwork.fetchCurrent（iOS 14+，部署目标 17.0）。
/// 任一失败分支都返回 nil，由调用方完整回退 GPS 围栏逻辑：
/// - 定位未授权/非精确授权（调用方前置检查）
/// - 无 WiFi 连接（蜂窝/离线）
/// - 系统返回 nil（缺 Access WiFi Information 能力 / 系统限制 / 模拟器）
/// - SSID 为空串/纯空白
/// - 系统回调超时（1s 兜底），不阻塞上报
private enum WiFiSSIDReader {
    static let timeout: TimeInterval = 1.0

    static func fetchCurrentSSID() async -> String? {
        await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            let gate = SSIDResumeGate(continuation)
            NEHotspotNetwork.fetchCurrent { network in
                gate.resume(with: DreamConfigStore.normalizedSSID(network?.ssid))
            }
            // 超时兜底：即使系统回调始终不来，也在 timeout 后以 nil 恢复，绝不卡住上报
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeout) {
                gate.resume(with: nil)
            }
        }
    }
}

/// 保证 continuation 只 resume 一次（系统回调与超时定时器存在竞态）
private final class SSIDResumeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<String?, Never>?

    init(_ continuation: CheckedContinuation<String?, Never>) {
        self.continuation = continuation
    }

    func resume(with value: String?) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(returning: value)
    }
}
