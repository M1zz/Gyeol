import SwiftUI
import SwiftData
import PhotosUI
import TipKit

struct EventEditorView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    /// Only needed to file a *new* event; editing reaches here from a tag view too, where
    /// the owning timeline is whatever the event already belongs to.
    let timeline: Timeline?
    let event: TimelineEvent?
    /// Called after save (with the saved event) or delete (with nil).
    var onFinish: ((TimelineEvent?) -> Void)? = nil
    /// 다른 앱이 넘긴 순간으로 열었는가. 그러면 그날 찍은 사진을 묻지 않고 바로 찾아 보여 준다.
    private let startsWithDayPhotos: Bool

    @State private var date: Date
    @State private var precision: DatePrecision
    @State private var showsPrecisionPaywall = false
    @State private var title: String
    @State private var note: String
    @State private var photoData: Data?
    /// 메인 밖에서 푼 사진 (→ CardPhotoCache). 글을 칠 때마다 사진을 다시 풀지 않게.
    @State private var editorPhoto: PlatformImage?
    @State private var pickerItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
    @State private var confirmDelete = false
    @StateObject private var finder = DayPhotoFinder()
    @Query private var allEvents: [TimelineEvent]
    @State private var tags: [String]
    @State private var tagDraft = ""
    @State private var style: CardStyle
    /// 잠긴 카드 디자인을 눌렀을 때 — 페이월을 띄우고, 열리면 그 디자인으로 바꾼다.
    @State private var wantedStyle: CardStyle?
    @State private var pendingStyle: CardStyle?
    @Environment(\.planAccess) private var access
    @FocusState private var focused: Field?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Field { case title, note, tag }
    private static let space = "eventEditor"

    init(timeline: Timeline?, event: TimelineEvent?, draft: MomentDraft? = nil,
         onFinish: ((TimelineEvent?) -> Void)? = nil) {
        self.timeline = timeline
        self.event = event
        self.onFinish = onFinish
        startsWithDayPhotos = event == nil && draft != nil
        _date = State(initialValue: event?.date ?? draft?.date ?? .now)
        _precision = State(initialValue: event?.precision ?? .day)
        _title = State(initialValue: event?.title ?? draft?.title ?? "")
        _note = State(initialValue: event?.note ?? "")
        _photoData = State(initialValue: event?.photoData)
        _tags = State(initialValue: event?.tags ?? [])
        // A new card starts in whatever style the timeline's most recent card uses, so a
        // timeline that has settled on one look doesn't need it re-picked every time.
        _style = State(initialValue: event?.style ?? timeline?.sortedEvents.last?.style ?? .classic)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    precisionPicker
                    if precision == .day {
                        DatePicker("날짜", selection: $date, displayedComponents: .date)
                    } else {
                        YearMonthPicker(date: $date, showsMonth: precision == .month)
                    }
                    TextField("무슨 일이 있었나요?", text: $title)
                        .focused($focused, equals: .title)
                        .keyboardInput(in: Self.space)
                        .submitLabel(.next)
                        .onSubmit { focused = .note }
                }
                Section("내용") {
                    TextEditor(text: $note)
                        .accessibilityLabel(Text("내용"))
                        .focused($focused, equals: .note)
                        .keyboardInput(in: Self.space)
                        .frame(minHeight: 120)
                        .overlay(alignment: .topLeading) {
                            if note.isEmpty {
                                Text("기억하고 싶은 것을 적어두세요")
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 8).padding(.leading, 4)
                                    .allowsHitTesting(false)
                            }
                        }
                }
                Section("태그") {
                    if !tags.isEmpty {
                        FlowLayout(spacing: 6, lineSpacing: 6) {
                            ForEach(tags, id: \.self) { tag in
                                Button {
                                    tags.removeAll { Tag.matches($0, tag) }
                                } label: {
                                    TagChip(tag: tag, tint: .accentColor, trailingSystemImage: "xmark")
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("#\(tag) 제거")
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    HStack {
                        TextField("태그 추가", text: $tagDraft)
                            .focused($focused, equals: .tag)
                            .keyboardInput(in: Self.space)
                            .submitLabel(.done)
                            .onSubmit(addDraftTag)
                            .plainTextEntry()
                        Button("추가", action: addDraftTag)
                            .disabled(Tag.normalize(tagDraft) == nil)
                    }

                    if !suggestions.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(suggestions, id: \.self) { tag in
                                    Button { add(tag) } label: {
                                        TagChip(tag: tag, tint: .secondary, trailingSystemImage: "plus")
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("#\(tag) 추가"))
                                    .accessibilityInputLabels([Text(verbatim: tag)])
                                }
                            }
                            .padding(.vertical, 2)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 0))
                    }
                }

                Section("카드 디자인") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 12) {
                            ForEach(CardStyle.allCases) { candidate in
                                let locked = !access.canPick(candidate, current: event?.style)
                                Button {
                                    if locked {
                                        pendingStyle = candidate
                                        wantedStyle = candidate
                                    } else {
                                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) { style = candidate }
                                    }
                                } label: {
                                    CardStyleSwatch(
                                        style: candidate,
                                        color: cardColor,
                                        isSelected: style == candidate,
                                        isLocked: locked
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 0))

                    Text(style.blurb)
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    VStack(alignment: .leading, spacing: 8) {
                        Text("미리보기")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        EventCard(
                            content: previewContent,
                            style: style,
                            color: cardColor,
                            isExpanded: true,
                            tagsAreLinks: false
                        )
                        .allowsHitTesting(false)
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                    .listRowBackground(Palette.groupedBackground)
                }

                Section("사진") {
                    if let photoData, let image = CardPhotoCache.cached(photoData) ?? editorPhoto {
                        Color.clear
                            .frame(height: 180)
                            .overlay {
                                Image(platform: image)
                                    .resizable()
                                    .scaledToFill()
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .accessibilityElement()
                            .accessibilityLabel(Text("사진"))
                            .accessibilityAddTraits(.isImage)
                            .listRowInsets(EdgeInsets())
                    }

                    if precision == .day { dayPhotos }

                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label(directPickLabel, systemImage: "photo.on.rectangle")
                    }
                    .disabled(isLoadingPhoto)

                    if photoData != nil {
                        Button("사진 제거", role: .destructive) {
                            photoData = nil
                            pickerItem = nil
                        }
                    }
                }
                if event != nil {
                    Section {
                        Button("순간 삭제", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .dismissKeyboardOnScroll()
            .dismissesKeyboardOnOutsideTap(space: Self.space, isEditing: focused != nil) { focused = nil }
            .navigationTitle(event == nil ? String(localized: "순간 추가") : String(localized: "순간 수정"))
            .inlineNavigationTitle()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Label("취소", systemImage: "xmark") }
                        .titleOnlyOnMac()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Label("저장", systemImage: "checkmark") }
                        .titleOnlyOnMac()
                        .disabled(isLoadingPhoto)
                }
                #if os(iOS)
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("완료") { focused = nil }
                }
                #endif
            }
            .groupedForm()
            .onAppear {
                // 새 카드는 이 타임라인의 마지막 카드 디자인으로 시작한다. 그 디자인이 지금 칸에서 잠겼으면 기본으로.
                if !access.canPick(style, current: event?.style) { style = .classic }
            }
            .sheet(item: $wantedStyle, onDismiss: {
                // 방금 Plus 를 열었으면 고르려던 디자인을 바로 입힌다.
                if let pendingStyle, access.canPick(pendingStyle) { style = pendingStyle }
                pendingStyle = nil
            }) { _ in
                access.paywall(.cardStyles)
            }
            .sheet(isPresented: $showsPrecisionPaywall) { access.paywall(.datePrecision) }
            .onChange(of: date) { _, _ in finder.reset() }
            .task(id: photoData) {
                guard let photoData else { editorPhoto = nil; return }
                editorPhoto = await CardPhotoCache.load(photoData)
            }
            .task {
                if startsWithDayPhotos { await finder.find(on: date) }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task { await load(item) }
            }
            .confirmationDialog("이 순간을 삭제할까요?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("삭제", role: .destructive, action: delete)
            }
        }
        .editorSheetFrame(idealHeight: 700)
    }

    private var cardColor: Color {
        (timeline ?? event?.timeline)?.color ?? .accentColor
    }

    /// The draft as it would look on the timeline right now.
    private var previewContent: CardContent {
        var draft = tags
        if let pending = Tag.normalize(tagDraft),
           !draft.contains(where: { Tag.matches($0, pending) }) {
            draft.append(pending)
        }
        return CardContent(
            date: date,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            note: note.trimmingCharacters(in: .whitespacesAndNewlines),
            tags: draft,
            photoData: photoData,
            showsYear: true,
            precision: precision
        )
    }

    /// Tags already used elsewhere, so the same label doesn't get retyped three ways.
    private var suggestions: [String] {
        let alreadyOn = Set(tags.map { $0.lowercased() })
        var seen = Set<String>()
        var result: [String] = []
        for event in allEvents {
            for tag in event.tags {
                let key = tag.lowercased()
                guard !alreadyOn.contains(key), !seen.contains(key) else { continue }
                seen.insert(key)
                result.append(tag)
            }
        }
        return Array(result.prefix(12))
    }

    private func addDraftTag() {
        guard let tag = Tag.normalize(tagDraft) else { return }
        add(tag)
        tagDraft = ""
    }

    private func add(_ tag: String) {
        guard !tags.contains(where: { Tag.matches($0, tag) }) else { return }
        tags.append(tag)
    }

    /// 날짜를 어디까지 아는지. 잠긴 칸을 누르면 고르지 않고 페이월을 띄운다. 이미 그렇게 적은 순간은 그대로 고친다.
    private var precisionPicker: some View {
        Picker("날짜를 어디까지 아나요?", selection: Binding(get: { precision }, set: { wanted in
            if wanted == .day || wanted == event?.precision || access.allows(.datePrecision) {
                precision = wanted
            } else {
                showsPrecisionPaywall = true
            }
        })) {
            Text("날짜").tag(DatePrecision.day)
            Text("연월까지").tag(DatePrecision.month)
            Text("연도만").tag(DatePrecision.year)
        }
        .pickerStyle(.segmented)
    }

    private var directPickLabel: String {
        if isLoadingPhoto { return String(localized: "불러오는 중…") }
        return photoData == nil ? String(localized: "직접 찾기") : String(localized: "사진 바꾸기")
    }

    /// Offers the photos already sitting in the library for this card's date, then hands
    /// off to the full picker below.
    @ViewBuilder
    private var dayPhotos: some View {
        switch finder.state {
        case .idle:
            Button {
                Task { await finder.find(on: date) }
            } label: {
                Label("관련된 사진 찾기", systemImage: "sparkle.magnifyingglass")
            }
            .disabled(isLoadingPhoto)

        case .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text("\(date.nodeDateLabel)에 찍은 사진을 찾는 중…")
                    .foregroundStyle(.secondary)
            }

        case .denied:
            VStack(alignment: .leading, spacing: 8) {
                Text("사진 접근이 꺼져 있어 이 날 찍은 사진을 찾을 수 없어요.\n아래에서 직접 고를 수는 있어요.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Button("설정에서 허용", action: openPhotoPrivacySettings)
                .font(.footnote)
            }

        case .loaded(let photos):
            if photos.isEmpty {
                Text("\(date.nodeDateLabel)에 찍은 사진이 없어요.")
                    .font(.footnote)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(date.nodeDateLabel)에 찍은 사진 \(photos.count)장")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 4)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(photos) { photo in
                                Button {
                                    Task { await choose(photo) }
                                } label: {
                                    Image(platform: photo.thumbnail)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 78, height: 78)
                                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("이 사진 사용")
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .disabled(isLoadingPhoto)
                .listRowInsets(EdgeInsets(top: 10, leading: 12, bottom: 10, trailing: 0))
            }
        }
    }

    private func choose(_ photo: DayPhoto) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        if let data = await finder.photoData(for: photo) {
            photoData = data
            pickerItem = nil
        }
    }

    private func load(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        guard let raw = try? await item.loadTransferable(type: Data.self) else { return }
        let compressed = await Task.detached(priority: .userInitiated) {
            ImageCompressor.jpeg(from: raw)
        }.value
        if let compressed { photoData = compressed }
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        // A tag left sitting in the field is what the user meant to add.
        var finalTags = tags
        if let pending = Tag.normalize(tagDraft),
           !finalTags.contains(where: { Tag.matches($0, pending) }) {
            finalTags.append(pending)
        }

        let saved: TimelineEvent
        if let event {
            event.setDate(date, precision: precision)
            event.title = trimmedTitle
            event.note = trimmedNote
            event.tags = finalTags
            event.style = style
            event.photoData = photoData
            saved = event
        } else {
            guard let timeline else { return }
            saved = TimelineEvent(
                date: date,
                title: trimmedTitle,
                note: trimmedNote,
                tags: finalTags,
                style: style,
                photoData: photoData,
                precision: precision
            )
            timeline.add(saved)
        }
        try? context.save()
        if !finalTags.isEmpty { TagTimelineTip.hasTaggedEvent = true }
        AppActivity.eventSaved(event == nil)
        onFinish?(saved)
        dismiss()
    }

    private func delete() {
        guard let event else { return }
        context.delete(event)
        try? context.save()
        onFinish?(nil)
        dismiss()
    }
}
