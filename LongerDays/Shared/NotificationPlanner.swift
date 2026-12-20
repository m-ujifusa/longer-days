import Foundation

/// The user's notification choices, as plain values.
struct NotificationSettings: Equatable {
    var notifyAtSunrise: Bool
    /// Wall-clock time on the device used when `notifyAtSunrise` is off.
    var customHour: Int
    var customMinute: Int
    var showDailyChange: Bool
    var showChangeSinceSolstice: Bool
    /// Skip days when daylight is decreasing (after the summer solstice).
    var pauseWhileLosingDaylight: Bool
}

struct PlannedNotification: Equatable {
    let fireDate: Date
    let title: String
    let body: String
}

/// Decides which notifications to schedule and what they say.
enum NotificationPlanner {
    /// iOS keeps at most 64 pending notifications per app.
    static let maxNotifications = 64
    /// Stop looking after a year, e.g. near the poles where the sun may not rise.
    static let maxLookaheadDays = 366

    static func plan(
        from now: Date,
        location: SavedLocation,
        settings: NotificationSettings,
        deviceCalendar: Calendar = .current
    ) -> [PlannedNotification] {
        let calendar = location.calendar
        let today = calendar.startOfDay(for: now)
        var planned: [PlannedNotification] = []

        for offset in 0..<maxLookaheadDays {
            guard planned.count < maxNotifications else { break }
            guard let dayStart = calendar.date(byAdding: .day, value: offset, to: today),
                  let noon = calendar.date(byAdding: .hour, value: 12, to: dayStart) else { continue }

            let snapshot = DaylightSnapshot(date: noon, location: location)

            if settings.pauseWhileLosingDaylight && !snapshot.isGainingDaylight && !snapshot.isSolsticeDay {
                continue
            }

            guard let fireDate = fireDate(for: snapshot, dayStart: dayStart, settings: settings,
                                          calendar: calendar, deviceCalendar: deviceCalendar),
                  fireDate > now,
                  let message = message(for: snapshot, settings: settings) else {
                continue
            }

            planned.append(PlannedNotification(fireDate: fireDate, title: message.title, body: message.body))
        }

        return planned
    }

    /// Title and body for a day's notification, or `nil` if no content is enabled.
    static func message(for snapshot: DaylightSnapshot, settings: NotificationSettings) -> (title: String, body: String)? {
        if snapshot.isSolsticeDay {
            return solsticeGreeting(isWinter: snapshot.recentSolstice.isWinterSolstice(in: snapshot.hemisphere))
        }

        var parts: [String] = []
        if settings.showDailyChange {
            parts.append(snapshot.dailyChangeSeconds == 0
                ? "Same as yesterday"
                : "\(DurationFormat.hms(snapshot.dailyChangeSeconds, signed: true)) today")
        }
        if settings.showChangeSinceSolstice {
            parts.append("\(DurationFormat.hms(snapshot.cumulativeChangeSeconds, signed: true)) since \(snapshot.solsticeLabel)")
        }
        guard !parts.isEmpty else { return nil }

        let emoji = snapshot.isGainingDaylight ? "☀️" : "🌅"
        return ("\(emoji) Daylight Update", parts.joined(separator: " | "))
    }

    static func solsticeGreeting(isWinter: Bool) -> (title: String, body: String) {
        isWinter
            ? ("🌟", "Happy Winter Solstice! The shortest day is here—every day gets brighter from now on!")
            : ("☀️", "Happy Summer Solstice! The longest day of the year. Enjoy the light!")
    }

    private static func fireDate(
        for snapshot: DaylightSnapshot,
        dayStart: Date,
        settings: NotificationSettings,
        calendar: Calendar,
        deviceCalendar: Calendar
    ) -> Date? {
        if settings.notifyAtSunrise {
            return snapshot.daylight?.sunrise
        }
        // The custom time is the user's own wall-clock time, on the location's date.
        var components = calendar.dateComponents([.year, .month, .day], from: dayStart)
        components.hour = settings.customHour
        components.minute = settings.customMinute
        components.second = 0
        return deviceCalendar.date(from: components)
    }
}
