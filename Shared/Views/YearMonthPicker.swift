import SwiftUI

/// 연도만, 또는 연도와 달만 고른다 (→ DatePrecision). 달 · 연도의 차례는 두 줄이라 언어마다 다르지 않아도 된다.
struct YearMonthPicker: View {
    @Binding var date: Date
    let showsMonth: Bool

    private var calendar: Calendar { AppLocale.calendar }

    /// 150년 전부터 50년 뒤까지. 그 밖의 해로 적힌 순간이면 그 해도 넣는다.
    private var years: [Int] {
        let now = calendar.component(.year, from: .now)
        return Set(now - 150...now + 50).union([year.wrappedValue]).sorted(by: >)
    }

    private var year: Binding<Int> { component(.year) }
    private var month: Binding<Int> { component(.month) }

    var body: some View {
        Picker("연도", selection: year) {
            ForEach(years, id: \.self) { Text(verbatim: String($0)).tag($0) }
        }
        if showsMonth {
            Picker("월", selection: month) {
                ForEach(Array(calendar.standaloneMonthSymbols.enumerated()), id: \.offset) { index, name in
                    Text(verbatim: name).tag(index + 1)
                }
            }
        }
    }

    private func component(_ unit: Calendar.Component) -> Binding<Int> {
        Binding {
            calendar.component(unit, from: date)
        } set: { value in
            // 1월 31일에서 2월로 옮겨도 3월로 넘어가지 않게 첫날에서 바꾼다.
            var parts = calendar.dateComponents([.era, .year, .month], from: date)
            parts.setValue(value, for: unit)
            (parts.day, parts.hour) = (1, 12)
            if let moved = calendar.date(from: parts) { date = moved }
        }
    }
}
