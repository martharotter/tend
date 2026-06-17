import Foundation

// Scheduler owns all next-due-date and skip-detection logic.
// It is a pure computation type — no SwiftData, no side effects.
//
// anchorWeekday uses Calendar.weekday convention: 1=Sunday … 7=Saturday.
// Anchoring is only valid when intervalDays % 7 == 0; otherwise falls back
// to interval mode regardless of the anchorWeekday value.
//
// Seasonal mode is handled separately via SeasonalConfig. When a SeasonalConfig
// is supplied, anchorWeekday is ignored (the caller must nil it out; see markDone).
enum Scheduler {

    // Returns true when the given interval can be anchored to a weekday.
    static func canAnchor(intervalDays: Int) -> Bool {
        intervalDays % 7 == 0
    }

    // Next due date after a task completion.
    //
    // Seasonal mode (seasonal != nil):
    //   ignores intervalDays and anchorWeekday entirely; see SeasonalConfig.
    //
    // Interval mode (anchorWeekday == nil, or interval not divisible by 7):
    //   returns completedAt + intervalDays
    //
    // Anchored mode:
    //   returns start-of-day on the next occurrence of anchorWeekday
    //   on or after (completedAt + intervalDays).
    static func nextDue(
        completedAt: Date,
        intervalDays: Int,
        anchorWeekday: Int?,
        seasonal: SeasonalConfig? = nil,
        calendar: Calendar = .current
    ) -> Date {
        if let s = seasonal {
            return nextDueSeasonal(completedAt: completedAt, config: s, calendar: calendar)
        }

        let baseDate = calendar.date(byAdding: .day, value: intervalDays, to: completedAt)!

        guard let anchor = anchorWeekday, intervalDays % 7 == 0 else {
            return baseDate
        }

        let baseDay = calendar.startOfDay(for: baseDate)
        return nextWeekday(anchor, onOrAfter: baseDay, calendar: calendar)
    }

    // Returns a SkippedCycle when an anchored task is overdue (nextDue is in
    // the past). Returns nil if not overdue, if using interval mode, or if
    // the interval isn't a multiple of 7.
    //
    // At most one skip is recorded per missed cycle — callers are responsible
    // for storing the resulting CareEvent only once.
    static func skippedCycle(
        scheduledNextDue: Date,
        intervalDays: Int,
        anchorWeekday: Int,
        asOf now: Date,
        calendar: Calendar = .current
    ) -> SkippedCycle? {
        guard intervalDays % 7 == 0 else { return nil }

        let startOfToday = calendar.startOfDay(for: now)
        guard scheduledNextDue < startOfToday else { return nil }

        // Push to the first anchor day starting from tomorrow so that a task
        // overdue on its own anchor day doesn't re-land on today.
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday)!
        let newDue = nextWeekday(anchorWeekday, onOrAfter: startOfTomorrow, calendar: calendar)
        return SkippedCycle(missedDate: scheduledNextDue, newNextDue: newDue)
    }

    // Next occurrence of a weekday on or after `from` (defaults to today).
    // Used by bulk reschedule to compute the target date.
    static func nextOccurrence(
        of weekday: Int,
        from date: Date = Date(),
        calendar: Calendar = .current
    ) -> Date {
        let startOfDay = calendar.startOfDay(for: date)
        return nextWeekday(weekday, onOrAfter: startOfDay, calendar: calendar)
    }

    // MARK: - Seasonal helpers (also used by plant detail UI)

    // Returns true when `date` falls within the growing season defined by the
    // given month/day boundaries (year is ignored). Handles seasons that wrap
    // across the calendar year (e.g. Southern hemisphere Sep–Apr).
    //
    // Comparison uses month*100+day as a proxy value, which is accurate for
    // all real-world month/day combinations excluding Feb 29 edge cases.
    static func isInGrowingSeason(
        date: Date,
        startMonth: Int, startDay: Int,
        endMonth: Int, endDay: Int,
        calendar: Calendar = .current
    ) -> Bool {
        let m = calendar.component(.month, from: date)
        let d = calendar.component(.day, from: date)
        let dateVal  = m * 100 + d
        let startVal = startMonth * 100 + startDay
        let endVal   = endMonth * 100 + endDay

        if startVal <= endVal {
            // Season contained within one calendar year (e.g. Mar–Oct)
            return dateVal >= startVal && dateVal <= endVal
        } else {
            // Season wraps the year boundary (e.g. Sep–Apr)
            return dateVal >= startVal || dateVal <= endVal
        }
    }

    // The next calendar date on which the growing season begins, on or after
    // `date`. Used to park a task when the active season's interval is nil.
    static func nextGrowingSeasonStart(
        from date: Date,
        startMonth: Int, startDay: Int,
        calendar: Calendar = .current
    ) -> Date {
        let base = calendar.startOfDay(for: date)
        let year = calendar.component(.year, from: base)

        let thisYear = calendar.date(from: DateComponents(year: year, month: startMonth, day: startDay))!
        if thisYear >= base { return thisYear }
        return calendar.date(from: DateComponents(year: year + 1, month: startMonth, day: startDay))!
    }

    // MARK: - Private helpers

    private static func nextDueSeasonal(
        completedAt: Date,
        config: SeasonalConfig,
        calendar: Calendar
    ) -> Date {
        let inGrowing = isInGrowingSeason(
            date: completedAt,
            startMonth: config.startMonth, startDay: config.startDay,
            endMonth: config.endMonth, endDay: config.endDay,
            calendar: calendar
        )
        let interval = inGrowing ? config.growingInterval : config.dormantInterval

        if let days = interval {
            return calendar.date(byAdding: .day, value: days, to: completedAt)!
        }
        // Active season has no interval — park until the next growing season.
        return nextGrowingSeasonStart(
            from: completedAt,
            startMonth: config.startMonth, startDay: config.startDay,
            calendar: calendar
        )
    }

    private static func nextWeekday(_ weekday: Int, onOrAfter date: Date, calendar: Calendar) -> Date {
        let current = calendar.component(.weekday, from: date)
        let daysAhead = (weekday - current + 7) % 7
        if daysAhead == 0 { return date }
        return calendar.date(byAdding: .day, value: daysAhead, to: date)!
    }
}

// MARK: - Supporting types

struct SkippedCycle {
    let missedDate: Date
    let newNextDue: Date
}

// Configuration for seasonal feeding mode.
// All season boundary values are month+day (year-agnostic).
// nil intervals mean "do not feed in that season".
struct SeasonalConfig {
    let growingInterval: Int?  // days; nil = skip growing season
    let dormantInterval: Int?  // days; nil = skip dormant season
    let startMonth: Int
    let startDay: Int
    let endMonth: Int
    let endDay: Int
}
