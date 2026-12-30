import SwiftUI

@main
struct AsaIchimaiApp: App {
    @State private var store = Store()

    var body: some Scene {
        WindowGroup {
            TabView {
                Tab("今日の一枚", systemImage: "sun.max.fill") { TodayView() }
                Tab("わたしの庭", systemImage: "leaf.fill") { GardenView() }
                Tab("手放す", systemImage: "wind") { LetGoView() }
            }
            .tint(.orange)
            .environment(store)
            .preferredColorScheme(.light)
        }
    }
}
