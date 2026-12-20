import Foundation
import CoreLocation

/// Everything the app, widget and notifications show for one moment at one
/// location, computed in one place.
struct DaylightSnapshot {
    let date: Date
    let location: SavedLocation

    /// `nil` during polar day or night.
    let daylight: SolarCalculator.DaylightInfo?

    /// Change compared with yesterday, in seconds.
    let dailyChangeSeconds: Int
    /// Change since the most recent solstice, in seconds.
    let cumulativeChangeSeconds: Int

    let season: Season
    let recentSolstice: SolarEvent
    let nextSolstice: SolarEvent
    let nextEquinox: SolarEvent

    let daysSinceSolstice: Int
    let daysUntilSolstice: Int
    let daysUntilEquinox: Int

    /// 0.0 at the last solstice, 1.0 at the next one.
    let progress: Double

    /// The equinox of the current half-year, when daylight changes fastest.
    let peakEquinox: SolarEvent
    /// Rate of change at `peakEquinox`, in seconds per day (always positive).
    let peakVelocitySeconds: Int

    init(date: Date = Date(), location: SavedLocation) {
        let calendar = location.calendar
        let timeZone = location.timeZone
        let coordinate = location.coordinate
        let hemisphere = location.hemisphere

        self.date = date
        self.location = location
        daylight = SolarCalculator.calculateDaylight(for: date, at: coordinate, timeZone: timeZone)

        recentSolstice = SolsticeInfo.mostRecentSolstice(onOrBefore: date, calendar: calendar)
        nextSolstice = SolsticeInfo.nextSolstice(after: date, calendar: calendar)
        nextEquinox = SolsticeInfo.nextEquinox(after: date, calendar: calendar)
        season = recentSolstice.isWinterSolstice(in: hemisphere) ? .gainingDaylight : .losingDaylight

        let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        dailyChangeSeconds = SolarCalculator.dailyChangeSeconds(
            from: yesterday, to: date, at: coordinate, timeZone: timeZone) ?? 0
        cumulativeChangeSeconds = SolarCalculator.cumulativeDaylightChangeSeconds(
            since: recentSolstice.date, to: date, at: coordinate, timeZone: timeZone) ?? 0

        daysSinceSolstice = SolsticeInfo.calendarDays(from: recentSolstice.date, to: date, calendar: calendar)
        daysUntilSolstice = SolsticeInfo.calendarDays(from: date, to: nextSolstice.date, calendar: calendar)
        daysUntilEquinox = SolsticeInfo.calendarDays(from: date, to: nextEquinox.date, calendar: calendar)

        let halfYear = daysSinceSolstice + daysUntilSolstice
        progress = halfYear > 0 ? Double(daysSinceSolstice) / Double(halfYear) : 0

        // The equinox between the last solstice and the next one.
        let recent = recentSolstice
        peakEquinox = SolsticeInfo.events(around: recent.date)
            .first { !$0.kind.isSolstice && $0.date > recent.date } ?? nextEquinox
        peakVelocitySeconds = abs(SolarCalculator.daylightVelocity(
            for: peakEquinox.date, at: coordinate, timeZone: timeZone) ?? 0)
    }

    // MARK: - Derived values

    var isGainingDaylight: Bool {
        season == .gainingDaylight
    }

    var hemisphere: Hemisphere {
        location.hemisphere
    }

    /// True on the calendar day of a solstice.
    var isSolsticeDay: Bool {
        daysSinceSolstice == 0
    }

    /// Short date of the last solstice in the location's time zone, e.g. "Dec 21".
    var solsticeLabel: String {
        DateText.string(recentSolstice.date, format: "MMM d", timeZone: location.timeZone)
    }

    /// Short date of the peak equinox, e.g. "Mar 20".
    var peakLabel: String {
        DateText.string(peakEquinox.date, format: "MMM d", timeZone: location.timeZone)
    }

    /// Current rate as a fraction of the peak rate, 0...1.
    var fractionOfPeakRate: Double {
        guard peakVelocitySeconds > 0 else { return 0 }
        return min(1, Double(abs(dailyChangeSeconds)) / Double(peakVelocitySeconds))
    }

    /// The solstice the current half-year is heading towards, e.g. "summer solstice".
    var nextSolsticeName: String {
        nextSolstice.name(in: hemisphere)
    }
}

extension DaylightSnapshot {
    /// A snapshot at noon on a day of 2025 at the sample location, for previews.
    static func preview(month: Int, day: Int, location: SavedLocation = .sample) -> DaylightSnapshot {
        let date = location.calendar.date(from: DateComponents(year: 2025, month: month, day: day, hour: 12)) ?? Date()
        return DaylightSnapshot(date: date, location: location)
    }
}
