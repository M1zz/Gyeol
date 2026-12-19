import XCTest

/// 지난해 오늘 알림 — 같은 달 · 같은 날, 그 전 해들 가운데 가장 가까운 해의 순간을 고른다.
final class ComebackReminderTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }
    private func day(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func testPicksTheNearestPastYearOnTheSameDay() {
        let moments = [("첫 출근", day(2024, 12, 18)), ("눈 온 날", day(2025, 12, 18)),
                       ("하루 차이", day(2025, 12, 19)), ("올해", day(2026, 12, 18, 8))]
        let found = OnThisDay.memory(on: day(2026, 12, 18, 9), among: moments, date: \.1, calendar: calendar)
        XCTAssertEqual(found?.years, 1)
        XCTAssertEqual(found?.item.0, "눈 온 날")
        XCTAssertNil(OnThisDay.memory(on: day(2026, 12, 20), among: moments, date: \.1, calendar: calendar))
    }

    func testNextFireIsTodayOrTomorrow() {
        XCTAssertEqual(OnThisDay.nextFire(after: day(2026, 12, 18, 8), minutes: 9 * 60, calendar: calendar),
                       day(2026, 12, 18, 9))
        XCTAssertEqual(OnThisDay.nextFire(after: day(2026, 12, 18, 10), minutes: 9 * 60, calendar: calendar),
                       day(2026, 12, 19, 9))
    }
}
