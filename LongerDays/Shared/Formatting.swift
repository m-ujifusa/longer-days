import Foundation

/// Text for daylight durations and changes, shared by app, widget and notifications.
enum DurationFormat {

    /// "1h 2m 3s", "2m 3s" or "3s". With `signed`, prefixed by "+" or "-".
    static func hms(_ seconds: Int, signed: Bool = false) -> String {
        let (h, m, s) = parts(seconds)
        let body: String
        if h > 0 {
            body = "\(h)h \(m)m \(s)s"
        } else if m > 0 {
            body = "\(m)m \(s)s"
        } else {
            body = "\(s)s"
        }
        return sign(seconds, signed) + body
    }

    /// Like `hms` but drops seconds once there are hours: "1h 2m", "2m 3s", "3s".
    static func compact(_ seconds: Int, signed: Bool = false) -> String {
        let (h, m, _) = parts(seconds)
        if h > 0 {
            return sign(seconds, signed) + "\(h)h \(m)m"
        }
        return hms(seconds, signed: signed)
    }

    /// "8HR 46MIN" or "46MIN", the style used on the sunrise/sunset cards.
    static func hoursMinutes(_ interval: TimeInterval) -> String {
        let (h, m, _) = parts(Int(interval))
        return h > 0 ? "\(h)HR \(m)MIN" : "\(m)MIN"
    }

    private static func parts(_ seconds: Int) -> (Int, Int, Int) {
        let value = abs(seconds)
        return (value / 3600, (value % 3600) / 60, value % 60)
    }

    private static func sign(_ seconds: Int, _ signed: Bool) -> String {
        guard signed else { return "" }
        return seconds < 0 ? "-" : "+"
    }
}

/// Date text in a given time zone, with formatters cached by format and zone.
enum DateText {
    private static let cache = NSCache<NSString, DateFormatter>()

    /// Formats `date` with a fixed `format` (e.g. "MMM d", "h:mm a") in `timeZone`.
    static func string(_ date: Date, format: String, timeZone: TimeZone = .current) -> String {
        formatter(format: format, timeZone: timeZone).string(from: date)
    }

    private static func formatter(format: String, timeZone: TimeZone) -> DateFormatter {
        let key = "\(format)|\(timeZone.identifier)" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        formatter.timeZone = timeZone
        cache.setObject(formatter, forKey: key)
        return formatter
    }
}
