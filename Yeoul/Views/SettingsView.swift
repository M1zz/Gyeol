import SwiftUI
import LeeoKit

/// 설정 — 요금제, 사용법 다시 보기와 개발자에게 닿는 길(앱 안 피드백 · 리뷰).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showingOnboarding = false

    var body: some View {
        NavigationStack {
            List {
                // 요금제와 응원: 지금 쓰는 칸 · 요금제 · 평생으로 바꾸기, 응원 · 선물, 구매 복원.
                // 그 아래 iCloud 동기화 (→ Store/PlanSettingsSection.swift)
                PlanSettingsSection {
                    LeeoTipJarLink<YeoulSpec>(tipJar: YeoulSpec.tipJar)
                    if let first = PurchaseManager.shared.store.gifts.first, let last = PurchaseManager.shared.store.gifts.last {
                        GiftLink(first: first, last: last, gifts: PurchaseManager.shared.store.gifts)
                    }
                }

                // 지난해 오늘 남긴 순간을 정한 시각에 — 무료 (→ ComebackReminder.swift)
                Section {
                    ComebackReminderRows(title: "지난해 오늘 알림")
                }

                Section {
                    Button {
                        showingOnboarding = true
                    } label: {
                        Label("여울 사용법", systemImage: "book")
                    }
                }

                Section {
                    // 앞으로 만들 기능 — 원본은 YeoulRoadmap.swift
                    NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                    // 앱 안 피드백 · 보낸 의견의 답장 · 리뷰 남기기 · 개인정보 처리방침 · 지원 페이지 · 버전
                    LeeoSupportSection<YeoulSpec>()
                    LeeoShareAppLink<YeoulSpec>()
                } header: {
                    Text("지원")
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Label("완료", systemImage: "checkmark") }
                }
            }
            .sheet(isPresented: $showingOnboarding) {
                YeoulOnboardingView()
            }
        }
    }
}

#Preview {
    SettingsView()
}

// MARK: - 선물하기

/// 설정 ▸ 선물하기. 들어가면 칸 · 기간(Plus · Pro 1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 선물 화면 문구는 LeeoKit 카탈로그(`LeeoGiftText`)에 있다. 설정 줄 "선물하기" 만 앱 카탈로그에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<YeoulSpec>(gifts: senders, showsRedeemLink: false,
                                              onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<YeoulSpec>(initialType: .bug,
                                                        extraInfo: gifts.flatMap(\.supportLines),
                                                        initialCategory: .purchase)
                        }
                    }
            } label: {
                Label("선물하기", systemImage: "gift")
            }
        }
    }
}
