import SwiftUI

struct GardenView: View {
    @Environment(Store.self) private var store
    private let plants = ["🌱", "🌿", "🌷", "🌼", "🪴", "🌻", "🍀", "🌳"]

    var body: some View {
        ZStack {
            MorningBackground()
            ScrollView {
                VStack(spacing: 20) {
                    Text("わたしの庭").font(.largeTitle.bold())
                    Text("これまでに \(store.doneCount) 回できました")
                    Text("お休みしても、庭は減りません。").font(.footnote)
                    Mebae(happy: store.doneCount > 0)
                    LazyVGrid(columns: Array(repeating: GridItem(), count: 5), spacing: 16) {
                        ForEach(0..<store.doneCount, id: \.self) { i in
                            Text(plants[i % plants.count]).font(.system(size: 44))
                        }
                    }
                }
                .foregroundStyle(.brown)
                .padding()
            }
        }
    }
}
