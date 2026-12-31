import SwiftUI

@main
struct AsaIchimaiApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @Environment(\.scenePhase) private var phase
    @State private var store = AppStore.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(.white)
        }
        .onChange(of: phase) { _, new in if new == .active { Reminder.reschedule(store) } }
    }
}

private struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var showsYear = false

    var body: some View {
        ZStack {
            Scenery(flowers: store.flowers, paused: store.covered)
            Color.black.opacity(showsYear ? 0.3 : 0).ignoresSafeArea()
            if showsYear {
                YearView().transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                TodayView().transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .foregroundStyle(.white)
        .safeAreaInset(edge: .bottom) { switcher }
    }

    private var switcher: some View {
        HStack(spacing: 4) {
            tab("きょう", "sun.horizon.fill", false)
            tab("1年", "circle.hexagongrid.fill", true)
        }
        .padding(5).glass(30).padding(.bottom, 4)
    }

    private func tab(_ title: String, _ icon: String, _ year: Bool) -> some View {
        Button { withAnimation(.spring(duration: 0.5, bounce: 0.2)) { showsYear = year } } label: {
            Label(title, systemImage: icon).font(.subheadline.bold())
                .frame(width: 118, height: 46)
                .background(.white.opacity(showsYear == year ? 0.25 : 0), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(showsYear == year ? .isSelected : [])
    }
}
