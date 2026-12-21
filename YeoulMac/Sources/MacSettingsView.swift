import SwiftUI
import LeeoKit

/// 맥의 설정 창. 요금제와 응원(요금제 → 내 회원 카드 → 응원 → 선물 · 구매 복원 · iCloud 동기화)과 개발자에게 닿는 길.
struct MacSettingsView: View {
    var body: some View {
        NavigationStack {
            Form {
                PlanSettingsSection {
                    LeeoTipJarLink<YeoulSpec>(tipJar: YeoulSpec.tipJar)
                    if let first = PurchaseManager.shared.store.gifts.first, let last = PurchaseManager.shared.store.gifts.last {
                        GiftLink(first: first, last: last, gifts: PurchaseManager.shared.store.gifts)
                    }
                }
                // 지난해 오늘 남긴 순간을 정한 시각에 — 무료 (→ Yeoul/ComebackReminder.swift)
                Section {
                    ComebackReminderRows(title: "지난해 오늘 알림")
                }
                Section("지원") {
                    LeeoSupportSection<YeoulSpec>()
                    // 앞으로 만들 기능 — 원본은 Yeoul/YeoulRoadmap.swift
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<YeoulSpec>() }
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 520, height: 560)
    }
}
