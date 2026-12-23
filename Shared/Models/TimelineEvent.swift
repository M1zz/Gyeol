import Foundation
import SwiftData

@Model
final class TimelineEvent {
    // CloudKit requires a default on every non-optional attribute.
    var date: Date = Date.now
    var title: String = ""
    var note: String = ""

    /// Free-form labels. Tapping one anywhere in the app rebuilds a timeline out of every
    /// milestone that shares it.
    var tags: [String] = []

    /// Raw value of `CardStyle`. Stored as a string so an unknown value from a future
    /// version degrades to the default instead of failing to load.
    var styleID: String = CardStyle.classic.rawValue

    /// Raw value of `DatePrecision`: how much of `date` is actually known.
    /// ⚠️ iCloud 에 새 칸(CD_precisionID)이 생긴다 — 내보내기 전에 CloudKit 스키마를 Production 으로 올린다.
    var precisionID: String = DatePrecision.day.rawValue

    /// Stored outside the SQLite file so large photos don't bloat the store.
    @Attribute(.externalStorage)
    var photoData: Data?

    var timeline: Timeline?

    init(
        date: Date,
        title: String,
        note: String = "",
        tags: [String] = [],
        style: CardStyle = .classic,
        photoData: Data? = nil,
        precision: DatePrecision = .day
    ) {
        self.date = precision.anchor(date)
        self.precisionID = precision.rawValue
        self.title = title
        self.note = note
        self.tags = tags
        self.styleID = style.rawValue
        self.photoData = photoData
    }

    func hasTag(_ tag: String) -> Bool {
        tags.contains { Tag.matches($0, tag) }
    }
}

// Declared outside the class so the @Model macro leaves it alone.
extension TimelineEvent {
    var precision: DatePrecision { DatePrecision(rawValue: precisionID) ?? .day }

    /// 날짜와 어디까지 아는지는 늘 함께 바꾼다.
    func setDate(_ date: Date, precision: DatePrecision) {
        self.date = precision.anchor(date)
        precisionID = precision.rawValue
    }

    var style: CardStyle {
        get { CardStyle(rawValue: styleID) ?? .classic }
        set { styleID = newValue.rawValue }
    }
}
