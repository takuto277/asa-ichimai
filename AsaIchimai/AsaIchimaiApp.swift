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
        .onChange(of: phase) { _, new in if new == .active { store.reload(); store.reschedule() } }
    }
}

private struct RootView: View {
    @Environment(AppStore.self) private var store
    @State private var tab = {
        #if DEBUG
        // 画面確認用: `-tab 1` で「1年」から始める
        return UserDefaults.standard.integer(forKey: "tab")
        #else
        return 0
        #endif
    }()

    var body: some View {
        TabView(selection: $tab) {
            Tab("きょう", systemImage: "sun.horizon.fill", value: 0) { TodayView() }
            Tab("1年", systemImage: "circle.hexagongrid.fill", value: 1) { YearView() }
        }
        .accessibilityHidden(store.guiding)
        .overlay { if store.guiding { GuideView().transition(.opacity) } }
        .alert("記録や設定を読み書きできませんでした", isPresented: Binding(
            get: { store.storageWarning }, set: { store.storageWarning = $0 })) {
            Button("もう一度試す") { store.retryStorage() }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text("元のデータは上書きしていません。もう一度試してください。")
        }
        #if DEBUG
        .overlay(alignment: .bottom) { SamplePanel() }
        #endif
    }
}
