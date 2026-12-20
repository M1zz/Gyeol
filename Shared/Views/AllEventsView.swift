import SwiftUI
import SwiftData

/// Pushed from the top of the timeline list.
struct AllEventsRoute: Hashable {}

/// Every event in the store on one track, oldest first, whichever timeline it lives in.
/// Each card keeps its own timeline's colour. From here events can be picked and bound
/// into a collection timeline.
struct AllEventsView: View {
    @Query private var allEvents: [TimelineEvent]

    @State private var expanded: PersistentIdentifier?
    @State private var editingEvent: TimelineEvent?
    @State private var showingNewEvent = false
    @State private var showingPicker = false
    /// Held between the picker closing and the name sheet opening.
    @State private var picked: [TimelineEvent]?
    @State private var showingSave = false

    private var events: [TimelineEvent] { allEvents.chronological }

    var body: some View {
        Group {
            if events.isEmpty {
                ContentUnavailableView {
                    Label("아직 사건이 없어요", systemImage: "sparkles")
                } description: {
                    Text("‘사건 추가’로 남긴 사건은 어느 타임라인에 담기든 여기에 시간 순서대로 모여요.")
                }
            } else {
                TimelineTrackView(
                    events: events,
                    tint: { $0.timeline?.color ?? .secondary },
                    expanded: $expanded
                ) { event in
                    editingEvent = event
                }
            }
        }
        .background(Palette.groupedBackground)
        .navigationTitle("모든 사건")
        .inlineNavigationTitle()
        .toolbar {
            #if os(macOS)
            ToolbarItem {
                Button { showingNewEvent = true } label: {
                    Label("사건 추가", systemImage: "plus")
                }
            }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingPicker = true
                } label: {
                    Label("골라서 타임라인 만들기", systemImage: "checklist")
                }
                .disabled(events.isEmpty)
            }
        }
        .safeAreaInset(edge: .bottom) {
            #if os(iOS)
            AddEventButton { showingNewEvent = true }
            #else
            if !events.isEmpty {
                Text("사건 \(events.count)개 · 모든 타임라인")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, 8)
            }
            #endif
        }
        .sheet(item: $editingEvent) { event in
            EventEditorView(timeline: event.timeline, event: event) { saved in
                expanded = saved?.id
            }
        }
        .sheet(isPresented: $showingNewEvent) {
            EventEditorView(timeline: nil, event: nil) { saved in
                expanded = saved?.id
            }
        }
        // Two sheets in a row: the second may only open once the first has fully gone.
        .sheet(isPresented: $showingPicker, onDismiss: {
            if picked != nil { showingSave = true }
        }) {
            EventPickerView(title: "사건 고르기", confirmTitle: "다음") { picked = $0 }
        }
        .sheet(isPresented: $showingSave, onDismiss: { picked = nil }) {
            TimelineEditorView(timeline: nil, collecting: picked ?? [])
        }
    }
}
