import SwiftUI

/// The floating '사건 추가' capsule at the bottom of iOS screens. The Mac puts the same
/// action in the toolbar instead.
struct AddEventButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("사건 추가", systemImage: "plus")
                .font(.body.weight(.semibold))
                .padding(.horizontal, 22).padding(.vertical, 13)
                .background(Color.primary, in: Capsule())
                .foregroundStyle(Palette.pageBackground)
        }
        .padding(.bottom, 8)
    }
}
