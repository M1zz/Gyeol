import SwiftUI

/// A square in the "photos from that day" strip. It holds its full size before the image
/// arrives, so the strip never jumps while thumbnails load in.
struct DayPhotoCell: View {
    static let side: CGFloat = 96

    let photo: DayPhoto
    let thumbnail: PlatformImage?
    let isChosen: Bool
    let isLoading: Bool
    let tint: Color

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 12, style: .continuous) }

    var body: some View {
        DayPhotoPlaceholder()
            .overlay {
                if let thumbnail {
                    Image(platform: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if let takenAt = photo.takenAt, thumbnail != nil {
                    Text(takenAt.formatted(date: .omitted, time: .shortened))
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.6), radius: 2)
                        .padding(6)
                }
            }
            .overlay {
                if isLoading {
                    ZStack {
                        Color.black.opacity(0.3)
                        ProgressView().tint(.white)
                    }
                }
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(tint, lineWidth: isChosen ? 3 : 0) }
            .overlay(alignment: .topTrailing) {
                if isChosen {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 20))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, tint)
                        .padding(5)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .scaleEffect(isChosen ? 0.95 : 1)
            .animation(.easeOut(duration: 0.2), value: thumbnail != nil)
            .animation(.snappy(duration: 0.25), value: isChosen)
            .contentShape(shape)
            .accessibilityElement()
            .accessibilityLabel(accessibilityText)
            .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
    }

    private var accessibilityText: String {
        guard let takenAt = photo.takenAt else { return "사진" }
        return "\(takenAt.formatted(date: .omitted, time: .shortened))에 찍은 사진"
    }
}

/// The empty square a thumbnail fills, also shown on its own while the day is searched.
struct DayPhotoPlaceholder: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(Palette.separator.opacity(0.45))
            .frame(width: DayPhotoCell.side, height: DayPhotoCell.side)
    }
}
