import XCTest
@testable import Tend

// All tests use a fixed Gregorian/UTC calendar for deterministic date math.
//
// Default season config (Northern hemisphere):
//   Growing: 1 March – 31 October  (startMonth=3 startDay=1  endMonth=10 endDay=31)
//   Dormant: 1 November – 28 February
//
// Key dates used:
//   2024-01-15  Mon — dormant season
//   2024-02-28  Wed — last day of dormant (Northern hemisphere)
//   2024-03-01  Fri — first day of growing season
//   2024-07-15  Mon — mid growing season
//   2024-10-31  Thu — last day of growing season
//   2024-11-01  Fri — first day of dormant season
//   2024-11-15  Fri — dormant season
//   2024-12-01  Sun — dormant season
//   2024-12-29  Sun — dormant + 28 days from Dec 1
//   2025-03-01  Sat — start of next growing season (used as parking target)
final class SeasonalSchedulerTests: XCTestCase {

    let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    // Northern hemisphere config
    var northern: SeasonalConfig {
        SeasonalConfig(
            growingInterval: 14,
            dormantInterval: 28,
            startMonth: 3, startDay: 1,
            endMonth: 10, endDay: 31
        )
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    // MARK: - isInGrowingSeason (Northern hemisphere, no wrap)

    func testGrowingSeason_firstDay() {
        XCTAssertTrue(Scheduler.isInGrowingSeason(
            date: date(2024, 3, 1),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    func testGrowingSeason_lastDay() {
        XCTAssertTrue(Scheduler.isInGrowingSeason(
            date: date(2024, 10, 31),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    func testGrowingSeason_midSummer() {
        XCTAssertTrue(Scheduler.isInGrowingSeason(
            date: date(2024, 7, 15),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    func testGrowingSeason_dayBeforeStart_isDormant() {
        XCTAssertFalse(Scheduler.isInGrowingSeason(
            date: date(2024, 2, 28),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    func testGrowingSeason_dayAfterEnd_isDormant() {
        XCTAssertFalse(Scheduler.isInGrowingSeason(
            date: date(2024, 11, 1),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    func testGrowingSeason_midWinter_isDormant() {
        XCTAssertFalse(Scheduler.isInGrowingSeason(
            date: date(2024, 1, 15),
            startMonth: 3, startDay: 1, endMonth: 10, endDay: 31,
            calendar: calendar
        ))
    }

    // MARK: - isInGrowingSeason (Southern hemisphere, wraps year boundary)

    func testGrowingSeason_southern_midSummer_January() {
        // Southern growing: Sep 1 – Apr 30. January is in growing season.
        XCTAssertTrue(Scheduler.isInGrowingSeason(
            date: date(2024, 1, 15),
            startMonth: 9, startDay: 1, endMonth: 4, endDay: 30,
            calendar: calendar
        ))
    }

    func testGrowingSeason_southern_midWinter_July() {
        // July is not in Sep–Apr growing season.
        XCTAssertFalse(Scheduler.isInGrowingSeason(
            date: date(2024, 7, 1),
            startMonth: 9, startDay: 1, endMonth: 4, endDay: 30,
            calendar: calendar
        ))
    }

    func testGrowingSeason_southern_November() {
        // November >= September → in growing season.
        XCTAssertTrue(Scheduler.isInGrowingSeason(
            date: date(2024, 11, 15),
            startMonth: 9, startDay: 1, endMonth: 4, endDay: 30,
            calendar: calendar
        ))
    }

    // MARK: - nextGrowingSeasonStart

    func testNextGrowingSeasonStart_fromDormant_usesNextYear() {
        // Dec 1 2024 is past Mar 1 2024 → park to Mar 1 2025.
        let result = Scheduler.nextGrowingSeasonStart(
            from: date(2024, 12, 1),
            startMonth: 3, startDay: 1,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2025, 3, 1))
    }

    func testNextGrowingSeasonStart_fromJanuary_usesCurrentYear() {
        // Jan 15 2024 < Mar 1 2024 → park to Mar 1 2024.
        let result = Scheduler.nextGrowingSeasonStart(
            from: date(2024, 1, 15),
            startMonth: 3, startDay: 1,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 3, 1))
    }

    func testNextGrowingSeasonStart_onStartDate_returnsSameDay() {
        // Completed exactly on the growing season start → due today.
        let result = Scheduler.nextGrowingSeasonStart(
            from: date(2024, 3, 1),
            startMonth: 3, startDay: 1,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 3, 1))
    }

    // MARK: - nextDue, seasonal mode

    func testSeasonal_completionInGrowingSeason() {
        // Jul 15 (growing) + 14 days = Jul 29
        let result = Scheduler.nextDue(
            completedAt: date(2024, 7, 15),
            intervalDays: 0,  // ignored in seasonal mode
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 7, 29))
    }

    func testSeasonal_completionInDormantSeason() {
        // Dec 1 (dormant) + 28 days = Dec 29
        let result = Scheduler.nextDue(
            completedAt: date(2024, 12, 1),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 12, 29))
    }

    func testSeasonal_completionCrossesBoundary_usesCompletionSeasonInterval() {
        // Oct 25 is in growing season (14-day interval).
        // Oct 25 + 14 = Nov 8 — that result is in dormant season, but we
        // used the COMPLETION date's season (growing), not the result's.
        let result = Scheduler.nextDue(
            completedAt: date(2024, 10, 25),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 8))
    }

    func testSeasonal_nextCompletionUsesNewSeason() {
        // Following the above: completing on Nov 8 (dormant) uses 28-day interval.
        // Nov 8 + 28 = Dec 6
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 8),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 12, 6))
    }

    func testSeasonal_lastDayGrowingSeason_usesGrowingInterval() {
        // Oct 31 is still in growing season → 14-day interval → Nov 14
        let result = Scheduler.nextDue(
            completedAt: date(2024, 10, 31),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 14))
    }

    func testSeasonal_firstDayGrowingSeason_usesGrowingInterval() {
        // Mar 1 is in growing season → 14 days → Mar 15
        let result = Scheduler.nextDue(
            completedAt: date(2024, 3, 1),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: northern,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 3, 15))
    }

    func testSeasonal_dormantIntervalNil_parksToNextGrowingSeason() {
        // Dec 1 (dormant), dormantInterval = nil → park to Mar 1 2025
        let parkConfig = SeasonalConfig(
            growingInterval: 14,
            dormantInterval: nil,
            startMonth: 3, startDay: 1,
            endMonth: 10, endDay: 31
        )
        let result = Scheduler.nextDue(
            completedAt: date(2024, 12, 1),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: parkConfig,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2025, 3, 1))
    }

    func testSeasonal_dormantIntervalNil_earlyDormant_parksToSameYear() {
        // Nov 15 (dormant), growing starts Mar 1.
        // Mar 1 2024 < Nov 15 2024 → park to Mar 1 2025.
        let parkConfig = SeasonalConfig(
            growingInterval: 14,
            dormantInterval: nil,
            startMonth: 3, startDay: 1,
            endMonth: 10, endDay: 31
        )
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 15),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: parkConfig,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2025, 3, 1))
    }

    func testSeasonal_dormantIntervalNil_januaryCompletion_parksToSameYear() {
        // Jan 15 2024 (dormant), growing starts Mar 1.
        // Mar 1 2024 >= Jan 15 2024 → park to Mar 1 2024 (same year).
        let parkConfig = SeasonalConfig(
            growingInterval: 14,
            dormantInterval: nil,
            startMonth: 3, startDay: 1,
            endMonth: 10, endDay: 31
        )
        let result = Scheduler.nextDue(
            completedAt: date(2024, 1, 15),
            intervalDays: 0,
            anchorWeekday: nil,
            seasonal: parkConfig,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 3, 1))
    }

    func testSeasonal_anchorWeekdayIgnoredWhenSeasonalSupplied() {
        // anchorWeekday is set but seasonal config is also supplied.
        // Seasonal mode takes priority; anchor is ignored.
        let result = Scheduler.nextDue(
            completedAt: date(2024, 7, 15),
            intervalDays: 7,
            anchorWeekday: 5,  // Thursday — should be ignored
            seasonal: northern,
            calendar: calendar
        )
        // Expect growing interval (14 days), not the anchored-Thursday path
        XCTAssertEqual(result, date(2024, 7, 29))
    }
}
