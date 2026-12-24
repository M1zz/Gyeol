import SwiftUI
import TipKit
import SwiftData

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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 최근 것부터 볼 것인가. 받은 `events` 는 늘 시간 순이고, 그리는 차례만 뒤집는다.
    @AppStorage(TimelineOrder.newestFirstKey) private var newestFirst = false
    /// 흐른 시간만큼 벌릴 것인가, 같은 간격으로 둘 것인가.
    @AppStorage(TimelineSpacing.evenKey) private var evenSpacing = false

    var body: some View {
        let scale = TrackScale(dates: events.map(\.date), even: evenSpacing)
        let events = newestFirst ? Array(self.events.reversed()) : self.events

        return ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
                        if index > 0 {
                            // 어느 차례로 그리든 간격은 이른 날에서 늦은 날까지다.
                            TimeGapView(from: min(events[index - 1].date, event.date),
                                        to: max(events[index - 1].date, event.date),
                                        precision: .coarser(events[index - 1].precision, event.precision), scale: scale)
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
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 96)
                // A card stretched across a wide window reads badly; keep a column and
                // centre it. On a phone the window is narrower than this anyway.
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            #if DEBUG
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

    var body: some View {
        let days = to.timeIntervalSince(from) / 86_400
        let metrics = scale.gap(days: days)

        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: metrics.height)
            .overlay(alignment: .topLeading) {
                VerticalLine()
                    .stroke(
                        Palette.separator,
                        style: metrics.isCompressed
                            ? StrokeStyle(lineWidth: 2, dash: [3, 6])
                            : StrokeStyle(lineWidth: 2)
                    )
                    .frame(width: 2, height: metrics.height)
                    .offset(x: TrackMetrics.spineX - 1)
            }
            .overlay(alignment: .leading) {
                if metrics.height >= 18, let passed = DurationLabel.between(from, to, precision: precision) {
                    Text(passed)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .padding(.leading, TrackMetrics.spineX + 14)
                }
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
