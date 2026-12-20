import SwiftUI
import SwiftData

/// Every event in the store, oldest first and grouped by year, with a check beside the
/// ones picked. Builds a collection timeline, and later changes what it holds.
struct EventPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Query private var allEvents: [TimelineEvent]

    let title: String
    let confirmTitle: String
    /// A new collection needs something in it; an existing one may be emptied.
    var allowsEmpty = false
    var onConfirm: ([TimelineEvent]) -> Void

    @State private var picked: Set<PersistentIdentifier>

    init(
        title: String,
        confirmTitle: String,
        initial: [TimelineEvent] = [],
        allowsEmpty: Bool = false,
        onConfirm: @escaping ([TimelineEvent]) -> Void
    ) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.allowsEmpty = allowsEmpty
        self.onConfirm = onConfirm
        _picked = State(initialValue: Set(initial.map(\.id)))
    }

    private var years: [(year: String, events: [TimelineEvent])] {
        var groups: [(year: String, events: [TimelineEvent])] = []
        for event in allEvents.chronological {
            if groups.last?.year == event.date.yearLabel {
                groups[groups.count - 1].events.append(event)
            } else {
                groups.append((event.date.yearLabel, [event]))
            }
        }
        return groups
    }

    var body: some View {
        NavigationStack {
            Group {
                if allEvents.isEmpty {
                    ContentUnavailableView {
                        Label("고를 사건이 없어요", systemImage: "sparkles")
                    } description: {
                        Text("타임라인에 사건을 먼저 남겨주세요.")
                    }
                } else {
                    List {
                        ForEach(years, id: \.year) { group in
                            Section(group.year) {
                                ForEach(group.events) { event in
                                    row(event)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(title)
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("취소") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(confirmTitle) {
                        onConfirm(allEvents.chronological.filter { picked.contains($0.id) })
                        dismiss()
                    }
                    .disabled(picked.isEmpty && !allowsEmpty)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Text(picked.isEmpty ? "타임라인으로 묶을 사건을 골라주세요" : "\(picked.count)개 골랐어요")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 8)
            }
        }
        .editorSheetFrame()
    }

    private func row(_ event: TimelineEvent) -> some View {
        let isPicked = picked.contains(event.id)
        let tint = event.timeline?.color ?? .secondary

        return Button {
            if isPicked { picked.remove(event.id) } else { picked.insert(event.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isPicked ? tint : Palette.faintLabel)
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.title.isEmpty ? "제목 없음" : event.title)
                        .foregroundStyle(.primary)
                    HStack(spacing: 5) {
                        Circle().fill(tint).frame(width: 7, height: 7)
                        Text("\(event.date.nodeDateLabel) · \(event.timeline?.name ?? "")")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}
