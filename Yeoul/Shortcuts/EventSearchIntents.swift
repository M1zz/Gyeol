import AppIntents
import CoreSpotlight
import CoreTransferable
import SwiftData
import Foundation

// 지난 기록을 Siri · Spotlight 가 찾게 한다.
//  - Spotlight: 순간마다 제목 · 메모 · 태그 · 날짜를 싣는다(iOS 18+). 누르면 그 타임라인이 열린다.
//  - "여울 이맘때": 지난해들의 오늘 앞뒤 사흘에 남긴 일을 알려 준다.
//  - "여울에서 ○○ 마지막 순간": 그 타임라인에 가장 최근 남긴 순간과 지난 시간을 알려 준다.
//  지난 기록은 사적인 글이라 읽는 동작은 기기 잠금을 풀어야 돈다.
//  Apple Intelligence 의 journal 스키마는 '어느 타임라인에' 가 없는 한 줄 일기 모델이고 Siri 로 남기기는 Pro 라
//  여울의 순간(타임라인에 속함)과 맞지 않아 쓰지 않는다.
// 저장소는 AddEventIntent 와 같은 AppContainer.shared.

struct EventEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "기록"
    static let defaultQuery = EventEntityQuery()

    let id: String
    let tags: [String]
    /// 아는 데까지만 적은 날짜 ("2019" · "2019년 3월").
    let dateText: String
    @Property(title: "제목")
    var title: String
    @Property(title: "내용")
    var note: String
    @Property(title: "날짜")
    var date: Date
    @Property(title: "타임라인")
    var timelineName: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(dateText) · \(timelineName)"
        )
    }

    init(_ event: TimelineEvent) {
        id = TimelineEntity.encode(event.persistentModelID)
        tags = event.tags
        dateText = event.date.label(event.precision, .abbreviated)
        title = event.title
        note = event.note
        date = event.date
        timelineName = event.timeline?.name ?? ""
    }
}

/// 단축어에서 글을 받는 동작으로 넘기면 "제목 · 날짜 · 타임라인" 과 메모가 간다
extension EventEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation { entity in
            let head = [entity.title, entity.dateText, entity.timelineName]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
            return entity.note.isEmpty ? head : head + "\n" + entity.note
        }
    }
}

@available(iOS 18.0, macOS 15.0, *)
extension EventEntity: IndexedEntity {
    var attributeSet: CSSearchableItemAttributeSet {
        let set = defaultAttributeSet
        set.textContent = note
        set.keywords = tags + [timelineName]
        set.contentCreationDate = date
        return set
    }
}

struct EventEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [EventEntity] {
        let wanted = Set(identifiers)
        return try Self.allEvents().map(EventEntity.init).filter { wanted.contains($0.id) }
    }

    @MainActor
    func entities(matching string: String) async throws -> [EventEntity] {
        try Self.allEvents()
            .filter { $0.title.localizedCaseInsensitiveContains(string) || $0.note.localizedCaseInsensitiveContains(string) }
            .map(EventEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [EventEntity] {
        try Self.allEvents().prefix(20).map(EventEntity.init)
    }

    /// 최근 것부터. 태그 타임라인은 순간을 담지 않으므로 순간만 읽으면 겹치지 않는다.
    @MainActor
    static func allEvents() throws -> [TimelineEvent] {
        try AppContainer.shared.mainContext.fetch(
            FetchDescriptor<TimelineEvent>(sortBy: [SortDescriptor(\.date, order: .reverse)])
        )
    }

    /// Spotlight 에 싣는 기록을 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    @MainActor
    static func reindex() async {
        guard #available(iOS 18.0, macOS 15.0, *) else { return }
        let entities = ((try? allEvents()) ?? []).filter { !$0.title.isEmpty }.map(EventEntity.init)
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: EventEntity.self)
        try? await index.indexAppEntities(entities)
    }
}

/// 지난해들의 오늘 앞뒤 사흘에 남긴 일.
struct OnThisDayIntent: AppIntent {
    static let title: LocalizedStringResource = "이맘때 기록"
    static let description = IntentDescription("지난해 이맘때 남긴 기록을 찾아 알려 줘요.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<[EventEntity]> & ProvidesDialog {
        let calendar = AppLocale.calendar
        let today = calendar.startOfDay(for: .now)
        let thisYear = calendar.component(.year, from: today)
        let found = try EventEntityQuery.allEvents().filter { event in
            let year = calendar.component(.year, from: event.date)
            guard event.precision == .day, year < thisYear,
                  let sameDay = calendar.date(byAdding: .year, value: thisYear - year, to: calendar.startOfDay(for: event.date)),
                  let days = calendar.dateComponents([.day], from: today, to: sameDay).day else { return false }
            return abs(days) <= 3
        }
        guard let latest = found.first else {
            return .result(value: [], dialog: "지난해 이맘때 남긴 기록이 없어요.")
        }
        let yearsAgo = thisYear - calendar.component(.year, from: latest.date)
        return .result(
            value: found.map(EventEntity.init),
            dialog: "\(yearsAgo)년 전 이맘때, ‘\(latest.title)’을(를) 남겼어요."
        )
    }
}

/// 그 타임라인에 가장 최근 남긴 순간. "마지막으로 ~한 게 언제였지?" 에 답한다.
struct LatestEventIntent: AppIntent {
    static let title: LocalizedStringResource = "마지막 순간"
    static let description = IntentDescription("고른 타임라인에 가장 최근 남긴 순간과 그로부터 지난 시간을 알려 줘요.")
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: "타임라인", description: "마지막 순간을 볼 타임라인",
               requestValueDialog: "어느 타임라인인가요?")
    var timeline: TimelineEntity

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$timeline)의 마지막 순간")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<EventEntity?> & ProvidesDialog {
        guard let target = try TimelineEntityQuery.ownTimelines().first(where: {
            TimelineEntity.encode($0.persistentModelID) == timeline.id
        }) else {
            throw AddEventError.timelineMissing
        }
        guard let latest = target.latestEvent() else {
            return .result(value: nil, dialog: "‘\(target.name)’에는 아직 남긴 순간이 없어요.")
        }
        // 연도나 달까지만 아는 순간은 며칠 전인지 셀 수 없다 — 아는 날짜만 말한다.
        guard latest.precision == .day else {
            return .result(value: EventEntity(latest),
                           dialog: "‘\(target.name)’의 마지막 순간: ‘\(latest.title)’, \(latest.date.label(latest.precision, .long))")
        }
        let calendar = AppLocale.calendar
        let dialog: IntentDialog = calendar.isDateInToday(latest.date)
            ? "‘\(target.name)’의 마지막 순간은 오늘 남긴 ‘\(latest.title)’이에요."
            : "‘\(target.name)’의 마지막 순간은 ‘\(latest.title)’, \(DurationLabel.between(latest.date, .now)) 전이에요."
        return .result(value: EventEntity(latest), dialog: dialog)
    }
}

/// 기록이 든 타임라인을 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenEventIntent: OpenIntent {
    static let title: LocalizedStringResource = "기록 열기"
    static let description = IntentDescription("고른 기록이 든 타임라인을 열어요.")

    @Parameter(title: "기록", description: "열어 볼 기록")
    var target: EventEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        let event = try EventEntityQuery.allEvents().first { TimelineEntity.encode($0.persistentModelID) == target.id }
        YeoulRouter.shared.timelineID = event?.timeline?.persistentModelID
        return .result()
    }
}
