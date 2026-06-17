import XCTest
@testable import Tend

// All tests use a fixed Gregorian/UTC calendar so date math is deterministic.
//
// Reference dates (November 2024, all UTC midnight):
//   Nov  9 Sat(7)   Nov 11 Mon(2)   Nov 12 Tue(3)   Nov 13 Wed(4)
//   Nov 14 Thu(5)   Nov 15 Fri(6)   Nov 18 Mon(2)   Nov 21 Thu(5)
//   Nov 22 Fri(6)   Nov 24 Sun(1)   Nov 28 Thu(5)   Nov 29 Fri(6)
//   Dec  5 Thu(5)
final class SchedulerTests: XCTestCase {

    let calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        return cal
    }()

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }

    // MARK: - canAnchor

    func testCanAnchor_multiples() {
        XCTAssertTrue(Scheduler.canAnchor(intervalDays: 7))
        XCTAssertTrue(Scheduler.canAnchor(intervalDays: 14))
        XCTAssertTrue(Scheduler.canAnchor(intervalDays: 21))
        XCTAssertTrue(Scheduler.canAnchor(intervalDays: 28))
    }

    func testCanAnchor_nonMultiples() {
        XCTAssertFalse(Scheduler.canAnchor(intervalDays: 1))
        XCTAssertFalse(Scheduler.canAnchor(intervalDays: 5))
        XCTAssertFalse(Scheduler.canAnchor(intervalDays: 10))
        XCTAssertFalse(Scheduler.canAnchor(intervalDays: 30))
    }

    // MARK: - nextDue, interval mode

    func testInterval_noAnchor() {
        // Mon Nov 11 + 7 = Mon Nov 18
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 11),
            intervalDays: 7,
            anchorWeekday: nil,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 18))
    }

    func testInterval_nonMultipleIgnoresAnchor() {
        // interval=5 is not divisible by 7 → anchor ignored
        // Mon Nov 11 + 5 = Sat Nov 16
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 11),
            intervalDays: 5,
            anchorWeekday: 5,   // Thu anchor is irrelevant here
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 16))
    }

    // MARK: - nextDue, anchored mode

    func testAnchored_completingOnAnchorDay() {
        // interval=7, anchor=Thu(5), completed=Thu Nov 14
        // base = Nov 14 + 7 = Thu Nov 21  → Nov 21 IS Thursday → nextDue = Nov 21
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 14),
            intervalDays: 7,
            anchorWeekday: 5,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 21))
    }

    func testAnchored_completingLate_anchorHolds() {
        // interval=7, anchor=Thu(5), completed=Fri Nov 15
        // base = Nov 15 + 7 = Fri Nov 22  → next Thu ≥ Nov 22 = Thu Nov 28
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 15),
            intervalDays: 7,
            anchorWeekday: 5,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 28))
    }

    func testAnchored_completingEarly() {
        // interval=7, anchor=Thu(5), completed=Mon Nov 11
        // base = Nov 11 + 7 = Mon Nov 18  → next Thu ≥ Nov 18 = Thu Nov 21
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 11),
            intervalDays: 7,
            anchorWeekday: 5,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 21))
    }

    func testAnchored_biweekly_completingOnAnchorDay() {
        // interval=14, anchor=Thu(5), completed=Thu Nov 14
        // base = Nov 14 + 14 = Thu Nov 28  → Nov 28 IS Thursday → nextDue = Nov 28
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 14),
            intervalDays: 14,
            anchorWeekday: 5,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 28))
    }

    func testAnchored_biweekly_completingLate() {
        // interval=14, anchor=Thu(5), completed=Fri Nov 15
        // base = Nov 15 + 14 = Fri Nov 29  → next Thu ≥ Nov 29 = Thu Dec 5
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 15),
            intervalDays: 14,
            anchorWeekday: 5,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 12, 5))
    }

    func testAnchored_sundayAnchor() {
        // interval=7, anchor=Sun(1), completed=Mon Nov 11
        // base = Nov 11 + 7 = Mon Nov 18  → next Sun ≥ Nov 18 = Sun Nov 24
        let result = Scheduler.nextDue(
            completedAt: date(2024, 11, 11),
            intervalDays: 7,
            anchorWeekday: 1,
            calendar: calendar
        )
        XCTAssertEqual(result, date(2024, 11, 24))
    }

    // MARK: - skippedCycle

    func testSkippedCycle_notOverdue_returnsNil() {
        // scheduledNextDue is in the future → no skip
        let result = Scheduler.skippedCycle(
            scheduledNextDue: date(2024, 11, 21),
            intervalDays: 7,
            anchorWeekday: 5,
            asOf: date(2024, 11, 14),
            calendar: calendar
        )
        XCTAssertNil(result)
    }

    func testSkippedCycle_dueToday_returnsNil() {
        // Due today is not overdue yet
        let today = date(2024, 11, 21)
        let result = Scheduler.skippedCycle(
            scheduledNextDue: today,
            intervalDays: 7,
            anchorWeekday: 5,
            asOf: today,
            calendar: calendar
        )
        XCTAssertNil(result)
    }

    func testSkippedCycle_overdue_returnsSkip() {
        // Due Thu Nov 14, checking Mon Nov 18 → skip recorded, newNextDue = Thu Nov 21
        let result = Scheduler.skippedCycle(
            scheduledNextDue: date(2024, 11, 14),
            intervalDays: 7,
            anchorWeekday: 5,
            asOf: date(2024, 11, 18),
            calendar: calendar
        )
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.missedDate, date(2024, 11, 14))
        XCTAssertEqual(result?.newNextDue, date(2024, 11, 21))
    }

    func testSkippedCycle_overdueOnAnchorDay_schedulesToNextWeek() {
        // Due Thu Nov 14, checking Thu Nov 21 (the anchor day).
        // newNextDue must be Thu Nov 28, not today, so it doesn't re-land on
        // a day that's already in progress.
        let result = Scheduler.skippedCycle(
            scheduledNextDue: date(2024, 11, 14),
            intervalDays: 7,
            anchorWeekday: 5,
            asOf: date(2024, 11, 21),
            calendar: calendar
        )
        XCTAssertNotNil(result)
        XCTAssertEqual(result?.newNextDue, date(2024, 11, 28))
    }

    func testSkippedCycle_nonMultipleInterval_returnsNil() {
        // interval=5 → not anchorable → no skip even when overdue
        let result = Scheduler.skippedCycle(
            scheduledNextDue: date(2024, 11, 9),   // Sat Nov 9, well in the past
            intervalDays: 5,
            anchorWeekday: 5,
            asOf: date(2024, 11, 14),
            calendar: calendar
        )
        XCTAssertNil(result)
    }
}
