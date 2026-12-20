import Foundation

/// A solstice or equinox at a specific instant.
struct SolarEvent: Equatable {
    enum Kind: CaseIterable {
        case marchEquinox
        case juneSolstice
        case septemberEquinox
        case decemberSolstice

        var isSolstice: Bool {
            self == .juneSolstice || self == .decemberSolstice
        }
    }

    let kind: Kind
    let date: Date

    /// Seasonal name, which depends on the hemisphere ("winter solstice" for
    /// the December solstice in the north, "summer solstice" in the south).
    func name(in hemisphere: Hemisphere) -> String {
        let northern = hemisphere == .northern
        switch kind {
        case .marchEquinox: return northern ? "spring equinox" : "fall equinox"
        case .juneSolstice: return northern ? "summer solstice" : "winter solstice"
        case .septemberEquinox: return northern ? "fall equinox" : "spring equinox"
        case .decemberSolstice: return northern ? "winter solstice" : "summer solstice"
        }
    }

    /// True for the solstice after which daylight starts increasing.
    func isWinterSolstice(in hemisphere: Hemisphere) -> Bool {
        switch hemisphere {
        case .northern: return kind == .decemberSolstice
        case .southern: return kind == .juneSolstice
        }
    }
}

enum Season: Equatable {
    case gainingDaylight
    case losingDaylight
}

/// Solstice and equinox dates, and day counting relative to them.
///
/// Day-level questions ("is today the solstice?", "how many days since?") are
/// answered on the location's calendar, so pass the location's calendar.
enum SolsticeInfo {

    // MARK: - Event dates

    /// The four events of a year, in chronological order.
    static func events(for year: Int) -> [SolarEvent] {
        SolarEvent.Kind.allCases.map { SolarEvent(kind: $0, date: eventDate($0, year: year)) }
    }

    /// Events from the year before to the year after `date`, in order.
    static func events(around date: Date) -> [SolarEvent] {
        let year = utcCalendar.component(.year, from: date)
        return (year - 1...year + 1).flatMap { events(for: $0) }
    }

    /// The most recent solstice whose calendar day is on or before the day of `date`.
    /// On the solstice day itself, that solstice is returned.
    static func mostRecentSolstice(onOrBefore date: Date, calendar: Calendar) -> SolarEvent {
        let today = calendar.startOfDay(for: date)
        return events(around: date)
            .filter { $0.kind.isSolstice && calendar.startOfDay(for: $0.date) <= today }
            .last!
    }

    /// The first solstice whose calendar day is after the day of `date`.
    static func nextSolstice(after date: Date, calendar: Calendar) -> SolarEvent {
        nextEvent(after: date, calendar: calendar) { $0.isSolstice }
    }

    /// The first equinox whose calendar day is after the day of `date`.
    static func nextEquinox(after date: Date, calendar: Calendar) -> SolarEvent {
        nextEvent(after: date, calendar: calendar) { !$0.isSolstice }
    }

    /// The solstice falling on the same calendar day as `date`, if any.
    static func solstice(onDayOf date: Date, calendar: Calendar) -> SolarEvent? {
        events(around: date).first { $0.kind.isSolstice && calendar.isDate($0.date, inSameDayAs: date) }
    }

    /// Whether days are getting longer or shorter. Starts on the day of the
    /// winter solstice and lasts until the day before the summer solstice.
    static func season(for date: Date, hemisphere: Hemisphere, calendar: Calendar) -> Season {
        mostRecentSolstice(onOrBefore: date, calendar: calendar).isWinterSolstice(in: hemisphere)
            ? .gainingDaylight
            : .losingDaylight
    }

    /// Whole calendar days from the day of `start` to the day of `end`.
    static func calendarDays(from start: Date, to end: Date, calendar: Calendar) -> Int {
        calendar.dateComponents([.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)).day ?? 0
    }

    // MARK: - Private

    private static func nextEvent(after date: Date, calendar: Calendar, where matches: (SolarEvent.Kind) -> Bool) -> SolarEvent {
        let today = calendar.startOfDay(for: date)
        return events(around: date)
            .first { matches($0.kind) && calendar.startOfDay(for: $0.date) > today }!
    }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    /// Mean equinox/solstice instants from Meeus, *Astronomical Algorithms*,
    /// table 27.C (valid 2000–3000). Accurate to within roughly an hour, which
    /// is enough to place the event on the right calendar day.
    private static func eventDate(_ kind: SolarEvent.Kind, year: Int) -> Date {
        let y = Double(year - 2000) / 1000.0
        let jde: Double
        switch kind {
        case .marchEquinox:
            jde = 2451623.80984 + 365242.37404 * y + 0.05169 * y * y - 0.00411 * pow(y, 3) - 0.00057 * pow(y, 4)
        case .juneSolstice:
            jde = 2451716.56767 + 365241.62603 * y + 0.00325 * y * y + 0.00888 * pow(y, 3) - 0.00030 * pow(y, 4)
        case .septemberEquinox:
            jde = 2451810.21715 + 365242.01767 * y - 0.11575 * y * y + 0.00337 * pow(y, 3) + 0.00078 * pow(y, 4)
        case .decemberSolstice:
            jde = 2451900.05952 + 365242.74049 * y - 0.06223 * y * y - 0.00823 * pow(y, 3) + 0.00032 * pow(y, 4)
        }
        // JD 2440587.5 is the Unix epoch.
        return Date(timeIntervalSince1970: (jde - 2440587.5) * 86400.0)
    }
}
