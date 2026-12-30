import SwiftUI
import LeeoKit
import SwiftData
import TipKit

struct TimelineDetailView: View {
    @Bindable var timeline: Timeline

    @Query private var allEvents: [TimelineEvent]
    @State private var expanded: PersistentIdentifier?
    @State private var editingEvent: TimelineEvent?
    @State private var showingNewEvent = false
    @State private var showingSettings = false
    /// 타임라인 옆으로 그 시절 사진을 흘려 보낼 것인가. 앱 전체에 하나이고, 처음엔 꺼져 있다.
    @AppStorage("timeline.photoFlow") private var photoFlowOn = false
    @StateObject private var flow = PhotoFlow()
    /// 순간이 하나 이하일 때 기간의 한쪽 끝이 되는 '지금'. 그릴 때마다 달라지면 사진을 계속 다시 불러온다.
    @State private var flowOpenedAt = Date.now
    /// 잠긴 '사진으로 채우기' 를 눌렀다 — 요금제를 띄우고, 열리면 이어서 사진을 흘려 보낸다.
    @State private var lockedFeature: PlanFeature?
    @Environment(\.planAccess) private var access
    @AppStorage(TimelineOrder.newestFirstKey) private var newestFirst = false
    @AppStorage(TimelineSpacing.evenKey) private var evenSpacing = false

    /// A saved tag timeline owns no events — it gathers them from the whole store instead.
    private var events: [TimelineEvent] {
        guard let tag = timeline.tagFilter else { return timeline.sortedEvents }
        return allEvents.filter { $0.hasTag(tag) }.chronological
    }

    var body: some View {
        Group {
            if events.isEmpty, flowRange == nil {
                emptyState
            } else {
                TimelineTrackView(
                    events: events, color: timeline.color, expanded: $expanded,
                    onEdit: { editingEvent = $0 },
                    flowAssets: flow.assets,
                    flowTimeline: flowRange == nil ? nil : timeline,
                    onFlowAdded: flow.markAdded
                )
                // 순간이 아직 없어도 사진은 옆에 흐른다 — 안내는 그 뒤에 그대로 둔다.
                .background { if events.isEmpty { emptyState } }
            }
        }
        .safeAreaInset(edge: .top) {
            if !events.isEmpty {
                VStack(spacing: 8) {
                    TipView(ExpandCardTip())
                    TipView(TagTimelineTip())
                }
                .frame(maxWidth: 760)
                .padding(.horizontal, 16)
            }
        }
        .onAppear {
            if events.contains(where: { !$0.tags.isEmpty }) { TagTimelineTip.hasTaggedEvent = true }
        }
        .background(Palette.groupedBackground)
        #if DEBUG
        .onAppear {
            // 두 칸일 때 태그 장면 뒤에 깔린 타임라인은 데모 인자를 받지 않는다.
            guard ScreenshotDemo.isActive, ScreenshotDemo.screen != "tag" else { return }
            if let i = ScreenshotDemo.index("-demoExpand"), events.indices.contains(i) { expanded = events[i].id }
            if let i = ScreenshotDemo.index("-demoEdit"), events.indices.contains(i) {
                let event = events[i]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { editingEvent = event }
            }
        }
        #endif
        .navigationTitle(timeline.name)
        .inlineNavigationTitle()
        .toolbar {
            #if os(macOS)
            ToolbarItem {
                if !timeline.isTagTimeline {
                    Button { showingNewEvent = true } label: {
                        Label("순간 추가", systemImage: "plus")
                    }
                }
            }
            ToolbarItem {
                if !timeline.isTagTimeline {
                    Toggle(isOn: Binding(get: { flowIsOn }, set: { _ in togglePhotoFlow() })) {
                        Label("사진으로 채우기", systemImage: "photo.stack")
                    }
                }
            }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    // 아이폰 · 아이패드는 아래 단추, 맥은 툴바 + 가 입구다. 둘 다 없는 visionOS 에서만 메뉴에 둔다.
                    #if os(visionOS)
                    if !timeline.isTagTimeline {
                        Button { showingNewEvent = true } label: { Label("순간 추가", systemImage: "plus") }
                        Toggle(isOn: Binding(get: { flowIsOn }, set: { _ in togglePhotoFlow() })) {
                            Label("사진으로 채우기", systemImage: "photo.stack")
                        }
                    }
                    #endif
                    Button { showingSettings = true } label: { Label("이름·색 바꾸기", systemImage: "paintpalette") }
                    if events.count > 1 {
                        Picker("정렬", selection: $newestFirst) {
                            Text("오래된 것부터").tag(false)
                            Text("최근 것부터").tag(true)
                        }
                        Picker("간격", selection: $evenSpacing) {
                            Text("흐른 시간만큼").tag(false)
                            Text("일정하게").tag(true)
                        }
                    }
                    // 기본 내보내기 — 어느 칸에서나 무료다. 메모 · 메일에 그대로 붙여 넣을 수 있는 글로.
                    if !events.isEmpty {
                        ShareLink(item: TimelineExport.text(name: timeline.name, events: events)) {
                            Label("텍스트로 내보내기", systemImage: "square.and.arrow.up")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel(Text("더 보기"))
            }
        }
        .safeAreaInset(edge: .bottom) {
            #if os(iOS)
            if !timeline.isTagTimeline {
                HStack(spacing: 10) {
                    Button { showingNewEvent = true } label: {
                        Label("순간 추가", systemImage: "plus")
                            .font(.body.weight(.semibold))
                            .padding(.horizontal, 22).padding(.vertical, 13)
                            .background(Color.primary, in: Capsule())
                            .foregroundStyle(Palette.pageBackground)
                    }
                    // 그 시절 사진을 타임라인 옆으로 흘려 보내기 — 켜 두면 타임라인 색으로 물든다.
                    Button(action: togglePhotoFlow) {
                        Image(systemName: "photo.stack")
                            .font(.body.weight(.semibold))
                            .padding(13)
                            .background(flowIsOn ? timeline.color : Color.primary, in: Circle())
                            .foregroundStyle(flowIsOn ? Color.white : Palette.pageBackground)
                    }
                    .accessibilityLabel(Text("사진으로 채우기"))
                    .accessibilityAddTraits(flowIsOn ? .isSelected : [])
                }
                .padding(.bottom, 8)
            }
            #endif
        }
        // 피사계 심도: 순간을 쓰거나 고치는 시트가 뜬 동안 타임라인이 뒤로 물러난다.
        .leeoDepth(editingEvent != nil || showingNewEvent || showingSettings || lockedFeature != nil)
        .sheet(item: $editingEvent) { event in
            EventEditorView(timeline: event.timeline ?? timeline, event: event) { saved in
                expanded = saved?.id
            }
        }
        .sheet(isPresented: $showingNewEvent) {
            EventEditorView(timeline: timeline, event: nil) { saved in
                expanded = saved?.id
            }
        }
        .sheet(isPresented: $showingSettings) {
            TimelineEditorView(timeline: timeline)
        }
        .sheet(item: $lockedFeature, onDismiss: {
            // 방금 Pro 를 열었으면 하려던 대로 사진을 흘려 보낸다.
            if access.allows(.photoSpread) { photoFlowOn = true }
        }) { access.paywall($0) }
        .task(id: flowRange) { await flow.load(in: flowRange) }
        .alert("사진 접근이 꺼져 있어 사진을 펼쳐 볼 수 없어요.", isPresented: $flow.denied) {
            Button("설정에서 허용", action: openPhotoPrivacySettings)
            Button("취소", role: .cancel) {}
        }
        .onChange(of: flow.denied) { _, denied in
            if denied { photoFlowOn = false }
        }
    }

    // MARK: 흐르는 사진

    private var flowIsOn: Bool { photoFlowOn && access.allows(.photoSpread) }

    /// 사진을 흘려 보낼 기간. 켜져 있지 않거나 태그로 모은 타임라인이면 없다.
    private var flowRange: ClosedRange<Date>? {
        guard flowIsOn, !timeline.isTagTimeline else { return nil }
        return PhotoPlacement.flowRange(moments: events.map(\.date), now: flowOpenedAt)
    }

    private func togglePhotoFlow() {
        if photoFlowOn {
            photoFlowOn = false
        } else if access.allows(.photoSpread) {
            photoFlowOn = true
        } else {
            lockedFeature = .photoSpread
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if let tag = timeline.tagFilter {
            ContentUnavailableView {
                Label("#\(tag) 순간이 없어요", systemImage: "number")
            } description: {
                Text("이 태그를 순간에 달면 여기에 자동으로 모여요.")
            }
        } else {
            ContentUnavailableView("아직 순간이 없어요", systemImage: "sparkles")
        }
    }
}
