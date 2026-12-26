import AppIntents
import CoreTransferable
import SwiftData
import Foundation

// 단축어 · Siri 로 "지금 이 순간"을 타임라인에 남긴다. 앱을 열지 않고 기록하는 것이 이 앱의 핵심 동작이다.
// 저장소는 앱 화면과 같은 AppContainer.shared — 열려 있는 화면에도 곧바로 나타나고 iCloud 로 이어진다.

/// 단축어에서 고를 수 있는 타임라인. 태그 타임라인은 순간을 직접 담지 않으므로 고를 수 없다.
struct TimelineEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "타임라인"
    static let defaultQuery = TimelineEntityQuery()

    /// SwiftData 의 PersistentIdentifier 를 JSON 으로 옮긴 문자열 — 실행이 바뀌어도 같은 타임라인을 가리킨다.
    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    init(_ timeline: Timeline) {
        id = TimelineEntity.encode(timeline.persistentModelID)
        name = timeline.name
    }

    static func encode(_ identifier: PersistentIdentifier) -> String {
        (try? JSONEncoder().encode(identifier)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }
}

/// 단축어에서 글로 넘기면 타임라인 이름이 간다.
extension TimelineEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.name)
    }
}

struct TimelineEntityQuery: EntityStringQuery {
    @MainActor
    func entities(for identifiers: [String]) async throws -> [TimelineEntity] {
        let wanted = Set(identifiers)
        return try Self.ownTimelines().map(TimelineEntity.init).filter { wanted.contains($0.id) }
    }

    /// "여울에 육아 일기 기록하기" — 이름 일부로도 찾는다
    @MainActor
    func entities(matching string: String) async throws -> [TimelineEntity] {
        let needle = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return try Self.ownTimelines()
            .filter { $0.name.localizedCaseInsensitiveContains(needle) || needle.localizedCaseInsensitiveContains($0.name) }
            .map(TimelineEntity.init)
    }

    @MainActor
    func suggestedEntities() async throws -> [TimelineEntity] {
        try Self.ownTimelines().map(TimelineEntity.init)
    }

    @MainActor
    static func ownTimelines() throws -> [Timeline] {
        let all = try AppContainer.shared.mainContext.fetch(
            FetchDescriptor<Timeline>(sortBy: [SortDescriptor(\.createdAt)])
        )
        return all.filter { !$0.isTagTimeline }
    }
}

struct AddEventIntent: AppIntent, ForegroundContinuableIntent {
    static let title: LocalizedStringResource = "순간 기록하기"
    static let description = IntentDescription("고른 타임라인에 순간을 남겨요. 날짜를 정하지 않으면 지금 시각으로 기록해요.")

    @Parameter(title: "타임라인", description: "순간을 남길 타임라인")
    var timeline: TimelineEntity

    @Parameter(title: "제목", description: "남길 순간의 제목", requestValueDialog: "어떤 일이 있었나요?")
    var eventTitle: String

    @Parameter(title: "날짜", description: "순간이 있었던 날짜. 비워 두면 지금 시각으로 기록해요.")
    var date: Date?

    static var parameterSummary: some ParameterSummary {
        Summary("\(\.$timeline)에 \(\.$eventTitle) 기록하기") {
            \.$date
        }
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<EventEntity> & ProvidesDialog {
        // Siri · 단축어로 남기기는 Pro 다. 막힌 분은 앱을 열어 그 자리에서 Pro 를 보여 준다.
        guard ProEntitlement.tier >= PlanFeature.siri.tier else {
            throw needsToContinueInForegroundError("Siri와 단축어로 기록하기는 여울 Pro에서 열려요. 앱에서 확인해 주세요.") {
                YeoulRouter.shared.paywall = .siri
            }
        }
        let title = eventTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            throw $eventTitle.needsValueError("어떤 일이 있었나요?")
        }
        guard let target = try TimelineEntityQuery.ownTimelines().first(where: {
            TimelineEntity.encode($0.persistentModelID) == timeline.id
        }) else {
            throw AddEventError.timelineMissing
        }

        let event = TimelineEvent(date: date ?? .now, title: title)
        target.add(event)
        try AppContainer.shared.mainContext.save()
        AppActivity.eventSaved(true)

        // 남긴 순간을 돌려준다 — 다음 동작(메시지 · 메모 · 캘린더)이 글 · 날짜로 받는다
        return .result(value: EventEntity(event), dialog: "‘\(target.name)’에 ‘\(title)’을(를) 남겼어요.")
    }
}

enum AddEventError: Error, CustomLocalizedStringResourceConvertible {
    case timelineMissing

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .timelineMissing: "그 타임라인을 찾지 못했어요. 지워졌거나 아직 이 기기로 넘어오지 않았을 수 있어요."
        }
    }
}

struct YeoulShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddEventIntent(),
            phrases: [
                "\(.applicationName)에 지금 이 순간 기록해 줘",
                "\(.applicationName)에 기록하기",
                "\(.applicationName)에 순간 남기기",
                "\(.applicationName)에 \(\.$timeline) 기록하기",
            ],
            shortTitle: "순간 기록하기",
            systemImageName: "calendar.badge.plus"
        )
        AppShortcut(
            intent: OnThisDayIntent(),
            phrases: [
                "\(.applicationName)에서 이맘때 기록 보여 줘",
                "\(.applicationName) 이맘때",
                "\(.applicationName)에서 작년 이맘때 보여줘",
            ],
            shortTitle: "이맘때 기록",
            systemImageName: "clock.arrow.circlepath"
        )
        AppShortcut(
            intent: LatestEventIntent(),
            phrases: [
                "\(.applicationName)에 마지막으로 남긴 순간 알려 줘",
                "\(.applicationName)에서 \(\.$timeline) 마지막 순간",
                "\(.applicationName)에서 \(\.$timeline) 마지막으로 남긴 거",
                "\(.applicationName) 마지막 순간",
            ],
            shortTitle: "마지막 순간",
            systemImageName: "clock.badge.checkmark"
        )
    }
}
