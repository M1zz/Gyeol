#if DEBUG
import SwiftUI
import SwiftData
import ImageIO
import UniformTypeIdentifiers

/// Sample records for App Store / README screenshots. Launched with `-screenshots`, the app
/// opens this in-memory store instead of the real one, so nothing is written to disk or
/// iCloud. Photos are drawn here rather than bundled, so no real picture ships in the app.
@MainActor
enum SampleData {
    static let container: ModelContainer = {
        do {
            let container = try ModelContainer(
                for: Store.schema,
                configurations: ModelConfiguration(schema: Store.schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            )
            populate(container.mainContext)
            return container
        } catch {
            fatalError("샘플 저장소를 열지 못했습니다: \(error)")
        }
    }()

    private static func populate(_ context: ModelContext) {
        var order = 0
        func timeline(_ name: String, _ hex: String, tag: String? = nil) -> Timeline {
            order += 1
            let timeline = Timeline(name: name, colorHex: hex,
                                    createdAt: Date(timeIntervalSince1970: TimeInterval(order)), tagFilter: tag)
            context.insert(timeline)
            return timeline
        }
        @discardableResult
        func event(_ timeline: Timeline, _ y: Int, _ m: Int, _ d: Int, _ title: String,
                   note: String = "", tags: [String] = [], style: CardStyle = .classic,
                   scene: SampleScene? = nil) -> TimelineEvent {
            let date = Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
            let event = TimelineEvent(date: date, title: title, note: note, tags: tags,
                                      style: style, photoData: scene.flatMap(render))
            context.insert(event)
            timeline.add(event)
            return event
        }

        let child = timeline("하온이의 첫 해", "2E6B5E")
        let born = event(child, 2024, 3, 5, "세상에 온 날",
                         note: "새벽 네 시, 3.2kg. 울음소리가 생각보다 작았다.",
                         tags: ["처음"], style: .poster, scene: .dawn)
        event(child, 2024, 3, 8, "집에 온 날", note: "카시트에 앉히는 데만 이십 분.")
        let rolled = event(child, 2024, 6, 14, "처음 뒤집기",
                           note: "거실 매트 위에서 혼자 뒤집고는 스스로 놀랐다.",
                           tags: ["처음"], style: .film, scene: .meadow)
        event(child, 2024, 9, 2, "첫 이유식", note: "쌀미음 세 숟가락, 두 숟가락은 턱으로.",
              tags: ["처음"], style: .editorial, scene: .peach)
        let firstBirthday = event(child, 2025, 3, 5, "첫 돌",
                                  note: "돌잡이로 연필을 잡았다. 할머니가 제일 좋아하셨다.",
                                  tags: ["처음", "생일"], style: .poster, scene: .sunset)

        let trip = timeline("제주, 넷이서", "B3472B")
        let arrived = event(trip, 2025, 5, 1, "공항에서 바로 바다로",
                            note: "짐도 풀기 전에 협재부터.", tags: ["여행"], style: .film, scene: .sea)
        event(trip, 2025, 5, 3, "오름에 오른 날", note: "하온이는 아빠 등에서 잠들었다.",
              tags: ["여행"], scene: .meadow)
        event(trip, 2025, 5, 4, "돌아오는 비행기", tags: ["여행"], style: .editorial)

        let app = timeline("여울 만들기", "3A5BA0")
        event(app, 2025, 11, 2, "시간을 거리로 그리자", note: "3일과 5일은 3:5로.",
              tags: ["처음"], style: .editorial)
        event(app, 2026, 1, 20, "첫 빌드", note: "세로 타임라인이 처음으로 화면에 떴다.")
        event(app, 2026, 6, 10, "맥에서도", note: "iCloud로 같은 기록을 본다.", style: .film, scene: .night)

        let favorites = timeline("올해의 순간", "8A5A9E")
        favorites.isCollection = true
        favorites.collectedEvents = [born, rolled, firstBirthday, arrived]

        _ = timeline("처음", "C08A1E", tag: "처음")

        try? context.save()
    }

    private static func render(_ scene: SampleScene) -> Data? {
        let renderer = ImageRenderer(content: scene.body)
        renderer.scale = 1
        guard let image = renderer.cgImage else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? data as Data : nil
    }
}

/// A flat landscape illustration standing in for a photo.
enum SampleScene {
    case dawn, meadow, peach, sunset, sea, night

    private var colors: (sky: [Color], sun: Color, back: Color, front: Color) {
        switch self {
        case .dawn: ([Color(hex: "F6D6C4"), Color(hex: "E9A98B")], Color(hex: "FFF3E0"), Color(hex: "B98A8A"), Color(hex: "7E5A66"))
        case .meadow: ([Color(hex: "CFE6F2"), Color(hex: "EEF6F0")], Color(hex: "FFFBEA"), Color(hex: "9CC49A"), Color(hex: "5E9A6B"))
        case .peach: ([Color(hex: "FBE7D6"), Color(hex: "F4C9A8")], Color(hex: "FFFFFF"), Color(hex: "E3A77F"), Color(hex: "C9805E"))
        case .sunset: ([Color(hex: "3D3B6E"), Color(hex: "E7796A"), Color(hex: "F6C48B")], Color(hex: "FFE2A8"), Color(hex: "6B4A6E"), Color(hex: "2F2A48"))
        case .sea: ([Color(hex: "8EC8E8"), Color(hex: "D9EEF6")], Color(hex: "FFFFFF"), Color(hex: "3E8FB5"), Color(hex: "E8DCC0"))
        case .night: ([Color(hex: "0F1B33"), Color(hex: "2B3F6B")], Color(hex: "F2EBD3"), Color(hex: "1E2C4A"), Color(hex: "121C30"))
        }
    }

    var body: some View {
        let c = colors
        return ZStack {
            LinearGradient(colors: c.sky, startPoint: .top, endPoint: .bottom)
            Circle().fill(c.sun).frame(width: 150, height: 150).offset(x: 190, y: -80)
            Ellipse().fill(c.back).frame(width: 1500, height: 560).offset(x: -300, y: 330)
            Ellipse().fill(c.front).frame(width: 1400, height: 480).offset(x: 360, y: 390)
        }
        .frame(width: 900, height: 600)
        .clipped()
    }
}
#endif
