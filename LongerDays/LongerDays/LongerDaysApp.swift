import SwiftUI
import Combine
import BackgroundTasks
import WidgetKit

@main
struct LongerDaysApp: App {
    @StateObject private var locationManager = LocationManager()
    @StateObject private var notificationManager = NotificationManager()
    @StateObject private var userPreferences = UserPreferences()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        BackgroundRefresh.register()
    }

    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(locationManager)
                .environmentObject(notificationManager)
                .environmentObject(userPreferences)
                .task {
                    locationManager.requestLocationPermission()
                    await notificationManager.requestAuthorization()
                    await rescheduleNotifications()
                }
                // Any preference change rewrites the pending notifications, whose
                // text and times are fixed when they are scheduled.
                .onReceive(userPreferences.objectWillChange.debounce(for: .milliseconds(300), scheduler: RunLoop.main)) { _ in
                    Task { await rescheduleNotifications() }
                }
                .onChange(of: locationManager.location) { _, _ in
                    WidgetCenter.shared.reloadAllTimelines()
                    Task { await rescheduleNotifications() }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                Task { await rescheduleNotifications() }
            case .background:
                BackgroundRefresh.schedule()
                WidgetCenter.shared.reloadAllTimelines()
            default:
                break
            }
        }
    }

    private func rescheduleNotifications() async {
        await notificationManager.reschedule(
            settings: userPreferences.notificationSettings,
            location: locationManager.location
        )
    }
}

/// Tops up the 64 pending notifications and refreshes the widget while the
/// app is not running. Reads everything from storage, so it doesn't depend on
/// the app's UI objects.
enum BackgroundRefresh {
    static let identifier = "com.longerdays.refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            handle(refreshTask)
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 6 * 3600)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            print("Failed to schedule background refresh: \(error)")
        }
    }

    private static func handle(_ task: BGAppRefreshTask) {
        schedule()

        let work = Task {
            let settings = UserPreferences().notificationSettings
            _ = await NotificationManager.schedule(settings: settings, location: LocationStore.load())
            WidgetCenter.shared.reloadAllTimelines()
            task.setTaskCompleted(success: !Task.isCancelled)
        }
        task.expirationHandler = { work.cancel() }
    }
}
