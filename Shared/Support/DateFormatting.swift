import Foundation

/// 날짜를 어디까지 아는가. 오래된 일은 연도나 달까지만 기억날 때가 많다.
/// 날짜 자체는 그 기간의 첫날로 적어 둔다 — 줄 세우기와 간격은 그대로 되고, 보이는 글만 아는 데까지 쓴다.
/// ⚠️ rawValue 는 저장 · 동기화되는 값이다. 바꾸지 않는다.
enum DatePrecision: String, CaseIterable, Identifiable {
    case day, month, year

    var id: String { rawValue }

    /// 저장할 날짜. 모르는 자리는 첫날로 맞춘다. 정오로 두어 시간대가 조금 달라져도 해가 바뀌지 않는다.
    func anchor(_ date: Date, calendar: Calendar = AppLocale.calendar) -> Date {
        guard self != .day else { return date }
        let start = calendar.dateInterval(of: self == .month ? .month : .year, for: date)?.start ?? date
        return calendar.date(bySettingHour: 12, minute: 0, second: 0, of: start) ?? start
    }

    /// 둘 가운데 덜 아는 쪽.
    static func coarser(_ a: DatePrecision, _ b: DatePrecision) -> DatePrecision {
        let order = allCases
        return order.firstIndex(of: a)! > order.firstIndex(of: b)! ? a : b
    }
}

extension Date {
    var yearLabel: String {
        String(AppLocale.calendar.component(.year, from: self))
    }

    /// "3월 5일" — the date printed on each node of the vertical timeline.
    var nodeDateLabel: String {
        let c = AppLocale.calendar.dateComponents([.month, .day], from: self)
        return String(localized: "\(c.month ?? 0)월 \(c.day ?? 0)일", locale: AppLocale.locale)
    }

    /// "3월 5일" · "3월" · "2019" — as much of the date as is known, without the year unless that is all there is.
    func nodeLabel(_ precision: DatePrecision) -> String {
        switch precision {
        case .day: nodeDateLabel
        case .month: formatted(Date.FormatStyle(locale: AppLocale.locale, calendar: AppLocale.calendar).month(.wide))
        case .year: yearLabel
        }
    }

    /// 해까지 적은 날짜를 아는 데까지만 (목록 · 내보내기 · Siri).
    func label(_ precision: DatePrecision, _ style: Date.FormatStyle.DateStyle) -> String {
        switch precision {
        case .day: formatted(AppLocale.dateStyle(style))
        case .month: formatted(Date.FormatStyle(locale: AppLocale.locale, calendar: AppLocale.calendar)
            .year().month(style == .long ? .wide : .abbreviated))
        case .year: yearLabel
        }
    }

    /// "5" — the oversized numeral the editorial card leads with.
    var dayNumber: String { String(AppLocale.calendar.component(.day, from: self)) }

    /// "3월" · "Mar" · "3月" — the month beside the oversized numeral, in the reader's language.
    var monthLabel: String { formatted(Date.FormatStyle(locale: AppLocale.locale, calendar: AppLocale.calendar).month(.abbreviated)) }

    /// "2019.03.05" — stamped on the film card like a date-back print.
    func stampLabel(_ precision: DatePrecision = .day) -> String {
        let c = AppLocale.calendar.dateComponents([.year, .month, .day], from: self)
        let parts = [String(format: "%04d", c.year ?? 0), String(format: "%02d", c.month ?? 0), String(format: "%02d", c.day ?? 0)]
        return parts.prefix(precision == .day ? 3 : precision == .month ? 2 : 1).joined(separator: ".")
    }
}

/// Spells out how much time actually passed between two events, so the gap on the
/// track is readable as a number and not only as a distance.
enum DurationLabel {
    /// 아는 데까지만 센 사이. 연도만 아는 날이 끼면 해로만, 달까지면 달까지만 센다.
    /// 같은 해 · 같은 달이라 말할 것이 없으면 nil.
    static func between(_ earlier: Date, _ later: Date, precision: DatePrecision) -> String? {
        guard precision != .day else { return between(earlier, later) }
        let from = precision.anchor(earlier), to = precision.anchor(later)
        return from == to ? nil : between(from, to)
    }

    static func between(_ earlier: Date, _ later: Date) -> String {
        let c = AppLocale.calendar.dateComponents([.year, .month, .day], from: earlier, to: later)
        let years = c.year ?? 0
        let months = c.month ?? 0
        let days = c.day ?? 0

        if years > 0 { return months > 0 ? String(localized: "\(years)년 \(months)개월", locale: AppLocale.locale) : String(localized: "\(years)년", locale: AppLocale.locale) }
        if months > 0 { return days > 0 ? String(localized: "\(months)개월 \(days)일", locale: AppLocale.locale) : String(localized: "\(months)개월", locale: AppLocale.locale) }
        if days > 0 { return String(localized: "\(days)일", locale: AppLocale.locale) }
        return String(localized: "같은 날")
    }

    /// 낱말은 앱이 쓰는 언어로 (기기 지역과 앱 언어가 다를 수 있다).
    private static var wordLocale: Locale {
        AppLocale.isArabic ? AppLocale.locale : Locale(identifier: Bundle.main.preferredLocalizations.first ?? "en")
    }

    /// "128일" · "오늘" — 날로만 센 사이 (홈 화면 위젯). 낱말은 시스템이 그 언어로 쓴다.
    static func days(from earlier: Date, to later: Date) -> String {
        let calendar = AppLocale.calendar
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: earlier),
                                           to: calendar.startOfDay(for: later)).day ?? 0
        guard days > 0 else {
            let formatter = RelativeDateTimeFormatter()
            (formatter.locale, formatter.dateTimeStyle, formatter.formattingContext) = (wordLocale, .named, .beginningOfSentence)
            return formatter.localizedString(from: DateComponents(day: 0))
        }
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.calendar?.locale = wordLocale
        formatter.allowedUnits = .day
        formatter.unitsStyle = .full
        return formatter.string(from: DateComponents(day: days)) ?? "\(days)"
    }
}
