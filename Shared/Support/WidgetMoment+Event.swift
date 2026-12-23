import Foundation

extension WidgetMoment {
    /// 모든 타임라인의 순간 가운데 오늘까지의 가장 최근 것. 앞날로 적어 둔 순간은 뺀다.
    /// 위젯은 지난 날수를 세므로 날짜까지 아는 순간만 본다.
    static func latest(in events: [TimelineEvent], asOf now: Date = .now) -> TimelineEvent? {
        events.filter { $0.date <= now && $0.precision == .day && !$0.title.isEmpty }.max { $0.date < $1.date }
    }

    init(_ event: TimelineEvent) {
        self.init(title: event.title, date: event.date, timeline: event.timeline?.name ?? "",
                  colorHex: event.timeline?.colorHex ?? TimelinePalette.hexes[0])
    }
}
