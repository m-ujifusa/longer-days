import Foundation
import CoreLocation

/// Solar calculator using NOAA algorithm for accurate sunrise/sunset calculations
struct SolarCalculator {

    struct DaylightInfo {
        let sunrise: Date
        let sunset: Date
        let daylightDuration: TimeInterval
        let civilDawn: Date?   // First light
        let civilDusk: Date?   // Last light

        var daylightMinutes: Int {
            Int(daylightDuration / 60)
        }

        var formattedDuration: String {
            let hours = Int(daylightDuration) / 3600
            let minutes = (Int(daylightDuration) % 3600) / 60
            return "\(hours) hr \(minutes) min"
        }
    }

    // MARK: - Public Methods

    /// Calculate sunrise and sunset for a given date and location
    static func calculateDaylight(for date: Date, at location: CLLocationCoordinate2D) -> DaylightInfo? {
        guard let sunrise = calculateSunTime(for: date, at: location, isRising: true),
              let sunset = calculateSunTime(for: date, at: location, isRising: false) else {
            return nil
        }

        // Calculate civil twilight (sun 6° below horizon)
        let civilDawn = calculateSunTime(for: date, at: location, isRising: true, zenithDegrees: 96.0)
        let civilDusk = calculateSunTime(for: date, at: location, isRising: false, zenithDegrees: 96.0)

        let duration = sunset.timeIntervalSince(sunrise)
        return DaylightInfo(sunrise: sunrise, sunset: sunset, daylightDuration: duration, civilDawn: civilDawn, civilDusk: civilDusk)
    }

    /// Calculate the change in daylight minutes between two dates
    static func daylightChange(from previousDate: Date, to currentDate: Date, at location: CLLocationCoordinate2D) -> Int? {
        guard let previous = calculateDaylight(for: previousDate, at: location),
              let current = calculateDaylight(for: currentDate, at: location) else {
            return nil
        }
        return current.daylightMinutes - previous.daylightMinutes
    }

    /// Calculate cumulative daylight change since a reference date
    static func cumulativeDaylightChange(since referenceDate: Date, to currentDate: Date, at location: CLLocationCoordinate2D) -> Int? {
        guard let reference = calculateDaylight(for: referenceDate, at: location),
              let current = calculateDaylight(for: currentDate, at: location) else {
            return nil
        }
        return current.daylightMinutes - reference.daylightMinutes
    }

    /// Calculate cumulative daylight change in seconds (more precise)
    static func cumulativeDaylightChangeSeconds(since referenceDate: Date, to currentDate: Date, at location: CLLocationCoordinate2D) -> Int? {
        guard let reference = calculateDaylight(for: referenceDate, at: location),
              let current = calculateDaylight(for: currentDate, at: location) else {
            return nil
        }
        return Int(current.daylightDuration - reference.daylightDuration)
    }

    /// Calculate the daily change in seconds (more precise than minutes)
    static func dailyChangeSeconds(from previousDate: Date, to currentDate: Date, at location: CLLocationCoordinate2D) -> Int? {
        guard let previous = calculateDaylight(for: previousDate, at: location),
              let current = calculateDaylight(for: currentDate, at: location) else {
            return nil
        }
        return Int(current.daylightDuration - previous.daylightDuration)
    }

    /// Calculate the velocity (rate of change) in seconds per day
    /// Uses a 3-day average for smoother results
    static func daylightVelocity(for date: Date, at location: CLLocationCoordinate2D) -> Int? {
        let calendar = Calendar.current
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: date),
              let tomorrow = calendar.date(byAdding: .day, value: 1, to: date) else {
            return nil
        }

        guard let yesterdayInfo = calculateDaylight(for: yesterday, at: location),
              let tomorrowInfo = calculateDaylight(for: tomorrow, at: location) else {
            return nil
        }

        // Average change over 2 days
        let totalChange = tomorrowInfo.daylightDuration - yesterdayInfo.daylightDuration
        return Int(totalChange / 2.0)
    }

    /// Get daylight data for the last N days
    static func recentHistory(days: Int, endingOn date: Date, at location: CLLocationCoordinate2D) -> [(date: Date, changeSeconds: Int)] {
        let calendar = Calendar.current
        var results: [(Date, Int)] = []

        for i in (1...days).reversed() {
            guard let targetDate = calendar.date(byAdding: .day, value: -i + 1, to: date),
                  let previousDate = calendar.date(byAdding: .day, value: -1, to: targetDate),
                  let change = dailyChangeSeconds(from: previousDate, to: targetDate, at: location) else {
                continue
            }
            results.append((targetDate, change))
        }

        return results
    }

    // MARK: - NOAA Solar Calculation Algorithm

    /// Zenith angle at sunrise/sunset: 90° plus 50 arcminutes for refraction and the solar radius
    private static let sunriseZenithDegrees = 90.833

    /// The time the sun crosses the given zenith on the local calendar day containing `date`,
    /// or nil if it never does (polar day/night).
    private static func calculateSunTime(for date: Date, at location: CLLocationCoordinate2D, isRising: Bool, zenithDegrees: Double = sunriseZenithDegrees) -> Date? {
        // Midnight UTC of the local calendar date. Working in absolute time from here
        // keeps the result correct on days when the clocks change.
        let localSeconds = date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))
        let utcMidnight = (localSeconds / 86400.0).rounded(.down) * 86400.0

        // Solar noon before applying the equation of time
        let meanNoon = utcMidnight + (720.0 - 4.0 * location.longitude) * 60.0

        let latRad = radians(location.latitude)
        let cosZenith = cos(radians(zenithDegrees))

        // The sun moves during the day, so start at solar noon and repeatedly
        // re-evaluate its position at the latest estimate of the event time.
        var eventTime = meanNoon
        var cosHA = 0.0
        for _ in 0..<5 {
            let sun = solarPosition(at: eventTime)
            cosHA = cosZenith / (cos(latRad) * cos(sun.declination)) - tan(latRad) * tan(sun.declination)

            // Clamp so that an early estimate just past the polar limit can still converge
            let hourAngle = degrees(acos(min(1.0, max(-1.0, cosHA))))
            let minutesFromNoon = (isRising ? -4.0 : 4.0) * hourAngle
            eventTime = meanNoon + (minutesFromNoon - sun.equationOfTime) * 60.0
        }

        // The sun never rises or never sets at this location on this day
        guard abs(cosHA) <= 1.0 else { return nil }

        return Date(timeIntervalSince1970: eventTime)
    }

    /// Solar declination (radians) and equation of time (minutes) at a Unix time,
    /// using the NOAA solar calculator equations (from Meeus, "Astronomical Algorithms")
    private static func solarPosition(at unixTime: TimeInterval) -> (declination: Double, equationOfTime: Double) {
        // Julian centuries since J2000.0 (JD 2451545.0 = 2000-01-01 12:00 UTC)
        let t = (unixTime - 946_728_000.0) / (86400.0 * 36525.0)

        let meanLongitude = radians((280.46646 + t * (36000.76983 + t * 0.0003032)).truncatingRemainder(dividingBy: 360.0))
        let meanAnomaly = radians(357.52911 + t * (35999.05029 - t * 0.0001537))
        let eccentricity = 0.016708634 - t * (0.000042037 + t * 0.0000001267)

        let equationOfCenter = radians(
            sin(meanAnomaly) * (1.914602 - t * (0.004817 + t * 0.000014))
            + sin(2.0 * meanAnomaly) * (0.019993 - t * 0.000101)
            + sin(3.0 * meanAnomaly) * 0.000289
        )

        // Apparent longitude and obliquity, corrected for nutation and aberration
        let ascendingNode = radians(125.04 - 1934.136 * t)
        let apparentLongitude = meanLongitude + equationOfCenter - radians(0.00569 + 0.00478 * sin(ascendingNode))
        let meanObliquitySeconds = 21.448 - t * (46.815 + t * (0.00059 - t * 0.001813))
        let obliquity = radians(23.0 + (26.0 + meanObliquitySeconds / 60.0) / 60.0 + 0.00256 * cos(ascendingNode))

        let declination = asin(sin(obliquity) * sin(apparentLongitude))

        let y = tan(obliquity / 2.0) * tan(obliquity / 2.0)
        let equationOfTime = 4.0 * degrees(
            y * sin(2.0 * meanLongitude)
            - 2.0 * eccentricity * sin(meanAnomaly)
            + 4.0 * eccentricity * y * sin(meanAnomaly) * cos(2.0 * meanLongitude)
            - 0.5 * y * y * sin(4.0 * meanLongitude)
            - 1.25 * eccentricity * eccentricity * sin(2.0 * meanAnomaly)
        )

        return (declination, equationOfTime)
    }

    private static func radians(_ degrees: Double) -> Double { degrees * .pi / 180.0 }
    private static func degrees(_ radians: Double) -> Double { radians * 180.0 / .pi }
}
