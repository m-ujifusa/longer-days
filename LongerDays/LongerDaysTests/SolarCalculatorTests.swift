import XCTest
import CoreLocation
@testable import LongerDays

final class SolarCalculatorTests: XCTestCase {

    let minneapolis = SavedLocation(latitude: 44.9778, longitude: -93.2650, name: "Minneapolis, MN",
                                    timeZoneIdentifier: "America/Chicago", isManual: true)
    let sydney = SavedLocation(latitude: -33.8688, longitude: 151.2093, name: "Sydney",
                               timeZoneIdentifier: "Australia/Sydney", isManual: true)
    let tokyo = SavedLocation(latitude: 35.6762, longitude: 139.6503, name: "Tokyo",
                              timeZoneIdentifier: "Asia/Tokyo", isManual: true)

    /// A date at the given local time at `location`.
    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0,
              at location: SavedLocation) -> Date {
        location.calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    func daylight(_ location: SavedLocation, _ date: Date) throws -> SolarCalculator.DaylightInfo {
        try XCTUnwrap(SolarCalculator.calculateDaylight(for: date, at: location.coordinate, timeZone: location.timeZone))
    }

    func localTime(_ date: Date, _ location: SavedLocation) -> (hour: Int, minute: Int) {
        let parts = location.calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour!, parts.minute!)
    }

    // MARK: - Daylight duration

    func testWinterSolsticeDaylight() throws {
        // Minneapolis, Dec 21 2024: about 8 h 46 min
        let info = try daylight(minneapolis, date(2024, 12, 21, at: minneapolis))
        assertIntEqual(info.daylightMinutes, 526, accuracy: 5, "Winter solstice daylight")
    }

    func testSummerSolsticeDaylight() throws {
        // Minneapolis, Jun 20 2025: about 15 h 37 min
        let info = try daylight(minneapolis, date(2025, 6, 20, at: minneapolis))
        assertIntEqual(info.daylightMinutes, 937, accuracy: 5, "Summer solstice daylight")
    }

    func testEquinoxDaylight() throws {
        let info = try daylight(minneapolis, date(2025, 3, 20, at: minneapolis))
        assertIntEqual(info.daylightMinutes, 730, accuracy: 10, "Equinox daylight is about 12 hours")
    }

    func testEquatorDaylightBarelyChanges() throws {
        let equator = SavedLocation(latitude: 0, longitude: 0, name: "", timeZoneIdentifier: "UTC", isManual: true)
        let december = try daylight(equator, date(2024, 12, 21, at: equator))
        let june = try daylight(equator, date(2025, 6, 21, at: equator))
        assertIntEqual(december.daylightMinutes, 727, accuracy: 10, "Equator daylight")
        XCTAssertLessThan(abs(december.daylightMinutes - june.daylightMinutes), 5)
    }

    func testSunriseAndSunsetLocalTimes() throws {
        // Minneapolis Dec 21 2024: sunrise 7:49, sunset 16:34 CST
        let info = try daylight(minneapolis, date(2024, 12, 21, at: minneapolis))
        let sunrise = localTime(info.sunrise, minneapolis)
        let sunset = localTime(info.sunset, minneapolis)
        assertIntEqual(sunrise.hour * 60 + sunrise.minute, 7 * 60 + 49, accuracy: 4, "Sunrise")
        assertIntEqual(sunset.hour * 60 + sunset.minute, 16 * 60 + 34, accuracy: 4, "Sunset")
    }

    func testDaylightSavingTimeDay() throws {
        // Jul 4 2025 in CDT: sunrise about 5:30, sunset about 21:02
        let info = try daylight(minneapolis, date(2025, 7, 4, at: minneapolis))
        let sunrise = localTime(info.sunrise, minneapolis)
        assertIntEqual(sunrise.hour * 60 + sunrise.minute, 5 * 60 + 30, accuracy: 5, "DST sunrise")
    }

    func testTimesUseTheLocationsTimeZone() throws {
        // Tokyo Dec 21 2024: sunrise 6:47, sunset 16:32 JST, regardless of the device's zone.
        let info = try daylight(tokyo, date(2024, 12, 21, at: tokyo))
        let sunrise = localTime(info.sunrise, tokyo)
        let sunset = localTime(info.sunset, tokyo)
        assertIntEqual(sunrise.hour * 60 + sunrise.minute, 6 * 60 + 47, accuracy: 4, "Tokyo sunrise")
        assertIntEqual(sunset.hour * 60 + sunset.minute, 16 * 60 + 32, accuracy: 4, "Tokyo sunset")
        XCTAssertLessThan(info.sunrise, info.sunset)
    }

    func testCivilTwilight() throws {
        let info = try daylight(minneapolis, date(2025, 1, 15, at: minneapolis))
        let dawn = try XCTUnwrap(info.civilDawn)
        let dusk = try XCTUnwrap(info.civilDusk)
        let before = info.sunrise.timeIntervalSince(dawn) / 60
        let after = dusk.timeIntervalSince(info.sunset) / 60
        XCTAssert((25...40).contains(before), "Civil dawn \(before) min before sunrise")
        XCTAssert((25...40).contains(after), "Civil dusk \(after) min after sunset")
    }

    func testPolarNightReturnsNil() {
        let svalbard = SavedLocation(latitude: 78.22, longitude: 15.65, name: "", timeZoneIdentifier: "Europe/Oslo", isManual: true)
        XCTAssertNil(SolarCalculator.calculateDaylight(for: date(2024, 12, 21, at: svalbard),
                                                       at: svalbard.coordinate, timeZone: svalbard.timeZone))
    }

    // MARK: - Changes

    func testDailyChangeInJanuary() throws {
        let change = try XCTUnwrap(SolarCalculator.dailyChangeSeconds(
            from: date(2025, 1, 15, at: minneapolis), to: date(2025, 1, 16, at: minneapolis),
            at: minneapolis.coordinate, timeZone: minneapolis.timeZone))
        XCTAssert((90...150).contains(change), "Mid-January gain was \(change)s")
    }

    func testCumulativeChangeTwoWeeksAfterSolstice() throws {
        let change = try XCTUnwrap(SolarCalculator.cumulativeDaylightChangeSeconds(
            since: date(2024, 12, 21, at: minneapolis), to: date(2025, 1, 4, at: minneapolis),
            at: minneapolis.coordinate, timeZone: minneapolis.timeZone))
        XCTAssert((5 * 60...12 * 60).contains(change), "Two-week gain was \(change)s")
    }

    func testVelocityPeaksAtEquinox() throws {
        let equinox = try XCTUnwrap(SolarCalculator.daylightVelocity(
            for: date(2025, 3, 20, at: minneapolis), at: minneapolis.coordinate, timeZone: minneapolis.timeZone))
        let solstice = try XCTUnwrap(SolarCalculator.daylightVelocity(
            for: date(2025, 6, 21, at: minneapolis), at: minneapolis.coordinate, timeZone: minneapolis.timeZone))
        XCTAssertGreaterThan(equinox, 150)
        XCTAssertLessThan(abs(solstice), 15)
    }

    // MARK: - Solstice and equinox dates

    func testEventDatesMatchPublishedTimes() {
        // Published UTC times (USNO). The mean formulas are within about an hour.
        let expected: [(SolarEvent.Kind, Int, Date)] = [
            (.decemberSolstice, 2024, utc(2024, 12, 21, 9, 20)),
            (.marchEquinox, 2025, utc(2025, 3, 20, 9, 1)),
            (.juneSolstice, 2025, utc(2025, 6, 21, 2, 42)),
            (.septemberEquinox, 2025, utc(2025, 9, 22, 18, 19)),
            (.decemberSolstice, 2025, utc(2025, 12, 21, 15, 3)),
            (.juneSolstice, 2026, utc(2026, 6, 21, 8, 24)),
            (.decemberSolstice, 2026, utc(2026, 12, 21, 20, 50)),
        ]
        for (kind, year, published) in expected {
            let event = SolsticeInfo.events(for: year).first { $0.kind == kind }!
            let minutesOff = abs(event.date.timeIntervalSince(published)) / 60
            XCTAssertLessThan(minutesOff, 60, "\(kind) \(year) is off by \(Int(minutesOff)) min")
        }
    }

    func testSolsticeDayDetection() {
        // The Jun 2025 solstice was 21:42 on Jun 20 in Minneapolis.
        let calendar = minneapolis.calendar
        XCTAssertEqual(SolsticeInfo.solstice(onDayOf: date(2025, 6, 20, at: minneapolis), calendar: calendar)?.kind, .juneSolstice)
        XCTAssertNil(SolsticeInfo.solstice(onDayOf: date(2025, 6, 21, at: minneapolis), calendar: calendar))
        XCTAssertEqual(SolsticeInfo.solstice(onDayOf: date(2024, 12, 21, at: minneapolis), calendar: calendar)?.kind, .decemberSolstice)
        XCTAssertNil(SolsticeInfo.solstice(onDayOf: date(2025, 3, 15, at: minneapolis), calendar: calendar))
    }

    func testSeasonNorthernHemisphere() {
        let calendar = minneapolis.calendar
        XCTAssertEqual(SolsticeInfo.season(for: date(2025, 1, 15, at: minneapolis), hemisphere: .northern, calendar: calendar), .gainingDaylight)
        XCTAssertEqual(SolsticeInfo.season(for: date(2025, 7, 15, at: minneapolis), hemisphere: .northern, calendar: calendar), .losingDaylight)
        // The solstice day itself starts the new season.
        XCTAssertEqual(SolsticeInfo.season(for: date(2024, 12, 21, at: minneapolis), hemisphere: .northern, calendar: calendar), .gainingDaylight)
        XCTAssertEqual(SolsticeInfo.season(for: date(2024, 12, 20, at: minneapolis), hemisphere: .northern, calendar: calendar), .losingDaylight)
    }

    func testSouthernHemisphere() {
        let january = DaylightSnapshot(date: date(2025, 1, 15, at: sydney), location: sydney)
        XCTAssertFalse(january.isGainingDaylight)
        XCTAssertLessThan(january.dailyChangeSeconds, 0)
        XCTAssertLessThan(january.cumulativeChangeSeconds, 0)
        XCTAssertEqual(january.recentSolstice.name(in: .southern), "summer solstice")
        XCTAssertEqual(january.nextSolsticeName, "winter solstice")
        XCTAssertEqual(january.nextEquinox.name(in: .southern), "fall equinox")

        let august = DaylightSnapshot(date: date(2025, 8, 15, at: sydney), location: sydney)
        XCTAssertTrue(august.isGainingDaylight)
        XCTAssertGreaterThan(august.cumulativeChangeSeconds, 0)
    }

    // MARK: - Snapshot

    func testDaysSinceSolsticeCountsCalendarDays() {
        // Dec 2026 solstice is 14:50 CST on Dec 21. The next morning is one day later,
        // even though fewer than 24 hours have passed.
        let morning = DaylightSnapshot(date: date(2026, 12, 22, hour: 8, at: minneapolis), location: minneapolis)
        XCTAssertEqual(morning.daysSinceSolstice, 1)

        let solsticeMorning = DaylightSnapshot(date: date(2026, 12, 21, hour: 8, at: minneapolis), location: minneapolis)
        XCTAssertEqual(solsticeMorning.daysSinceSolstice, 0)
        XCTAssertTrue(solsticeMorning.isSolsticeDay)
        XCTAssertTrue(solsticeMorning.isGainingDaylight)
        XCTAssertEqual(solsticeMorning.cumulativeChangeSeconds, 0)
    }

    func testCountdowns() {
        let snapshot = DaylightSnapshot(date: date(2025, 2, 1, at: minneapolis), location: minneapolis)
        XCTAssertEqual(snapshot.daysSinceSolstice, 42)
        XCTAssertEqual(snapshot.nextEquinox.kind, .marchEquinox)
        XCTAssertEqual(snapshot.daysUntilEquinox, 47)
        XCTAssertEqual(snapshot.nextSolstice.kind, .juneSolstice)
        XCTAssertEqual(snapshot.daysUntilSolstice, 139)
        XCTAssertEqual(snapshot.solsticeLabel, "Dec 21")
    }

    func testPeakIsTheEquinoxOfTheCurrentHalfYear() {
        // In late December the peak is the coming March equinox, not last March's.
        let snapshot = DaylightSnapshot(date: date(2026, 12, 28, at: minneapolis), location: minneapolis)
        XCTAssertEqual(snapshot.peakEquinox.kind, .marchEquinox)
        XCTAssertEqual(minneapolis.calendar.component(.year, from: snapshot.peakEquinox.date), 2027)
        XCTAssertGreaterThan(snapshot.peakVelocitySeconds, 150)
        XCTAssertLessThan(snapshot.fractionOfPeakRate, 0.2)

        let autumn = DaylightSnapshot(date: date(2025, 8, 1, at: minneapolis), location: minneapolis)
        XCTAssertEqual(autumn.peakEquinox.kind, .septemberEquinox)
    }

    func testProgressThroughHalfYear() {
        let start = DaylightSnapshot(date: date(2024, 12, 25, at: minneapolis), location: minneapolis)
        assertDoubleEqual(start.progress, 0.02, accuracy: 0.02, "Progress after winter solstice")

        let middle = DaylightSnapshot(date: date(2025, 3, 20, at: minneapolis), location: minneapolis)
        assertDoubleEqual(middle.progress, 0.49, accuracy: 0.03, "Progress at equinox")

        let end = DaylightSnapshot(date: date(2025, 6, 19, at: minneapolis), location: minneapolis)
        assertDoubleEqual(end.progress, 0.99, accuracy: 0.02, "Progress before summer solstice")
    }

    // MARK: - Notifications

    let defaultSettings = NotificationSettings(notifyAtSunrise: true, customHour: 7, customMinute: 0,
                                               showDailyChange: true, showChangeSinceSolstice: true,
                                               pauseWhileLosingDaylight: false)

    func testPlanSchedulesSixtyFourDays() {
        let now = date(2025, 1, 10, hour: 9, at: minneapolis)
        let plan = NotificationPlanner.plan(from: now, location: minneapolis, settings: defaultSettings)
        XCTAssertEqual(plan.count, NotificationPlanner.maxNotifications)
        XCTAssertTrue(plan.allSatisfy { $0.fireDate > now })
        // 9am is after sunrise, so the first notification is tomorrow's sunrise.
        XCTAssertEqual(minneapolis.calendar.component(.day, from: plan[0].fireDate), 11)
        XCTAssertTrue(plan[0].body.contains("today | +"))
        XCTAssertTrue(plan[0].body.hasSuffix("since Dec 21"))
    }

    func testPlanPausesWhileLosingDaylight() {
        var settings = defaultSettings
        settings.pauseWhileLosingDaylight = true
        let now = date(2025, 6, 1, at: minneapolis)
        let plan = NotificationPlanner.plan(from: now, location: minneapolis, settings: settings)
        let calendar = minneapolis.calendar

        // June 1–19, the solstice greeting on June 20, then nothing until December 21.
        let solsticeGreeting = plan.first { $0.body.contains("Summer Solstice") }
        XCTAssertNotNil(solsticeGreeting)
        XCTAssertFalse(plan.contains { calendar.component(.month, from: $0.fireDate) == 8 })
        let firstAfterPause = plan.first { $0.fireDate > solsticeGreeting!.fireDate }!
        XCTAssertEqual(calendar.dateComponents([.month, .day], from: firstAfterPause.fireDate), DateComponents(month: 12, day: 21))
        XCTAssertTrue(firstAfterPause.body.contains("Winter Solstice"))
    }

    func testPlanEndsNearThePole() {
        // The sun is up or down for months at a time; scheduling must still finish.
        let pole = SavedLocation(latitude: 89.5, longitude: 0, name: "", timeZoneIdentifier: "UTC", isManual: true)
        // Only the few days around the equinoxes have a sunrise at all.
        let plan = NotificationPlanner.plan(from: date(2025, 1, 1, at: pole), location: pole, settings: defaultSettings)
        XCTAssertLessThan(plan.count, 20)
    }

    func testPlanUsesCustomTime() {
        var settings = defaultSettings
        settings.notifyAtSunrise = false
        settings.customHour = 7
        settings.customMinute = 30
        let plan = NotificationPlanner.plan(from: date(2025, 1, 10, hour: 6, at: minneapolis), location: minneapolis,
                                            settings: settings, deviceCalendar: minneapolis.calendar)
        let time = localTime(plan[0].fireDate, minneapolis)
        XCTAssertEqual(time.hour, 7)
        XCTAssertEqual(time.minute, 30)
        XCTAssertEqual(minneapolis.calendar.component(.day, from: plan[0].fireDate), 10)
    }

    func testMessageContent() throws {
        let snapshot = DaylightSnapshot(date: date(2025, 2, 1, at: minneapolis), location: minneapolis)
        var settings = defaultSettings
        settings.showChangeSinceSolstice = false
        let daily = try XCTUnwrap(NotificationPlanner.message(for: snapshot, settings: settings))
        XCTAssertEqual(daily.title, "☀️ Daylight Update")
        XCTAssertTrue(daily.body.hasPrefix("+2m"))
        XCTAssertFalse(daily.body.contains("since"))

        settings.showDailyChange = false
        XCTAssertNil(NotificationPlanner.message(for: snapshot, settings: settings))
    }

    func testSouthernSolsticeGreeting() throws {
        // The June solstice is the winter solstice in Sydney.
        let snapshot = DaylightSnapshot(date: date(2025, 6, 21, at: sydney), location: sydney)
        XCTAssertTrue(snapshot.isSolsticeDay)
        let message = try XCTUnwrap(NotificationPlanner.message(for: snapshot, settings: defaultSettings))
        XCTAssertTrue(message.body.contains("Winter Solstice"))
    }

    // MARK: - Formatting

    func testDurationFormat() {
        XCTAssertEqual(DurationFormat.hms(3723), "1h 2m 3s")
        XCTAssertEqual(DurationFormat.hms(-125, signed: true), "-2m 5s")
        XCTAssertEqual(DurationFormat.hms(7, signed: true), "+7s")
        XCTAssertEqual(DurationFormat.compact(3723, signed: true), "+1h 2m")
        XCTAssertEqual(DurationFormat.compact(125), "2m 5s")
        XCTAssertEqual(DurationFormat.hoursMinutes(8 * 3600 + 46 * 60 + 59), "8HR 46MIN")
        XCTAssertEqual(DurationFormat.hoursMinutes(46 * 60), "46MIN")
    }

    // MARK: - Location storage

    func testLocationStoreMigratesLegacyKeys() throws {
        let shared = try XCTUnwrap(UserDefaults(suiteName: "test.shared.\(UUID())"))
        let legacy = try XCTUnwrap(UserDefaults(suiteName: "test.legacy.\(UUID())"))
        legacy.set(44.9778, forKey: "savedLatitude")
        legacy.set(-93.265, forKey: "savedLongitude")
        legacy.set("Minneapolis, MN", forKey: "savedLocationName")
        legacy.set(true, forKey: "isManualLocation")

        let migrated = try XCTUnwrap(LocationStore.load(from: shared, legacyDefaults: legacy))
        XCTAssertEqual(migrated.name, "Minneapolis, MN")
        XCTAssertEqual(migrated.latitude, 44.9778)
        XCTAssertTrue(migrated.isManual)
        XCTAssertNil(migrated.timeZoneIdentifier)
        XCTAssertNil(legacy.object(forKey: "savedLatitude"), "Legacy keys are removed after migration")

        // Loads the migrated value from the shared store afterwards.
        XCTAssertEqual(LocationStore.load(from: shared, legacyDefaults: legacy), migrated)

        LocationStore.save(tokyo, to: shared, legacyDefaults: legacy)
        XCTAssertEqual(LocationStore.load(from: shared, legacyDefaults: legacy), tokyo)

        LocationStore.clear(from: shared, legacyDefaults: legacy)
        XCTAssertNil(LocationStore.load(from: shared, legacyDefaults: legacy))
    }
}

// MARK: - Helpers

extension XCTestCase {
    func assertIntEqual(_ actual: Int, _ expected: Int, accuracy: Int, _ message: String,
                        file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(abs(actual - expected) <= accuracy,
                      "\(message) - Expected \(expected) ± \(accuracy), got \(actual)", file: file, line: line)
    }

    func assertDoubleEqual(_ actual: Double, _ expected: Double, accuracy: Double, _ message: String,
                           file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(abs(actual - expected) <= accuracy,
                      "\(message) - Expected \(expected) ± \(accuracy), got \(actual)", file: file, line: line)
    }
}
