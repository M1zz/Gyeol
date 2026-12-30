import Photos
import SwiftUI
import LeeoKit

/// 타임라인 옆으로 흐르는 그 시절 사진. 타임라인의 첫 순간부터 마지막 순간까지 찍은 사진을 시간 순으로 쥔다.
/// 사진 자체는 읽어 두지 않는다 — 화면에 선 칸만 그때 작은 그림을 불러온다.
@MainActor
final class PhotoFlow: ObservableObject {
    @Published private(set) var assets: [PHAsset] = []
    /// 사진 접근이 꺼져 있어 흘려 보낼 수 없었다.
    @Published var denied = false

    /// 이미 타임라인에 넣은 사진. 다시 흐르지 않게 이 기기에 적어 둔다.
    private static let addedKey = "photoFlow.addedAssets"
    private static let limit = 4000

    func load(in range: ClosedRange<Date>?) async {
        guard let range else {
            assets = []
            return
        }
        let status = await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { continuation.resume(returning: $0) }
        }
        guard status == .authorized || status == .limited else {
            assets = []
            denied = true
            return
        }
        let added = Set(UserDefaults.standard.stringArray(forKey: Self.addedKey) ?? [])
        let limit = Self.limit
        assets = await Task.detached(priority: .userInitiated) {
            Fetched(range: range, skipping: added, limit: limit)
        }.value.assets
    }

    func markAdded(_ asset: PHAsset) {
        assets.removeAll { $0.localIdentifier == asset.localIdentifier }
        var added = UserDefaults.standard.stringArray(forKey: Self.addedKey) ?? []
        added.append(asset.localIdentifier)
        UserDefaults.standard.set(added, forKey: Self.addedKey)
    }

    private struct Fetched: @unchecked Sendable {
        var assets: [PHAsset] = []

        init(range: ClosedRange<Date>, skipping added: Set<String>, limit: Int) {
            let options = PHFetchOptions()
            options.predicate = NSPredicate(
                format: "creationDate >= %@ AND creationDate <= %@",
                range.lowerBound as NSDate, range.upperBound as NSDate
            )
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
            options.fetchLimit = limit
            let result = PHAsset.fetchAssets(with: .image, options: options)
            var assets: [PHAsset] = []
            assets.reserveCapacity(result.count)
            result.enumerateObjects { asset, _, _ in
                if !added.contains(asset.localIdentifier) { assets.append(asset) }
            }
            self.assets = assets
        }
    }
}

extension PHAsset {
    var takenAt: Date { creationDate ?? .distantPast }

    /// 사진마다 늘 같은 작은 수. 겹쳐 선 사진의 기울기와 어긋남이 그릴 때마다 바뀌지 않게.
    var scatter: Int {
        localIdentifier.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF }
    }
}

/// 순간 둘 사이에 찍은 사진을 그 구간의 오른쪽 가장자리에 흐릿하게 겹쳐 세운다.
/// 살짝만 겹치게 몇 장만 찍은 차례대로 세우고, 더 있으면 아래 "다른 사진도 보기" 로 다음 묶음을 본다.
struct PhotoFlowStrip: View {
    let assets: ArraySlice<PHAsset>
    let height: CGFloat
    /// 최근 것부터 그리는 중이면 구간의 위쪽이 늦은 때다.
    let newestFirst: Bool
    var onPick: (PHAsset) -> Void

    /// 맥은 창이 넓어 사진이 카드에 겹치지 않고 오른쪽에 제 길을 받는다. 아이폰은 카드 끝에 겹쳐 화면 밖으로 걸친다.
    #if os(macOS)
    static let side: CGFloat = 80
    static let lane: CGFloat = 130
    private static let reach: CGFloat = 96
    #else
    static let side: CGFloat = 64
    static let lane: CGFloat = 0
    private static let reach: CGFloat = 20
    #endif

    /// 사진 한 장이 차지하는 높이. 칸보다 조금 작아 아래 사진이 살짝만 겹친다.
    private static let spacing: CGFloat = side * 0.8
    /// 한 구간에 한 번에 세우는 장 수.
    private static let most = 5
    private static let moreHeight: CGFloat = 44

    /// 사진이 이만큼 있는 구간이 가져야 할 높이. 구간이 이보다 짧으면 타임라인이 그만큼 벌려 준다.
    static func roomNeeded(for count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        return CGFloat(min(count, most)) * spacing + (count > most ? moreHeight : 0)
    }

    /// 지금 보이는 묶음. "다른 사진도 보기" 를 누를 때마다 다음 묶음으로 넘어가고, 다 돌면 처음으로 온다.
    @State private var page = 0

    private struct Ghost: Identifiable {
        let asset: PHAsset
        let y: CGFloat
        var id: String { asset.localIdentifier }
    }

    private var shownCount: Int { min(assets.count, Self.most) }

    /// 구간 전체에서 고르게 뽑아, 찍은 차례대로 같은 간격으로 세운다. 묶음마다 한 장씩 밀려 뽑힌다.
    private var ghosts: [Ghost] {
        let shown = shownCount
        guard shown > 0 else { return [] }
        let step = Double(assets.count) / Double(shown)
        let shift = page % Int(step.rounded(.up))
        let room = height - (assets.count > shown ? Self.moreHeight : 0)
        var seen = Set<String>()
        return (0..<shown).compactMap { slot in
            let index = min(assets.count - 1, Int(Double(slot) * step) + shift)
            let asset = assets[assets.startIndex + index]
            guard seen.insert(asset.localIdentifier).inserted else { return nil }
            let place = newestFirst ? shown - 1 - slot : slot
            return Ghost(asset: asset, y: (CGFloat(place) + 0.5) * room / CGFloat(shown))
        }
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ForEach(ghosts) { ghost in
                let scatter = ghost.asset.scatter
                GhostButton(asset: ghost.asset, side: Self.side) { onPick(ghost.asset) }
                .rotationEffect(.degrees(Double(scatter % 17) - 8))
                .offset(x: Self.reach + CGFloat(scatter % 15), y: ghost.y - Self.side / 2)
                .accessibilityLabel(Text(ghost.asset.takenAt.formatted(
                    Date.FormatStyle(locale: AppLocale.locale, calendar: AppLocale.calendar).year().month().day().hour().minute()
                )))
                .accessibilityAddTraits(.isImage)
            }
            if assets.count > shownCount {
                Button {
                    withAnimation(.snappy(duration: 0.3)) { page += 1 }
                } label: {
                    Label("다른 사진도 보기", systemImage: "arrow.triangle.2.circlepath")
                        .font(.body.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(.regularMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.separator))
                }
                .buttonStyle(.plain)
                // 이 구간에 사진이 얼마나 더 있는지는 읽어 주기만 한다 — 숫자만 보여서는 무엇인지 알 수 없었다.
                .accessibilityValue(Text(verbatim: "\(assets.count - shownCount)"))
                .offset(x: Self.lane, y: height - Self.moreHeight + 4)
            }
        }
    }
}

/// 겹쳐 선 사진 한 장. 평소엔 흐릿하고, 포인터를 올리면 그 사진만 또렷해진다.
private struct GhostButton: View {
    let asset: PHAsset
    let side: CGFloat
    var action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            LibraryThumb(asset: asset, side: side)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.18), radius: 5, y: 2)
                .opacity(isHovered ? 1 : 0.55)
                .blur(radius: isHovered ? 0 : 0.8)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .zIndex(isHovered ? 1 : 0)
    }
}

/// 누른 사진이 또렷해져 왼쪽으로 튀어나온 카드. 타임라인에 넣을지 여기서 정한다.
struct PhotoFlowCard: View {
    let asset: PHAsset
    let color: Color
    let isAdding: Bool
    var onAdd: () -> Void
    var onSkip: () -> Void

    private static let side: CGFloat = 280

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LibraryThumb(asset: asset, side: Self.side)
                .accessibilityLabel(Text("사진"))
                .accessibilityAddTraits(.isImage)
            Text(asset.takenAt.formatted(
                Date.FormatStyle(locale: AppLocale.locale, calendar: AppLocale.calendar).year().month().day().hour().minute()
            ))
            .font(.headline)
            .padding(.horizontal, 14)
            .padding(.top, 12)

            // 나란히 두면 긴 언어에서 글이 단어 중간에 끊긴다 — 위아래로 쌓아 폭을 다 쓴다.
            VStack(spacing: 8) {
                Button(action: onAdd) {
                    Text("타임라인에 넣기")
                        .opacity(isAdding ? 0 : 1)
                        .overlay { LeeoPhaseIcon(isAdding ? .loading : .idle) }
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(color)
                .keyboardShortcut(.defaultAction)
                Button(action: onSkip) {
                    Text("넘기기").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.rightArrow, modifiers: [])
            }
            .controlSize(.large)
            .disabled(isAdding)
            .padding(12)
        }
        .frame(width: Self.side)
        .background(Palette.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.3), radius: 24, y: 12)
    }
}

/// 사진 보관함의 사진 한 장을 정사각형 칸에 채운 것. 보일 때 불러오고, 지나가면 그만둔다.
struct LibraryThumb: View {
    let asset: PHAsset
    let side: CGFloat

    @State private var image: PlatformImage?
    @State private var request: PHImageRequestID?

    var body: some View {
        Color.secondary.opacity(0.15)
            .frame(width: side, height: side)
            .overlay {
                if let image {
                    Image(platform: image)
                        .resizable()
                        .scaledToFill()
                        .transition(.leeoBlur)
                }
            }
            .animation(.easeOut(duration: 0.35), value: image != nil)
            .clipped()
            .contentShape(Rectangle())
            .onAppear(perform: load)
            .onDisappear {
                if let request { PHImageManager.default().cancelImageRequest(request) }
                request = nil
            }
    }

    private func load() {
        guard image == nil, request == nil else { return }
        let options = PHImageRequestOptions()
        // 먼저 흐린 그림을 주고 곧 또렷한 그림으로 바꿔 준다.
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        request = PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: side * 3, height: side * 3),
            contentMode: .aspectFill,
            options: options
        ) { result, _ in
            // 비동기 요청의 결과는 메인에서 온다.
            if let result { image = result }
        }
    }
}
