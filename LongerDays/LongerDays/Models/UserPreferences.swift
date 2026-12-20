import Foundation
import Combine

/// Notification preferences, persisted in UserDefaults.
final class UserPreferences: ObservableObject {
    private let userDefaults: UserDefaults

    private enum Keys {
        static let notifyAtSunrise = "notifyAtSunrise"
        static let customNotificationTime = "customNotificationTime"
        static let showChangeSinceSolstice = "showChangeSinceSolstice"
        static let showDailyChange = "showDailyChange"
        static let pauseAfterSummerSolstice = "pauseAfterSummerSolstice"
    }

    @Published var notifyAtSunrise: Bool {
        didSet { userDefaults.set(notifyAtSunrise, forKey: Keys.notifyAtSunrise) }
    }

    @Published var customNotificationTime: Date {
        didSet { userDefaults.set(customNotificationTime, forKey: Keys.customNotificationTime) }
    }

    /// At least one of `showDailyChange` and `showChangeSinceSolstice` stays on:
    /// turning one off while the other is off turns the other back on.
    @Published var showChangeSinceSolstice: Bool {
        didSet {
            userDefaults.set(showChangeSinceSolstice, forKey: Keys.showChangeSinceSolstice)
            if !showChangeSinceSolstice && !showDailyChange { showDailyChange = true }
        }
    }

    @Published var showDailyChange: Bool {
        didSet {
            userDefaults.set(showDailyChange, forKey: Keys.showDailyChange)
            if !showDailyChange && !showChangeSinceSolstice { showChangeSinceSolstice = true }
        }
    }

    @Published var pauseAfterSummerSolstice: Bool {
        didSet { userDefaults.set(pauseAfterSummerSolstice, forKey: Keys.pauseAfterSummerSolstice) }
    }

    init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        notifyAtSunrise = userDefaults.object(forKey: Keys.notifyAtSunrise) as? Bool ?? true
        showChangeSinceSolstice = userDefaults.object(forKey: Keys.showChangeSinceSolstice) as? Bool ?? true
        showDailyChange = userDefaults.object(forKey: Keys.showDailyChange) as? Bool ?? true
        pauseAfterSummerSolstice = userDefaults.object(forKey: Keys.pauseAfterSummerSolstice) as? Bool ?? false
        customNotificationTime = userDefaults.object(forKey: Keys.customNotificationTime) as? Date
            ?? Calendar.current.date(from: DateComponents(hour: 7, minute: 0))
            ?? Date()
    }

    /// The preferences as plain values for the notification planner.
    var notificationSettings: NotificationSettings {
        let time = Calendar.current.dateComponents([.hour, .minute], from: customNotificationTime)
        return NotificationSettings(
            notifyAtSunrise: notifyAtSunrise,
            customHour: time.hour ?? 7,
            customMinute: time.minute ?? 0,
            showDailyChange: showDailyChange,
            showChangeSinceSolstice: showChangeSinceSolstice,
            pauseWhileLosingDaylight: pauseAfterSummerSolstice
        )
    }
}
