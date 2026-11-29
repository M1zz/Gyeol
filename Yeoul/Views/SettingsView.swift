import SwiftUI
import LeeoKit

/// 설정 — 요금제, 사용법 다시 보기와 개발자에게 닿는 길(앱 안 피드백 · 리뷰).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showingOnboarding = false

    var body: some View {
        NavigationStack {
            List {
                // 지금 쓰는 칸 · 요금제 · 평생으로 바꾸기 · 구매 복원 · iCloud 동기화 (→ Store/PlanSettingsSection.swift)
                PlanSettingsSection()

                Section {
                    Button {
                        showingOnboarding = true
                    } label: {
                        Label("여울 사용법", systemImage: "book")
                    }
                } footer: {
                    Text("처음 열었을 때 보았던 안내를 다시 볼 수 있어요.")
                }

                Section {
                    // 앞으로 만들 기능 — 원본은 YeoulRoadmap.swift
                    NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                    // 앱 안 피드백 · 보낸 의견의 답장 · 리뷰 남기기 · 개인정보 처리방침 · 지원 페이지 · 버전
                    LeeoSupportSection<YeoulSpec>()
                    LeeoShareAppLink<YeoulSpec>()
                    LeeoTipJarLink<YeoulSpec>(tipJar: YeoulSpec.tipJar)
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
