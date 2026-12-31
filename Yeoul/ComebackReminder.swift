import SwiftUI
import SwiftData
import UserNotifications

/// 지난해 오늘 남긴 순간으로 다시 부르는 알림 — 기기 안에서만 예약한다(서버 없음). 무료 기능이라 요금제 게이트가 없다.
/// 앞으로 90일 가운데 지난해들의 같은 날에 순간이 있는 날만, 정한 시각에 하루 하나씩 예약한다(60개까지, 64개 한도 안).
/// 앱이 뒤로 갈 때 · 설정이 바뀔 때 다시 채운다. 누르면 그 순간이 든 타임라인을 연다.
enum ComebackReminder {
    static let onKey = "comeback.on"
    /// 자정부터 센 분.
    static let timeKey = "comeback.minutes"
    static let defaultMinutes = 9 * 60
    static let horizon = 90
    static let limit = 60
    private static let idPrefix = "comeback.day."

    /// 켜져 있으면 지난해의 같은 날이 있는 날들을 다시 채우고, 꺼져 있으면 지운다.
    @MainActor static func refresh() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<limit).map { idPrefix + "\($0)" })
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: onKey) else { return }
        let minutes = defaults.object(forKey: timeKey) as? Int ?? defaultMinutes
        let calendar = AppLocale.calendar
        let events = ((try? EventEntityQuery.allEvents()) ?? []).filter { !$0.title.isEmpty && $0.precision == .day }   // 날짜를 모르는 순간은 "오늘" 이 아니다
        guard !events.isEmpty, var fire = OnThisDay.nextFire(after: .now, minutes: minutes, calendar: calendar) else { return }

        var n = 0
        for _ in 0..<horizon where n < limit {
            if let found = OnThisDay.memory(on: fire, among: events, date: \.date, calendar: calendar) {
                let content = UNMutableNotificationContent()
                content.title = String(localized: "\(found.years)년 전 오늘")
                content.body = found.item.title
                content.sound = .default
                content.userInfo = ["event": TimelineEntity.encode(found.item.persistentModelID)]
                let when = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: idPrefix + "\(n)", content: content,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
                n += 1
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: fire) else { break }
            fire = next
        }
    }
}

/// 알림을 누르면 그 순간이 든 타임라인을 연다. 앱이 앞에 있어도 배너를 보인다.
final class ComebackReminderDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ComebackReminderDelegate()

    /// `@MainActor` 가 없으면 끝났다는 답이 메인 밖에서 나가 UIKit 이 앱을 멈춘다(알림을 누르면 꺼짐).
    @MainActor
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let id = response.notification.request.content.userInfo["event"] as? String else { return }
        await MainActor.run {
            let event = try? EventEntityQuery.allEvents().first { TimelineEntity.encode($0.persistentModelID) == id }
            YeoulRouter.shared.timelineID = event?.timeline?.persistentModelID
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

/// 설정의 스위치 하나 + 시각. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
struct ComebackReminderRows: View {
    let title: LocalizedStringKey
    @AppStorage(ComebackReminder.onKey) private var on = false
    @AppStorage(ComebackReminder.timeKey) private var minutes = ComebackReminder.defaultMinutes
    @State private var denied = false
    @Environment(\.openURL) private var openURL

    /// 알림 권한을 켜는 곳: 아이폰은 이 앱의 설정, 맥은 시스템 설정의 알림.
    private var settingsURL: URL? {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #else
        URL(string: UIApplication.openSettingsURLString)
        #endif
    }

    var body: some View {
        Toggle(title, isOn: $on)
            .onChange(of: on) { _, isOn in
                guard isOn else { return ComebackReminder.refresh() }
                Task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])) ?? false
                    denied = !granted
                    if !granted { on = false }
                    ComebackReminder.refresh()
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                denied = on && status == .denied
            }
        if on {
            DatePicker("시간", selection: time, displayedComponents: .hourAndMinute)
        }
        if denied {
            Button("알림이 꺼져 있어요. 설정에서 켜 주세요.") {
                if let settingsURL { openURL(settingsURL) }
            }
            .font(.body)
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            ComebackReminder.refresh()
        }
    }
}
