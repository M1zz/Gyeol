import SwiftUI
import TipKit
import SwiftData
import Photos

/// The timeline itself: a vertical spine running down the screen where the distance
/// between two nodes is proportional to the time that actually elapsed between them.
/// One points-per-day scale is applied across the whole track, so a three-year jump
/// really is drawn far longer than a three-day one. Tapping a node slides its photo
/// and note open in place.
struct TimelineTrackView: View {
    let events: [TimelineEvent]
    let color: Color
    @Binding var expanded: PersistentIdentifier?
    var onEdit: (TimelineEvent) -> Void
    /// 옆으로 흘려 보낼 그 시절 사진(시간 순)과 그 사진을 받을 타임라인. 타임라인이 없으면 흐르지 않는다.
    var flowAssets: [PHAsset] = []
    var flowTimeline: Timeline? = nil
    /// 사진을 타임라인에 넣었다 — 다시 흐르지 않게 한다.
    var onFlowAdded: (PHAsset) -> Void = { _ in }
    /// 튀어나온 사진. `flowAssets` 안의 자리 번호다.
    @State private var popped: Int?
    @State private var isAddingPhoto = false
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 최근 것부터 볼 것인가. 받은 `events` 는 늘 시간 순이고, 그리는 차례만 뒤집는다.
    @AppStorage(TimelineOrder.newestFirstKey) private var newestFirst = false
    /// 흐른 시간만큼 벌릴 것인가, 같은 간격으로 둘 것인가.
    @AppStorage(TimelineSpacing.evenKey) private var evenSpacing = false

    var body: some View {
        let scale = TrackScale(dates: events.map(\.date), even: evenSpacing)
        let events = newestFirst ? Array(self.events.reversed()) : self.events
        let flowDates = flowTimeline == nil ? [] : flowAssets.map(\.takenAt)

        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if loneFlowLeads { loneFlow }
                    ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                        if index > 0 {
                            // 어느 차례로 그리든 간격은 이른 날에서 늦은 날까지다.
                            let from = min(events[index - 1].date, event.date)
                            let to = max(events[index - 1].date, event.date)
                            TimeGapView(from: from, to: to,
                                        precision: .coarser(events[index - 1].precision, event.precision), scale: scale,
                                        flow: flowSlice(from: from, to: to, dates: flowDates),
                                        newestFirst: newestFirst,
                                        onPick: pick)
                                // 겹쳐 선 사진이 아래 카드의 오른쪽 끝에 걸쳐 보이게. 펼친 카드보다는 아래다.
                                .zIndex(0.5)
                        }
                        TimelineNodeView(
                            event: event,
                            color: color,
                            position: position(of: index),
                            showsYear: index == 0 || events[index - 1].date.yearLabel != event.date.yearLabel,
                            isExpanded: expanded == event.id,
                            onTap: { toggle(event, proxy: proxy) },
                            onEdit: { onEdit(event) }
                        )
                        .id(event.id)
                        .zIndex(expanded == event.id ? 1 : 0)
                    }
                    if !loneFlowLeads { loneFlow }
                }
                .padding(.horizontal, 16)
                // 맥: 사진이 흐를 길을 오른쪽에 비워 둔다.
                .padding(.trailing, flowTimeline == nil ? 0 : PhotoFlowStrip.lane)
                .padding(.top, 10)
                .padding(.bottom, 96)
                // A card stretched across a wide window reads badly; keep a column and
                // centre it. On a phone the window is narrower than this anyway.
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .overlay { flowCard(proxy: proxy) }
            #if DEBUG
            // 스토어 스크린샷: 흐르는 사진 하나를 튀어나온 채로 둔다.
            .onChange(of: flowAssets.count, initial: true) {
                guard ScreenshotDemo.isActive, let i = ScreenshotDemo.index("-demoFlowPop"),
                      flowAssets.indices.contains(i) else { return }
                popped = i
            }
            .onAppear {
                // 스토어 스크린샷: 정한 순간이 화면 위쪽에 오게 둔다.
                let target = ScreenshotDemo.index("-demoScroll") ?? ScreenshotDemo.index("-demoExpand")
                guard ScreenshotDemo.isActive, let i = target, events.indices.contains(i) else { return }
                let anchorY = ScreenshotDemo.value("-demoAnchor").flatMap(Double.init) ?? 0
                // 화면이 밀려 들어오는 동안에는 스크롤이 덜 간다 — 다 들어온 뒤에 한 번 더.
                for delay in [0.4, 1.2, 2.0] {
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                        proxy.scrollTo(events[i].id, anchor: UnitPoint(x: 0, y: anchorY))
                    }
                }
            }
            #endif
        }
    }

    // MARK: 흐르는 사진

    private var popAnimation: Animation? { reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.28) }

    private func pick(_ asset: PHAsset) {
        withAnimation(popAnimation) {
            popped = flowAssets.firstIndex { $0.localIdentifier == asset.localIdentifier }
        }
    }

    /// 순간이 하나 이하라 사이가 없을 때: 그 순간과 지금 사이의 사진이 순간 곁에 한 줄로 선다.
    @ViewBuilder
    private var loneFlow: some View {
        if flowTimeline != nil, events.count < 2 {
            let height = PhotoFlowStrip.roomNeeded(for: flowAssets.count)
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .overlay(alignment: .topTrailing) {
                    PhotoFlowStrip(assets: flowAssets[...], height: height, newestFirst: newestFirst, onPick: pick)
                }
                .zIndex(0.5)
        }
    }

    /// 그 줄이 순간보다 먼저 그려지는가 — 사진이 순간보다 늦은 때의 것이면 최근 것부터 볼 때 위에 온다.
    private var loneFlowLeads: Bool {
        guard let moment = events.first?.date else { return true }
        return (moment <= .now) == newestFirst
    }

    /// 이 구간에 찍은 사진. 첫 순간 날의 그보다 이른 사진과 마지막 순간 날의 더 늦은 사진은 끝 구간이 맡는다.
    private func flowSlice(from: Date, to: Date, dates: [Date]) -> ArraySlice<PHAsset> {
        guard !dates.isEmpty, let first = events.first?.date, let last = events.last?.date else { return [] }
        let lower = from <= first ? 0 : dates.partitioningIndex { $0 >= from }
        let upper = to >= last ? dates.count : dates.partitioningIndex { $0 >= to }
        return lower < upper ? flowAssets[lower..<upper] : []
    }

    /// 누른 사진이 오른쪽에서 왼쪽으로 튀어나온다. 바깥을 누르면 들어가고, 옆으로 밀면 앞뒤 사진으로 간다.
    @ViewBuilder
    private func flowCard(proxy: ScrollViewProxy) -> some View {
        if let popped, flowAssets.indices.contains(popped) {
            let asset = flowAssets[popped]
            ZStack {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(popAnimation) { self.popped = nil } }
                    .accessibilityLabel(Text("취소"))
                    .accessibilityAddTraits(.isButton)
                    .transition(.opacity)
                // 키보드: ← 앞 사진, esc 닫기 (→ 넘기기와 return 넣기는 카드의 단추에 달려 있다).
                Group {
                    Button("") { step(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
                    Button("") { withAnimation(popAnimation) { self.popped = nil } }.keyboardShortcut(.cancelAction)
                }
                .opacity(0)
                .accessibilityHidden(true)
                PhotoFlowCard(
                    asset: asset,
                    color: color,
                    isAdding: isAddingPhoto,
                    onAdd: { Task { await add(asset, proxy: proxy) } },
                    onSkip: { step(1) }
                )
                .id(asset.localIdentifier)
                .rotationEffect(.degrees(-2))
                .gesture(DragGesture(minimumDistance: 24).onEnded { drag in
                    if abs(drag.translation.width) > 50 { step(drag.translation.width < 0 ? 1 : -1) }
                })
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .scale(scale: 0.3, anchor: .trailing)).combined(with: .opacity),
                    removal: .scale(scale: 0.8).combined(with: .opacity)
                ))
            }
        }
    }

    /// 다음(또는 앞) 사진으로. 끝을 지나면 들어간다.
    private func step(_ offset: Int) {
        guard let popped else { return }
        let next = popped + offset
        withAnimation(popAnimation) {
            self.popped = flowAssets.indices.contains(next) ? next : nil
        }
    }

    private func add(_ asset: PHAsset, proxy: ScrollViewProxy) async {
        guard let flowTimeline, !isAddingPhoto else { return }
        isAddingPhoto = true
        defer { isAddingPhoto = false }
        guard let data = await DayPhotoFinder.photoData(for: asset) else { return }

        let placed = PhotoPlacement.place([.init(takenAt: asset.takenAt, data: data)], in: flowTimeline)
        try? context.save()
        AppActivity.eventSaved(true)
        withAnimation(popAnimation) {
            popped = nil
            onFlowAdded(asset)
        }
        // 사진이 선 자리를 보여 준다.
        if let event = placed.first {
            try? await Task.sleep(for: .milliseconds(350))
            withAnimation(popAnimation) { proxy.scrollTo(event.id, anchor: .center) }
        }
    }

    private func position(of index: Int) -> NodePosition {
        if events.count == 1 { return .only }
        if index == 0 { return .first }
        if index == events.count - 1 { return .last }
        return .middle
    }

    private func toggle(_ event: TimelineEvent, proxy: ScrollViewProxy) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.32)) {
            expanded = (expanded == event.id) ? nil : event.id
            if expanded != nil {
                ExpandCardTip.hasExpandedCard = true
                proxy.scrollTo(event.id, anchor: UnitPoint(x: 0, y: 0.08))
            }
        }
    }
}

// MARK: - Scale

enum TrackMetrics {
    static let spineX: CGFloat = 28
    /// Distance from a node's top edge to the centre of its dot.
    static let dotCentreY: CGFloat = 23
    static let minGap: CGFloat = 26
    static let maxGap: CGFloat = 560
    /// 간격을 일정하게 둘 때의 높이 — 흐른 시간을 적은 글 한 줄이 편히 들어간다.
    static let evenGap: CGFloat = 44
    /// Roughly how tall the whole track should be before clamping kicks in.
    static let idealTotal: CGFloat = 2400
}

/// Maps elapsed time to vertical distance with a single scale for the whole track.
/// With `even` on, every gap is the same height instead — the label still says how long it was.
struct TrackScale {
    let pointsPerDay: CGFloat
    let even: Bool

    init(dates: [Date], even: Bool = false) {
        self.even = even
        guard let first = dates.first, let last = dates.last, dates.count > 1 else {
            pointsPerDay = 1
            return
        }
        let span = max(1, last.timeIntervalSince(first) / 86_400)
        pointsPerDay = min(max(TrackMetrics.idealTotal / CGFloat(span), 0.25), 40)
    }

    /// The drawn height for a gap, plus whether it had to be cut short to stay scrollable.
    func gap(days: Double) -> (height: CGFloat, isCompressed: Bool) {
        if even { return (TrackMetrics.evenGap, false) }
        let raw = CGFloat(max(0, days)) * pointsPerDay
        return (min(max(raw, TrackMetrics.minGap), TrackMetrics.maxGap), raw > TrackMetrics.maxGap)
    }
}

// MARK: - Gap

private struct TimeGapView: View {
    let from: Date
    let to: Date
    let precision: DatePrecision
    let scale: TrackScale
    var flow: ArraySlice<PHAsset> = []
    var newestFirst = false
    var onPick: (PHAsset) -> Void = { _ in }

    var body: some View {
        let days = to.timeIntervalSince(from) / 86_400
        let metrics = scale.gap(days: days)
        // 사진이 흐르는 구간은 사진이 서로 덜 겹치게 설 만큼 벌린다.
        let height = max(metrics.height, PhotoFlowStrip.roomNeeded(for: flow.count))

        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .overlay(alignment: .topLeading) {
                VerticalLine()
                    .stroke(
                        Palette.separator,
                        style: metrics.isCompressed
                            ? StrokeStyle(lineWidth: 2, dash: [3, 6])
                            : StrokeStyle(lineWidth: 2)
                    )
                    .frame(width: 2, height: height)
                    .offset(x: TrackMetrics.spineX - 1)
            }
            .overlay(alignment: .leading) {
                if height >= 18, let passed = DurationLabel.between(from, to, precision: precision) {
                    Text(passed)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, TrackMetrics.spineX + 14)
                }
            }
            .overlay(alignment: .topTrailing) {
                PhotoFlowStrip(assets: flow, height: height, newestFirst: newestFirst, onPick: onPick)
            }
    }
}

private struct VerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}

// MARK: - Node

enum NodePosition { case first, middle, last, only }

private struct TimelineNodeView: View {
    let event: TimelineEvent
    let color: Color
    let position: NodePosition
    let showsYear: Bool
    let isExpanded: Bool
    var onTap: () -> Void
    var onEdit: () -> Void

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 16, style: .continuous) }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            dot
            card
        }
        .background(alignment: .topLeading) { spine }
        .animation(reduceMotion ? nil : .snappy(duration: 0.32), value: isExpanded)
    }

    private var dot: some View {
        Circle()
            .fill(isExpanded ? color : Palette.groupedBackground)
            .overlay(Circle().strokeBorder(isExpanded ? color : Palette.faintLabel, lineWidth: 2))
            .frame(width: 14, height: 14)
            .scaleEffect(isExpanded ? 1.3 : 1)
            .frame(width: TrackMetrics.spineX * 2, height: TrackMetrics.dotCentreY * 2, alignment: .center)
            .accessibilityHidden(true)
    }

    private var card: some View {
        EventCard(
            content: CardContent(
                date: event.date,
                title: event.title,
                note: event.note,
                tags: event.tags,
                photoData: event.photoData,
                showsYear: showsYear,
                precision: event.precision
            ),
            style: event.style,
            color: color,
            isExpanded: isExpanded,
            onEdit: onEdit
        )
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .onTapGesture(perform: onTap)
        // 탭으로 펼치는 카드 — VoiceOver·음성 명령에는 한 덩어리 단추로 보이고,
        // 펼친 뒤의 '수정'은 동작으로 남긴다 (태그는 읽어 주고, 태그 타임라인은 목록에서 열 수 있다)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isExpanded ? Text("펼침") : Text("접힘"))
        .accessibilityAction { onTap() }
        .accessibilityActions {
            if isExpanded {
                Button("수정", action: onEdit)
            }
        }
        .padding(.bottom, 2)
    }

    @ViewBuilder
    private var spine: some View {
        let line = Palette.separator
        switch position {
        case .only:
            EmptyView()
        case .first:
            Rectangle().fill(line)
                .frame(width: 2)
                .padding(.top, TrackMetrics.dotCentreY)
                .offset(x: TrackMetrics.spineX - 1)
        case .middle:
            Rectangle().fill(line)
                .frame(width: 2)
                .offset(x: TrackMetrics.spineX - 1)
        case .last:
            Rectangle().fill(line)
                .frame(width: 2, height: TrackMetrics.dotCentreY)
                .offset(x: TrackMetrics.spineX - 1)
        }
    }
}

private extension Array {
    /// 조건이 처음 참이 되는 자리 (앞은 모두 거짓, 뒤는 모두 참으로 줄 서 있을 때).
    func partitioningIndex(where belongs: (Element) -> Bool) -> Int {
        var low = 0, high = count
        while low < high {
            let mid = (low + high) / 2
            if belongs(self[mid]) { high = mid } else { low = mid + 1 }
        }
        return low
    }
}
