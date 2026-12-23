import SwiftUI

/// What a card draws, as plain values — so the editor can preview a draft that hasn't
/// been saved yet, and the card views stay independent of SwiftData.
struct CardContent {
    var date: Date
    var title: String
    var note: String
    var tags: [String] = []
    var photoData: Data?
    var showsYear: Bool = false
    var precision: DatePrecision = .day

    var displayTitle: String { title.isEmpty ? String(localized: "제목 없음") : title }
    var hasTitle: Bool { !title.isEmpty }
    /// 풀어 둔 사진. `EventCard` 가 메인 밖에서 풀어 채운다 (→ CardPhotoCache).
    var image: PlatformImage?
}

struct EventCard: View {
    let content: CardContent
    let style: CardStyle
    let color: Color
    let isExpanded: Bool
    /// Off for the editor preview, where there is no navigation stack to push onto.
    var tagsAreLinks: Bool = true
    var onEdit: (() -> Void)?

    /// 방금 메인 밖에서 푼 사진. 캐시에 없을 때만 쓰고, 이것이 바뀌면 카드가 다시 그려진다.
    @State private var decodedPhoto: PlatformImage?

    var body: some View {
        cardForStyle(content: contentWithPhoto)
            .task(id: content.photoData) {
                guard let data = content.photoData else { decodedPhoto = nil; return }
                decodedPhoto = await CardPhotoCache.load(data)
            }
    }

    private var contentWithPhoto: CardContent {
        var content = content
        if let data = content.photoData {
            content.image = CardPhotoCache.cached(data) ?? decodedPhoto
        }
        return content
    }

    @ViewBuilder
    private func cardForStyle(content: CardContent) -> some View {
        switch style {
        case .classic:
            ClassicCard(content: content, color: color, isExpanded: isExpanded,
                        tagsAreLinks: tagsAreLinks, onEdit: onEdit)
        case .poster:
            PosterCard(content: content, color: color, isExpanded: isExpanded,
                       tagsAreLinks: tagsAreLinks, onEdit: onEdit)
        case .film:
            FilmCard(content: content, color: color, isExpanded: isExpanded,
                     tagsAreLinks: tagsAreLinks, onEdit: onEdit)
        case .editorial:
            EditorialCard(content: content, color: color, isExpanded: isExpanded,
                          tagsAreLinks: tagsAreLinks, onEdit: onEdit)
        }
    }
}

// MARK: - Shared surface

private struct CardSurface: ViewModifier {
    let isExpanded: Bool
    let color: Color
    var filled: Bool = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        content
            .background(filled ? Palette.cardSurface : Color.clear)
            .clipShape(shape)
            .overlay(shape.strokeBorder(isExpanded ? color.opacity(0.45) : .clear, lineWidth: 1.5))
            .shadow(color: .black.opacity(isExpanded ? 0.10 : 0.04),
                    radius: isExpanded ? 14 : 5,
                    y: isExpanded ? 7 : 2)
    }
}

private extension View {
    func cardSurface(isExpanded: Bool, color: Color, filled: Bool = true) -> some View {
        modifier(CardSurface(isExpanded: isExpanded, color: color, filled: filled))
    }
}

private struct CardEditButton: View {
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("수정", systemImage: "pencil")
        }
        .font(.footnote.weight(.medium))
        .buttonStyle(.bordered)
        .tint(tint)
    }
}

/// Photo that fills a fixed box without letting its intrinsic size widen the card.
private struct PhotoBox: View {
    let image: PlatformImage
    var width: CGFloat?
    let height: CGFloat
    var cornerRadius: CGFloat = 12

    var body: some View {
        Color.clear
            .frame(width: width, height: height)
            .frame(maxWidth: width == nil ? .infinity : nil)
            .overlay {
                Image(platform: image)
                    .resizable()
                    .scaledToFill()
            }
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - 기본

private struct ClassicCard: View {
    let content: CardContent
    let color: Color
    let isExpanded: Bool
    let tagsAreLinks: Bool
    var onEdit: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                if content.showsYear, content.precision != .year {
                    Text(content.date.yearLabel)
                        .scaledFont(12, weight: .semibold, design: .serif, relativeTo: .caption)
                        .foregroundStyle(color)
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(content.date.nodeLabel(content.precision))
                        .scaledFont(14, design: .serif, relativeTo: .subheadline)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    if !isExpanded, content.photoData != nil {
                        Image(systemName: "photo")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .accessibilityLabel(Text("사진"))
                    }
                }
                Text(content.displayTitle)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(content.hasTitle ? .primary : .tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if !isExpanded, !content.note.isEmpty {
                    Text(content.note)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if !content.tags.isEmpty {
                    TagLinkRow(tags: content.tags, tint: color, isInteractive: tagsAreLinks)
                        .padding(.top, 2)
                }
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    if let image = content.image {
                        PhotoBox(image: image, height: 220)
                    }
                    if !content.note.isEmpty {
                        Text(content.note)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineSpacing(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if let onEdit { CardEditButton(tint: color, action: onEdit) }
                }
                .transition(.opacity)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(isExpanded: isExpanded, color: color)
    }
}

// MARK: - 포스터

private struct PosterCard: View {
    let content: CardContent
    let color: Color
    let isExpanded: Bool
    let tagsAreLinks: Bool
    var onEdit: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(dateLine)
                .scaledFont(11, weight: .semibold, design: .rounded, relativeTo: .caption2)
                .tracking(1.6)
                .foregroundStyle(.white.opacity(0.85))
            Text(content.displayTitle)
                .scaledFont(isExpanded ? 30 : 22, weight: .bold, design: .serif, relativeTo: .title)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            if isExpanded, !content.note.isEmpty {
                Text(content.note)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
                    .lineSpacing(4)
                    .transition(.opacity)
            }
            if !content.tags.isEmpty {
                TagLinkRow(tags: content.tags, tint: .white,
                           chipStyle: .material, isInteractive: tagsAreLinks)
            }
            if isExpanded, let onEdit {
                CardEditButton(tint: .white, action: onEdit)
                    .padding(.top, 2)
                    .transition(.opacity)
            }
        }
        .padding(16)
        // Reserved space above the text is what the photo shows through.
        .padding(.top, isExpanded ? 190 : 78)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { backdrop }
        .cardSurface(isExpanded: isExpanded, color: color, filled: false)
    }

    private var backdrop: some View {
        ZStack {
            if let image = content.image {
                Image(platform: image)
                    .resizable()
                    .scaledToFill()
            } else {
                LinearGradient(
                    colors: [color, color.opacity(0.45)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
            LinearGradient(
                colors: [.black.opacity(0.10), .black.opacity(0.35), .black.opacity(0.80)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    private var dateLine: String {
        (content.showsYear || isExpanded) && content.precision != .year
            ? "\(content.date.yearLabel) · \(content.date.nodeLabel(content.precision))"
            : content.date.nodeLabel(content.precision)
    }
}

// MARK: - 필름

private struct FilmCard: View {
    let content: CardContent
    let color: Color
    let isExpanded: Bool
    let tagsAreLinks: Bool
    var onEdit: (() -> Void)?

    /// 타자기 같은 고정폭 글꼴. 아랍 글자는 그 글꼴에 없어 이어지지 않으므로 기본 글꼴로 쓴다.
    private func typewriter(_ text: String) -> Font.Design {
        text.hasArabicScript ? .default : .monospaced
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let image = content.image {
                PhotoBox(image: image, height: isExpanded ? 230 : 128, cornerRadius: 3)
            } else {
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .strokeBorder(Palette.separator, style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .frame(height: isExpanded ? 150 : 84)
                    .frame(maxWidth: .infinity)
                    .overlay {
                        Image(systemName: "camera")
                            .font(.title3)
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
            }

            VStack(alignment: .leading, spacing: 7) {
                Text(content.date.stampLabel(content.precision))
                    .scaledFont(11, design: .monospaced, relativeTo: .caption2)
                    .foregroundStyle(color)
                Text(content.displayTitle)
                    .scaledFont(16, weight: .semibold, design: typewriter(content.displayTitle), relativeTo: .headline)
                    .foregroundStyle(content.hasTitle ? .primary : .tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if !content.note.isEmpty {
                    Text(content.note)
                        .scaledFont(12.5, design: typewriter(content.note), relativeTo: .footnote)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                        .lineLimit(isExpanded ? nil : 1)
                }
                if !content.tags.isEmpty {
                    TagLinkRow(tags: content.tags, tint: color, isInteractive: tagsAreLinks)
                        .padding(.top, 1)
                }
                if isExpanded, let onEdit {
                    CardEditButton(tint: color, action: onEdit)
                        .transition(.opacity)
                }
            }
        }
        .padding(12)
        // A print's matte is deeper along the bottom edge.
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(isExpanded: isExpanded, color: color)
    }
}

// MARK: - 여백

private struct EditorialCard: View {
    let content: CardContent
    let color: Color
    let isExpanded: Bool
    let tagsAreLinks: Bool
    var onEdit: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(content.precision == .day ? content.date.dayNumber : content.date.nodeLabel(content.precision))
                        .scaledFont(isExpanded ? 52 : 38, design: .serif, relativeTo: .largeTitle)
                        .monospacedDigit()
                        .foregroundStyle(color)
                    VStack(alignment: .leading, spacing: 1) {
                        if content.precision == .day {
                            Text(content.date.monthLabel)
                                .scaledFont(13, design: .serif, relativeTo: .footnote)
                        }
                        if content.precision != .year {
                            Text(content.date.yearLabel)
                                .scaledFont(11, design: .serif, relativeTo: .caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Rectangle()
                    .fill(color.opacity(0.25))
                    .frame(height: 1)
                    .accessibilityHidden(true)

                Text(content.displayTitle)
                    .scaledFont(isExpanded ? 22 : 17, weight: .semibold, design: .serif, relativeTo: .title3)
                    .foregroundStyle(content.hasTitle ? .primary : .tertiary)
                    .fixedSize(horizontal: false, vertical: true)

                if !content.note.isEmpty {
                    Text(content.note)
                        .scaledFont(14, design: .serif, relativeTo: .subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(6)
                        .lineLimit(isExpanded ? nil : 1)
                }
                if !content.tags.isEmpty {
                    TagLinkRow(tags: content.tags, tint: color, isInteractive: tagsAreLinks)
                }
                if isExpanded, let onEdit {
                    CardEditButton(tint: color, action: onEdit)
                        .transition(.opacity)
                }
            }

            if let image = content.image {
                PhotoBox(
                    image: image,
                    width: isExpanded ? 92 : 58,
                    height: isExpanded ? 116 : 58,
                    cornerRadius: 8
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface(isExpanded: isExpanded, color: color)
    }
}

// MARK: - Picker

/// A miniature schematic of each style, so the choice reads at a glance in the editor.
struct CardStyleSwatch: View {
    let style: CardStyle
    let color: Color
    let isSelected: Bool
    /// 지금 칸에서 고를 수 없는 디자인 — 자물쇠를 얹고, 누르면 페이월이 뜬다.
    var isLocked = false

    var body: some View {
        VStack(spacing: 6) {
            schematic
                .frame(width: 68, height: 84)
                .background(Palette.cardSurface)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isSelected ? color : Palette.separator,
                                      lineWidth: isSelected ? 2 : 1)
                }
                .overlay(alignment: .topTrailing) {
                    if isLocked {
                        PlanLockBadge()
                            .padding(5)
                            .background(.thinMaterial, in: Circle())
                            .padding(4)
                    }
                }
            Text(style.label)
                .font(.caption2.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? color : .secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isLocked ? Text("\(style.label) 디자인, 잠김") : Text("\(style.label) 디자인"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var schematic: some View {
        switch style {
        case .classic:
            VStack(alignment: .leading, spacing: 4) {
                bar(20, 3, 0.35)
                bar(42, 6, 0.8)
                bar(34, 3, 0.3)
                block(height: 26)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

        case .poster:
            ZStack(alignment: .bottomLeading) {
                LinearGradient(colors: [color.opacity(0.85), color.opacity(0.3)],
                               startPoint: .top, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 3) {
                    bar(16, 3, 0.9, tint: .white)
                    bar(44, 7, 1, tint: .white)
                }
                .padding(8)
            }

        case .film:
            VStack(alignment: .leading, spacing: 6) {
                block(height: 34)
                bar(16, 3, 0.4)
                bar(40, 5, 0.75)
            }
            .padding(7)
            .padding(.bottom, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

        case .editorial:
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("5")
                        .font(.system(size: 24, design: .serif))
                        .foregroundStyle(color)
                    Rectangle().fill(color.opacity(0.3)).frame(width: 34, height: 1)
                    bar(32, 5, 0.75)
                    bar(24, 3, 0.3)
                }
                RoundedRectangle(cornerRadius: 3)
                    .fill(Palette.faintLabel.opacity(0.45))
                    .frame(width: 13, height: 17)
            }
            .padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private func bar(_ width: CGFloat, _ height: CGFloat, _ opacity: Double,
                     tint: Color = .primary) -> some View {
        Capsule().fill(tint.opacity(opacity)).frame(width: width, height: height)
    }

    private func block(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 3)
            .fill(Palette.faintLabel.opacity(0.45))
            .frame(height: height)
            .frame(maxWidth: .infinity)
    }
}
