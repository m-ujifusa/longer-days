import Foundation
import CoreLocation

/// Sunrise, sunset and twilight times using the NOAA solar position equations.
///
/// Every function takes the time zone of the *location*. It decides which
/// calendar day `date` falls on; the returned times are absolute instants.
enum SolarCalculator {

    struct DaylightInfo: Equatable {
        let sunrise: Date
        let sunset: Date
        let daylightDuration: TimeInterval
        let civilDawn: Date?   // First light (sun 6° below the horizon)
        let civilDusk: Date?   // Last light

        var daylightMinutes: Int {
            Int(daylightDuration / 60)
        }
    }

    /// Zenith for sunrise/sunset: 90° plus refraction and the sun's radius.
    private static let officialZenith = 90.833
    private static let civilZenith = 96.0

    // MARK: - Public API

    /// Sunrise and sunset on the calendar day containing `date` at the location.
    /// Returns `nil` during polar day or polar night, when the sun never crosses
    /// the horizon.
    static func calculateDaylight(
        for date: Date,
        at location: CLLocationCoordinate2D,
        timeZone: TimeZone = .current
    ) -> DaylightInfo? {
        guard let sunrise = sunTime(for: date, at: location, timeZone: timeZone, isRising: true, zenith: officialZenith),
              let sunset = sunTime(for: date, at: location, timeZone: timeZone, isRising: false, zenith: officialZenith) else {
            return nil
        }

        return DaylightInfo(
            sunrise: sunrise,
            sunset: sunset,
            daylightDuration: sunset.timeIntervalSince(sunrise),
            civilDawn: sunTime(for: date, at: location, timeZone: timeZone, isRising: true, zenith: civilZenith),
            civilDusk: sunTime(for: date, at: location, timeZone: timeZone, isRising: false, zenith: civilZenith)
        )
    }

    /// Change in daylight, in seconds, from one day to another.
    static func dailyChangeSeconds(
        from previousDate: Date,
        to currentDate: Date,
        at location: CLLocationCoordinate2D,
        timeZone: TimeZone = .current
    ) -> Int? {
        guard let previous = calculateDaylight(for: previousDate, at: location, timeZone: timeZone),
              let current = calculateDaylight(for: currentDate, at: location, timeZone: timeZone) else {
            return nil
        }
        return Int((current.daylightDuration - previous.daylightDuration).rounded())
    }

    /// Change in daylight, in seconds, since a reference day (usually a solstice).
    static func cumulativeDaylightChangeSeconds(
        since referenceDate: Date,
        to currentDate: Date,
        at location: CLLocationCoordinate2D,
        timeZone: TimeZone = .current
    ) -> Int? {
        dailyChangeSeconds(from: referenceDate, to: currentDate, at: location, timeZone: timeZone)
    }

    /// Rate of change in seconds per day, centred on `date` (the average of the
    /// change into and out of that day).
    static func daylightVelocity(
        for date: Date,
        at location: CLLocationCoordinate2D,
        timeZone: TimeZone = .current
    ) -> Int? {
        let calendar = gregorianCalendar(in: timeZone)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: date),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: date),
              let twoDayChange = dailyChangeSeconds(from: yesterday, to: tomorrow, at: location, timeZone: timeZone) else {
            return nil
        }
        return Int((Double(twoDayChange) / 2.0).rounded())
    }

    // MARK: - NOAA algorithm

    private static func sunTime(
        for date: Date,
        at location: CLLocationCoordinate2D,
        timeZone: TimeZone,
        isRising: Bool,
        zenith zenithDegrees: Double
    ) -> Date? {
        let calendar = gregorianCalendar(in: timeZone)
        let day = calendar.dateComponents([.year, .month, .day], from: date)

        guard let dayOfYear = calendar.ordinality(of: .day, in: .year, for: date),
              let daysInYear = calendar.range(of: .day, in: .year, for: date)?.count else {
            return nil
        }

        // Fractional year in radians, evaluated at local noon.
        let gamma = 2.0 * .pi / Double(daysInYear) * Double(dayOfYear - 1)

        // Equation of time (minutes)
        let eqTime = 229.18 * (0.000075 + 0.001868 * cos(gamma) - 0.032077 * sin(gamma)
                               - 0.014615 * cos(2 * gamma) - 0.040849 * sin(2 * gamma))

        // Solar declination (radians)
        let decl = 0.006918 - 0.399912 * cos(gamma) + 0.070257 * sin(gamma)
                 - 0.006758 * cos(2 * gamma) + 0.000907 * sin(2 * gamma)
                 - 0.002697 * cos(3 * gamma) + 0.00148 * sin(3 * gamma)

        let latRad = location.latitude * .pi / 180.0
        let zenith = zenithDegrees * .pi / 180.0
        let cosHA = cos(zenith) / (cos(latRad) * cos(decl)) - tan(latRad) * tan(decl)

        // The sun never reaches this zenith today (polar day or night).
        guard (-1.0...1.0).contains(cosHA) else { return nil }

        let hourAngle = acos(cosHA) * 180.0 / .pi
        let signedHourAngle = isRising ? hourAngle : -hourAngle

        // Minutes after midnight UTC on the location's calendar date.
        let minutesUTC = 720.0 - 4.0 * (location.longitude + signedHourAngle) - eqTime

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        guard let utcMidnight = utc.date(from: DateComponents(year: day.year, month: day.month, day: day.day)) else {
            return nil
        }
        return utcMidnight.addingTimeInterval(minutesUTC * 60.0)
    }

    private static func gregorianCalendar(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
