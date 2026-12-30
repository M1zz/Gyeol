import SwiftUI
import SwiftData
import LeeoKit

/// 남긴 순간이 이만큼 쌓였을 때 응원을 부탁한다. 큰 것부터.
enum YeoulTipMoments {
    static let events = [300, 100, 30]

    static func reached(events total: Int) -> [LeeoTipMoment] {
        events.filter { total >= $0 }.map { threshold in
            LeeoTipMoment(id: "events.\(threshold)",
                          message: String(localized: "지금까지 순간 \(total)개를 기록했어요", locale: AppLocale.locale,
                                          comment: "Tip ask card: total number of events recorded across all timelines"))
        }
    }
}

struct TimelineListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Timeline.createdAt) private var timelines: [Timeline]
    @Query private var allEvents: [TimelineEvent]
    @State private var showingNew = false
    /// 무료로 둘 수 있는 타임라인을 다 채웠거나, 동기화를 찾을 때 띄우는 페이월.
    @State private var lockedFeature: PlanFeature?
    @Environment(\.planAccess) private var access
    @State private var showingSettings = false
    @State private var showingOnboarding = false
    @State private var path = NavigationPath()
    @Bindable private var router = YeoulRouter.shared
    @AppStorage(YeoulOnboardingView.seenKey) private var hasSeenOnboarding = false
    // 아이폰 듀오: 펴면 왼쪽(세로면 아래) 목록 | 오른쪽(위) 고른 타임라인 (LeeoKit Fold)
    @Environment(\.foldLayout) private var fold
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// 펼친 화면에서 오른쪽에 세운 타임라인. 목록에서 열면 여기 남아, 펴고 접어도 그 타임라인이 이어진다.
    @State private var opened: Timeline?
    /// 두 칸일 때 오른쪽 판 안에서 들어간 길(해시태그 타임라인).
    @State private var panePath = NavigationPath()
    /// 다른 앱이 넘긴 순간과 그것을 담을 타임라인 (→ YeoulRouter.draft). 타임라인이 여럿이면 먼저 고르게 한다.
    @State private var draft: MomentDraft?
    @State private var draftTimeline: Timeline?
    @State private var pickingDraftTimeline = false

    var body: some View {
        // 접혀 있거나 보통 아이폰이면 목록만 그린다. 지금 화면 그대로다.
        Group {
            if isWidePad {
                // 넓은 아이패드: 접힌 선 없이 왼쪽 목록 | 오른쪽 고른 타임라인.
                HStack(spacing: 0) {
                    list.frame(width: 360)
                    Divider().ignoresSafeArea()
                    openedPane
                }
            } else {
                FoldSplitView {
                    list
                } result: {
                    openedPane
                        .environment(\.foldLayout, .single)
                }
            }
        }
        .onChange(of: split) { _, unfolded in carryOpened(unfolded: unfolded) }
        // Siri · Spotlight 에서 고른 기록의 타임라인을 연다 (→ Shortcuts/EventSearchIntents.swift)
        .onChange(of: router.timelineID) { _, id in
            guard let id, let timeline = timelines.first(where: { $0.persistentModelID == id }) else { return }
            path = NavigationPath()
            path.append(timeline)
            router.timelineID = nil
        }
        // 세끼 · 보태줘가 넘긴 순간: 날짜를 채운 '순간 추가' 를 연다. 담을 타임라인이 없으면 빈 화면의 안내가 말한다.
        .onChange(of: router.draft, initial: true) { _, incoming in
            guard let incoming else { return }
            router.draft = nil
            guard let first = ownTimelines.first else { return }
            draft = incoming
            if ownTimelines.count == 1 { draftTimeline = first } else { pickingDraftTimeline = true }
        }
        .confirmationDialog("순간 추가", isPresented: $pickingDraftTimeline, titleVisibility: .visible) {
            ForEach(ownTimelines) { timeline in
                Button(timeline.name) { draftTimeline = timeline }
            }
        }
        .sheet(item: $draftTimeline) { timeline in
            EventEditorView(timeline: timeline, event: nil, draft: draft) { saved in
                // 남겼으면 그 타임라인을 보여 준다.
                guard saved != nil else { return }
                if split { opened = timeline } else { path = NavigationPath(); path.append(timeline) }
            }
        }
    }

    /// 넓은 아이패드인가. Slide Over · 좁은 분할에서는 아이폰처럼 밀어 넣는다.
    private var isWidePad: Bool {
        #if os(iOS)
        UIDevice.current.userInterfaceIdiom == .pad && sizeClass == .regular
        #else
        false
        #endif
    }
    /// 두 칸으로 서는가: 펼친 듀오이거나 넓은 아이패드.
    private var split: Bool { fold.isUnfolded || isWidePad }

    private var list: some View {
        NavigationStack(path: $path) {
            Group {
                if timelines.isEmpty {
                    ContentUnavailableView {
                        Label("타임라인이 없어요", systemImage: AppLocale.timelineSymbol)
                    } description: {
                        Text("첫 타임라인을 만들어보세요.\n아이의 첫 해, 앱 출시 기록, 여행, 무엇이든 좋아요.")
                    } actions: {
                        Button("새 타임라인", action: newTimeline)
                            .buttonStyle(.borderedProminent)
                        // 다른 기기에 쓰던 기록을 찾는 분: 이 기기는 iCloud 로 맞추지 않고 있다.
                        if !access.allows(.iCloudSync) {
                            Button("iCloud로 이어 보기") { lockedFeature = .iCloudSync }
                        }
                    }
                } else {
                    List {
                        // 순간을 남기고 돌아온 자리. 쌓인 기록이 숫자로 보일 때만, 드물게 응원을 부탁한다.
                        // 응원 부탁은 이미 Pro 를 가진 분에게만.
                        if access.tier == .pro {
                            LeeoTipAskSlot<YeoulSpec>(tipJar: YeoulSpec.tipJar,
                                                      reached: YeoulTipMoments.reached(events: allEvents.count))
                                .listRowInsets(EdgeInsets())
                                .listRowBackground(Color.clear)
                        }
                        ForEach(timelines) { timeline in
                            if split {
                                // 펼친 화면: 밀어 넣지 않고 오른쪽 판에 연다.
                                Button { opened = timeline } label: {
                                    TimelineRow(timeline: timeline, events: events(of: timeline))
                                }
                                .tint(.primary)
                                .listRowBackground(timeline == shownTimeline ? Color.accentColor.opacity(0.15) : nil)
                                .accessibilityAddTraits(timeline == shownTimeline ? .isSelected : [])
                            } else {
                                NavigationLink(value: timeline) {
                                    TimelineRow(timeline: timeline, events: events(of: timeline))
                                }
                            }
                        }
                        .onDelete(perform: delete)
                    }
                }
            }
            // 피사계 심도: 시트가 뜬 동안 목록이 뒤로 물러난다. 두 칸일 때는 한쪽만 물러나 보이므로 걸지 않는다.
            .leeoDepth(!split && (showingNew || showingSettings || showingOnboarding || lockedFeature != nil || draftTimeline != nil))
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Timeline.self) { timeline in
                TimelineDetailView(timeline: timeline)
                    .onAppear { opened = timeline }
            }
            .navigationDestination(for: TagRoute.self) { TagTimelineView(tag: $0.tag) }
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button { showingSettings = true } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("설정")
                    EditButton()
                }
                ToolbarItem(placement: .primaryAction) {
                    Button(action: newTimeline) { Image(systemName: "plus") }
                        .accessibilityLabel("새 타임라인")
                        .keyboardShortcut("n")
                }
            }
            .sheet(isPresented: $showingNew) {
                TimelineEditorView(timeline: nil)
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
            }
            .sheet(item: $lockedFeature, onDismiss: {
                // 방금 Plus 를 열었으면 하려던 새 타임라인을 이어서 만든다.
                if pendingNew, access.canCreateTimeline(having: ownTimelineCount) { showingNew = true }
                pendingNew = false
            }) { access.paywall($0) }
            .sheet(isPresented: $showingOnboarding) {
                YeoulOnboardingView()
            }
            .onAppear(perform: presentOnboardingIfNeeded)
            #if DEBUG
            .onAppear(perform: openDemoScreen)
            #endif
        }
    }

    // MARK: - 아이폰 듀오

    /// 오른쪽 판에 서는 타임라인. 아직 연 것이 없으면 맥처럼 첫 타임라인을 보여 준다. 빈 판으로 두지 않는다.
    private var shownTimeline: Timeline? {
        if let opened, timelines.contains(opened) { return opened }
        return timelines.first
    }

    @ViewBuilder
    private var openedPane: some View {
        NavigationStack(path: $panePath) {
            Group {
                if let shownTimeline {
                    TimelineDetailView(timeline: shownTimeline)
                        .id(shownTimeline.persistentModelID)
                } else {
                    // 안내 글은 왼쪽 목록이 말한다. 여기서는 되풀이하지 않는다.
                    ContentUnavailableView {
                        Label("타임라인이 없어요", systemImage: AppLocale.timelineSymbol)
                    }
                }
            }
            .navigationDestination(for: TagRoute.self) { TagTimelineView(tag: $0.tag) }
        }
    }

    /// 펴고 접어도 보던 타임라인이 이어지게 한다.
    /// 펴면: 목록에서 타임라인 하나를 열어 둔 상태였으면 그걸 오른쪽 판으로 옮기고 왼쪽은 목록으로 돌아온다.
    /// 접으면: 오른쪽 판에서 보던 타임라인을 목록 위에 열어 둔다.
    private func carryOpened(unfolded: Bool) {
        if unfolded {
            if path.count == 1, opened != nil { path = NavigationPath() }
        } else if path.isEmpty, let opened, timelines.contains(opened) {
            path.append(opened)
        }
    }

    /// 처음 여는 사람에게만 안내를 띄운다. 이미 기록이 있는 사람(이 안내가 생기기 전부터 쓰던 사람)은
    /// 앱을 알고 있으니 띄우지 않고 본 것으로 둔다 — 안내는 설정에서 언제든 다시 열 수 있다.
    private func presentOnboardingIfNeeded() {
        guard !hasSeenOnboarding else { return }
        if timelines.isEmpty {
            showingOnboarding = true
        } else {
            hasSeenOnboarding = true
        }
    }

    #if DEBUG
    /// 스토어 스크린샷이 찍을 화면으로 곧장 간다.
    private func openDemoScreen() {
        guard ScreenshotDemo.isActive, path.isEmpty else { return }
        switch ScreenshotDemo.screen {
        case "trip":
            if let i = ScreenshotDemo.index("-demoTimeline"), timelines.indices.contains(i) {
                if split { opened = timelines[i] } else { path.append(timelines[i]) }
            }
        case "tag":
            if let tag = ScreenshotDemo.value("-demoTag") {
                if split { panePath.append(TagRoute(tag: tag)) } else { path.append(TagRoute(tag: tag)) }
            }
        default:
            break
        }
    }
    #endif

    @State private var pendingNew = false

    /// 태그 타임라인은 세지 않는다 — 순간을 담지 않는 저장된 보기라서.
    private var ownTimelines: [Timeline] { timelines.filter { !$0.isTagTimeline } }
    private var ownTimelineCount: Int { ownTimelines.count }

    /// 무료는 타임라인 둘까지. 셋째를 만들려는 바로 그때 Plus 를 보인다.
    private func newTimeline() {
        if access.canCreateTimeline(having: ownTimelineCount) {
            showingNew = true
        } else {
            pendingNew = true
            lockedFeature = .moreTimelines
        }
    }

    private func events(of timeline: Timeline) -> [TimelineEvent] {
        guard let tag = timeline.tagFilter else { return timeline.sortedEvents }
        return allEvents.filter { $0.hasTag(tag) }.chronological
    }

    private func delete(at offsets: IndexSet) {
        for index in offsets { context.delete(timelines[index]) }
    }
}

private struct TimelineRow: View {
    let timeline: Timeline
    let events: [TimelineEvent]

    var body: some View {
        HStack(spacing: 14) {
            marker
            VStack(alignment: .leading, spacing: 3) {
                Text(timeline.name).font(.body.weight(.medium))
                Text(subtitle).font(.body).foregroundStyle(.secondary)
                    .leeoRolling(events.count)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var marker: some View {
        if timeline.isTagTimeline {
            Image(systemName: "number")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(timeline.color)
                .frame(width: 12, height: 12)
                .accessibilityLabel(Text("태그 타임라인"))
        } else {
            Circle().fill(timeline.color).frame(width: 12, height: 12)
                .accessibilityHidden(true)
        }
    }

    private var subtitle: String {
        guard let last = events.last else { return String(localized: "순간 없음") }
        return String(localized: "순간 \(events.count)개 · 마지막 \(last.date.label(last.precision, .numeric))", locale: AppLocale.locale)
    }
}

#Preview {
    TimelineListView()
        .modelContainer(for: [Timeline.self, TimelineEvent.self], inMemory: true)
}
