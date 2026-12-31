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
                .tint(.coral)
        }
        .onChange(of: phase) { _, new in if new == .active { Reminder.reschedule(store) } }
    }
}

private struct RootView: View {
    var body: some View {
        TabView {
            Tab("きょう", systemImage: "sun.horizon.fill") { TodayView() }
            Tab("1年", systemImage: "circle.hexagongrid.fill") { YearView() }
        }
    }
}
