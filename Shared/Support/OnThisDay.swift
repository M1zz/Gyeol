import Foundation

/// 지난해 오늘 알림의 날짜 셈 (→ Yeoul/ComebackReminder.swift). 시험(YeoulTests)이 함께 컴파일하도록 Shared 에 둔다.
enum OnThisDay {
    /// 다음에 울릴 시각.
    static func nextFire(after now: Date, minutes: Int, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: minutes / 60, minute: minutes % 60),
                          matchingPolicy: .nextTime)
    }

    /// 그날과 같은 달 · 같은 날, 그 전 해들에 남긴 것 가운데 가장 가까운 해의 것. (몇 년 전, 그 순간)
    static func memory<T>(on day: Date, among items: [T], date: (T) -> Date,
                          calendar: Calendar) -> (years: Int, item: T)? {
        let target = calendar.dateComponents([.year, .month, .day], from: day)
        return items.compactMap { item -> (years: Int, item: T)? in
            let c = calendar.dateComponents([.year, .month, .day], from: date(item))
            guard c.month == target.month, c.day == target.day,
                  let y = c.year, let ty = target.year, y < ty else { return nil }
            return (ty - y, item)
        }.min { $0.years < $1.years }
    }
}
