import BackgroundTasks
import SwiftUI

@main
struct DreamLandingApp: App {
    static let refreshTaskIdentifier = AppBranding.refreshTaskIdentifier
    @Environment(\.scenePhase) private var scenePhase

    init() {
        Self.registerBackgroundTasks()
        // S5: 通知权限不再冷启动即请求；改由 NotificationGate 在“首次即将发通知前”按需请求
        // 但仍需尽早初始化 SignalCollector(设置 UNUserNotificationCenter.delegate)，
        // 否则通知点击冷启动时 didReceive 可能早于 delegate 注册而丢失 deep_link。
        _ = SignalCollector.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    // S5 deep_link：统一走 App 内 SwiftUI 路由(冷启/热启；不再打开 Safari)
                    if AppRouter.shared.handle(url: url) { return }
                    _ = DreamConfigStore.shared.applyConfigImport(rawText: url.absoluteString)
                }
                .onChange(of: scenePhase, initial: true) { _, newPhase in
                    // S5 秒同步/后台真停：统一调度器先处理相位，再执行原有活跃/后台逻辑
                    SyncScheduler.shared.handleScenePhase(newPhase)
                    if newPhase == .active {
                        SignalCollector.shared.handleAppDidBecomeActive()
                        Self.scheduleAppRefresh()
                        if DreamConfigStore.shared.isConfigured {
                            Task {
                                _ = try? await DreamAPIClient.shared.sendSleepSignal(event: "phone_active", source: "ios")
                                if DreamConfigStore.shared.liveActivityEnabled {
                                    _ = try? await SyncScheduler.shared.refreshSummaryInForeground(force: true)
                                }
                            }
                        }
                    } else if newPhase == .background {
                        Self.scheduleAppRefresh()
                    }
                }
        }
    }

    private static func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: refreshTaskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handleAppRefresh(task: refreshTask)
        }
    }

    static func scheduleAppRefresh() {
        let req = BGAppRefreshTaskRequest(identifier: refreshTaskIdentifier)
        req.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60)
        do {
            try BGTaskScheduler.shared.submit(req)
        } catch {
            // 模拟器或后台刷新被系统关闭时会抛错，静默忽略避免影响前台使用
        }
    }

    private static func handleAppRefresh(task: BGAppRefreshTask) {
        scheduleAppRefresh()

        let workTask = Task { @MainActor in
            do {
                try await SignalCollector.shared.buildAndSendReport(triggerReason: "bg_app_refresh")
                task.setTaskCompleted(success: true)
            } catch {
                task.setTaskCompleted(success: false)
            }
        }

        task.expirationHandler = {
            workTask.cancel()
        }
    }
}
