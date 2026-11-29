import Foundation

/// 다른 앱(세끼 · 보태줘)이 넘긴 순간: `com.leeo.yeoul://handoff/moment?date=2026-11-30&title=…`.
/// 받은 값으로 바로 저장하지 않는다. 날짜와 제목을 채운 '순간 추가' 를 열 뿐이고, 저장은 사용자가 누른다.
/// 사진은 주소에 실을 수 없으니, 그날 사진 보관함에 있는 사진을 편집 화면이 바로 찾아 보여 준다.
struct MomentDraft: Equatable {
    let date: Date
    let title: String

    init?(url: URL) {
        guard url.scheme?.lowercased() == "com.leeo.yeoul", url.host == "handoff", url.path == "/moment",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems else { return nil }
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }

        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        // 날짜가 없거나 이상하면(형식 · 1970년 이전 · 내일보다 뒤) 넘겨받지 않는다.
        guard let text = value("date"), text.count == 10, let date = formatter.date(from: text),
              date.timeIntervalSince1970 >= 0, date < Date.now.addingTimeInterval(86_400) else { return nil }
        self.date = date
        title = String((value("title") ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
    }
}
