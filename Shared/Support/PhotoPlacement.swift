import Foundation

/// 고른 사진이 타임라인의 어느 자리로 가는지.
///
/// 사진은 찍은 날짜의 자리로 간다. 그날 적어 둔 순간에 사진이 비어 있으면 거기에 붙고,
/// 없으면 그 날짜에 새 순간이 생긴다. 이미 사진이 있는 순간은 건드리지 않는다.
enum PhotoPlacement {
    struct Photo {
        let takenAt: Date
        let data: Data
    }

    /// 사진을 자리에 넣고, 사진이 들어간 순간을 찍은 차례대로 돌려준다.
    @discardableResult
    static func place(_ photos: [Photo], in timeline: Timeline,
                      calendar: Calendar = AppLocale.calendar) -> [TimelineEvent] {
        // 날짜까지 아는 순간만 그날의 사진을 받는다. "2019년" 으로 적은 순간에 아무 날 사진이 붙으면 안 된다.
        var waiting = timeline.sortedEvents.filter { $0.photoData == nil && $0.precision == .day }
        var placed: [TimelineEvent] = []

        for photo in photos.sorted(by: { $0.takenAt < $1.takenAt }) {
            if let index = waiting.firstIndex(where: { calendar.isDate($0.date, inSameDayAs: photo.takenAt) }) {
                let event = waiting.remove(at: index)
                event.photoData = photo.data
                placed.append(event)
            } else {
                // 글 없이 사진만 있는 순간이라 사진이 카드를 채우는 포스터로 둔다 (무료 디자인이다).
                let event = TimelineEvent(date: photo.takenAt, title: "", style: .poster, photoData: photo.data)
                timeline.add(event)
                placed.append(event)
            }
        }
        return placed
    }
}
