import Foundation
import WidgetKit

/// 홈 화면 위젯(YeoulWidget)이 그릴 마지막 순간. 앱이 앱 그룹에 적어 두고 위젯은 읽기만 한다 —
/// 위젯이 저장소를 열지 않으니 iCloud 동기화를 두 번 켤 일이 없다.
struct WidgetMoment: Codable, Equatable {
    static let group = "group.com.leeo.yeoul"
    private static let key = "widget.moment"
    /// 위젯을 누르면 여는 주소. 마지막 순간이 든 타임라인으로 간다.
    static let url = URL(string: "com.leeo.yeoul://latest")!

    let title: String
    let date: Date
    let timeline: String
    let colorHex: String

    static func load() -> WidgetMoment? {
        UserDefaults(suiteName: group)?.data(forKey: key).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }

    /// 바뀌었을 때만 적고 위젯을 다시 그리게 한다.
    static func save(_ moment: WidgetMoment?) {
        guard moment != load() else { return }
        UserDefaults(suiteName: group)?.set(moment.flatMap { try? JSONEncoder().encode($0) }, forKey: key)
        // 비전 프로는 26 부터 위젯이 있다
        if #available(visionOS 26.0, *) { WidgetCenter.shared.reloadAllTimelines() }
    }
}
