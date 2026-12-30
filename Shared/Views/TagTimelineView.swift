import SwiftUI
import LeeoKit
import SwiftData
import TipKit

/// A timeline rebuilt on the fly from one tag: every milestone carrying it, from every
/// timeline, in date order. Saving it keeps the view, not a copy of the events.
struct TagTimelineView: View {
    let tag: String

    @Environment(\.modelContext) private var context
    @Query private var allEvents: [TimelineEvent]
    @Query private var timelines: [Timeline]

    @State private var expanded: PersistentIdentifier?
    @State private var editingEvent: TimelineEvent?
    @State private var showingSave = false
    @State private var showingPlans = false
    @Environment(\.planAccess) private var access

    private var events: [TimelineEvent] {
        allEvents.filter { $0.hasTag(tag) }.chronological
    }

    /// A tag can only be saved once; after that the toolbar links to the saved timeline.
    private var saved: Timeline? {
        timelines.first { timeline in
            timeline.tagFilter.map { Tag.matches($0, tag) } ?? false
        }
    }

    private var tint: Color {
        saved?.color ?? .adaptive(hex: TimelinePalette.forTag(tag))
    }

    var body: some View {
        Group {
            if events.isEmpty {
                ContentUnavailableView {
                    Label("#\(tag) 순간이 없어요", systemImage: "number")
                }
            } else {
                TimelineTrackView(events: events, color: tint, expanded: $expanded) { event in
                    editingEvent = event
                }
            }
        }
        .background(Palette.groupedBackground)
        #if DEBUG
        .onAppear {
            guard ScreenshotDemo.isActive else { return }
            if let i = ScreenshotDemo.index("-demoExpand"), events.indices.contains(i) { expanded = events[i].id }
            if let i = ScreenshotDemo.index("-demoEdit"), events.indices.contains(i) {
                let event = events[i]
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { editingEvent = event }
            }
        }
        #endif
        // The tag tip has done its job once someone has arrived here.
        .onAppear { TagTimelineTip.hasOpenedTagTimeline = true }
        .navigationTitle(Text(verbatim: Tag.label(tag)))
        .inlineNavigationTitle()
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if let saved {
                    Label("저장됨", systemImage: "checkmark.circle.fill")
                        .labelStyle(.titleAndIcon)
                        .font(.body.weight(.medium))
                        .foregroundStyle(saved.color)
                } else {
                    // 모아 보기는 무료, 목록에 두고 계속 채우는 저장은 Plus.
                    Button {
                        if access.allows(.tagTimelines) { showingSave = true } else { showingPlans = true }
                    } label: {
                        Label("타임라인으로 저장",
                              systemImage: access.allows(.tagTimelines) ? "square.and.arrow.down" : "lock.fill")
                    }
                    .disabled(events.isEmpty)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if saved == nil, !events.isEmpty {
                Text("순간 \(events.count)개 · 저장하면 목록에 남고, 태그가 붙는 대로 계속 채워져요")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .leeoRolling(events.count)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 8)
            }
        }
        // 피사계 심도: 시트가 뜬 동안 모아 본 타임라인이 뒤로 물러난다.
        .leeoDepth(editingEvent != nil || showingSave || showingPlans)
        .sheet(item: $editingEvent) { event in
            EventEditorView(timeline: event.timeline, event: event) { _ in }
        }
        .sheet(isPresented: $showingSave) {
            TimelineEditorView(timeline: nil, tagFilter: tag, suggestedName: "#\(tag)")
        }
        .sheet(isPresented: $showingPlans, onDismiss: {
            // 방금 Plus 를 열었으면 하려던 저장을 이어서 한다.
            if access.allows(.tagTimelines) { showingSave = true }
        }) {
            access.paywall(.tagTimelines)
        }
    }
}
