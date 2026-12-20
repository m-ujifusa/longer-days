import Foundation
import UserNotifications

/// Schedules the daily daylight notifications. One instance is shared by the
/// whole app through the environment.
@MainActor
final class NotificationManager: ObservableObject {
    private nonisolated static let identifierPrefix = "dailyDaylightNotification"

    @Published private(set) var isAuthorized = false
    @Published private(set) var nextNotificationDate: Date?

    // MARK: - Authorization

    @discardableResult
    func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        isAuthorized = granted
        return granted
    }

    // MARK: - Scheduling

    /// Replaces every pending daylight notification with a fresh plan.
    func reschedule(settings: NotificationSettings, location: SavedLocation?) async {
        nextNotificationDate = await Self.schedule(settings: settings, location: location)
    }

    /// Replaces pending notifications and returns the first new fire date.
    /// Static so background refresh can call it without the app's UI objects.
    nonisolated static func schedule(settings: NotificationSettings, location: SavedLocation?) async -> Date? {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        center.removePendingNotificationRequests(
            withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
        )

        guard let location else { return nil }

        let plan = NotificationPlanner.plan(from: Date(), location: location, settings: settings)
        var firstScheduled: Date?

        for (index, item) in plan.enumerated() {
            let content = UNMutableNotificationContent()
            content.title = item.title
            content.body = item.body
            content.sound = .default

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.fireDate)
            let request = UNNotificationRequest(
                identifier: "\(identifierPrefix)-\(index)",
                content: content,
                trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            )

            do {
                try await center.add(request)
                firstScheduled = firstScheduled ?? item.fireDate
            } catch {
                print("Failed to schedule notification for \(item.fireDate): \(error)")
            }
        }

        return firstScheduled
    }

    // MARK: - Display

    var formattedNextNotification: String? {
        guard let date = nextNotificationDate else { return nil }
        let calendar = Calendar.current
        let time = DateText.string(date, format: "h:mm a")
        if calendar.isDateInToday(date) { return "Today at \(time)" }
        if calendar.isDateInTomorrow(date) { return "Tomorrow at \(time)" }
        return "\(DateText.string(date, format: "MMM d")) at \(time)"
    }

    /// What today's notification would say, for the preview in Settings.
    func previewMessage(settings: NotificationSettings, location: SavedLocation) -> String {
        let snapshot = DaylightSnapshot(location: location)
        guard let message = NotificationPlanner.message(for: snapshot, settings: settings) else {
            return "No content selected."
        }
        return snapshot.isSolsticeDay ? "\(message.title) \(message.body)" : message.body
    }
}
