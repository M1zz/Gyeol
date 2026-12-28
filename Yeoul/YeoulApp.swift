import SwiftUI
import SwiftData
import TipKit
import LeeoKit
import UserNotifications

@main
struct YeoulApp: App {
    @Environment(\.scenePhase) private var scenePhase
    init() {
        // LeeoKit 계약을 켜는 한 줄 (→ YeoulSpec.swift). 실행 횟수 기록 · 익명 사용 통계 ·
        // 크래시 진단 · 원격 킬스위치(YeoulFlags.swift) 갱신 · DEBUG 프리플라이트.
        // 통계·진단·플래그는 FeedbackHub(CloudKit)를 쓴다 —
        // 그 iCloud 컨테이너 권한은 Config/iOS.entitlements 에 있다 (없으면 CKContainer 에서 죽는다).
        LeeoKit.bootstrap(YeoulSpec.self, flags: YeoulFlag.self)

        // 순간을 새로 남긴 순간이 이 앱에서 "잘 쓰고 있다"는 신호다.
        // 만족도 질문(.leeoSatisfactionCheck)은 이 횟수를 보고 뜬다.
        AppActivity.eventSaved = { isNew in
            guard isNew else { return }
            _ = LeeoEngagement.shared.registerSignificantEvent()
            // 허브 품질 탭의 '핵심 기능' 칸 (docs/usage-spec.json 의 coreAction)
            LeeoAnalyticsCenter.track(.custom(name: "moment_saved", parameters: [:]))
        }

        #if DEBUG
        // 스토어 스크린샷: 언어별 예시 기록을 넣고, 팁은 감춘다 (Shared/Support/ScreenshotDemo.swift)
        if ScreenshotDemo.isActive {
            ScreenshotDemo.seedIfRequested(into: AppContainer.shared)
            Tips.hideAllTipsForTesting()
        }
        #endif

        // 타임라인 화면의 사용 팁 (Shared/Support/FeatureTips.swift)
        try? Tips.configure()

        // 지난해 오늘의 순간 알림을 누르면 그 타임라인을 연다 (→ ComebackReminder.swift).
        UNUserNotificationCenter.current().delegate = ComebackReminderDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            TimelineListView()
                // 아랍어일 때 0-9 숫자 · 양력 (→ Shared/Support/AppLocale.swift)
                .appLocale()
                // 아이폰 듀오: 창 크기로 접힘을 재서 아래로 흘린다. 시트 · 알림창도 접힌 선을 비킨다 (LeeoKit Fold).
                .foldAware()
                .leeoSatisfactionCheck(YeoulSpec.self)
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(YeoulSpec.self)
                // 유료가 되면 축하, 모든 사용자가 한 번은 감사를 받는다 (LeeoKit).
                .leeoCelebrations(appName: YeoulSpec.displayName)
                .leeoStoreFallbackNotice()
                // 지금 칸 · 페이월 · 영수증 다시 읽기 · 구독 졸업 (→ Store/PlanRoot.swift).
                // 팁 상품도 같은 스토어가 불러오고, 끝나지 않은 팁을 마저 센다.
                .planRoot()
                // Spotlight 에 싣는 기록을 지금 것에 맞춘다. 열 때 한 번, 뒤로 보낼 때마다.
                .task { await EventEntityQuery.reindex() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .background { Task { await EventEntityQuery.reindex() } }
                    // 지난해 오늘의 순간 알림을 지금 기록으로 다시 채운다.
                    if phase == .background { ComebackReminder.refresh() }
                    refreshWidget()
                }
                // 순간을 남기거나 고치면 홈 화면 위젯도 바로 바뀐다 (→ Shared/Support/WidgetMoment.swift).
                .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave).receive(on: RunLoop.main)) { _ in
                    refreshWidget()
                }
                // 세끼 · 보태줘가 넘긴 순간: 날짜를 채운 '순간 추가' 를 연다 (→ YeoulRouter.swift 의 MomentDraft).
                .onOpenURL { url in
                    if let draft = MomentDraft(url: url) { YeoulRouter.shared.draft = draft }
                    // 홈 화면 위젯을 누르면 마지막 순간이 든 타임라인을 연다.
                    if url == WidgetMoment.url { YeoulRouter.shared.timelineID = latestEvent?.timeline?.persistentModelID }
                }
        }
        .modelContainer(AppContainer.shared)
    }

    private var latestEvent: TimelineEvent? {
        WidgetMoment.latest(in: (try? EventEntityQuery.allEvents()) ?? [])
    }

    private func refreshWidget() {
        WidgetMoment.save(latestEvent.map(WidgetMoment.init))
    }
}
