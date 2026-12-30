import SwiftUI

struct TodayView: View {
    @Environment(Store.self) private var store
    @State private var angle = 0.0

    var body: some View {
        ZStack {
            MorningBackground()
            VStack(spacing: 24) {
                Text("朝の一枚").font(.largeTitle.bold())
                Mebae(happy: store.today?.done == true)
                card
                    .frame(width: 280, height: 300)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0))
                button.controlSize(.large).buttonStyle(.borderedProminent)
            }
            .foregroundStyle(.brown)
            .padding()
        }
    }

    @ViewBuilder private var card: some View {
        if let entry = store.today {
            let card = Card.all[entry.cardID % Card.all.count]
            VStack(spacing: 18) {
                Text(card.emoji).font(.system(size: 72))
                Text(card.title).font(.title2.bold())
                Text(card.hint).font(.callout)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white, in: .rect(cornerRadius: 24))
            .shadow(color: .brown.opacity(0.2), radius: 10, y: 6)
        } else {
            RoundedRectangle(cornerRadius: 24).fill(.orange.gradient)
                .overlay { Image(systemName: "sun.max.fill").font(.system(size: 80)).foregroundStyle(.white) }
                .shadow(color: .brown.opacity(0.3), radius: 10, y: 6)
        }
    }

    @ViewBuilder private var button: some View {
        if let entry = store.today {
            if entry.done {
                Text("できました。庭に芽がふえたよ 🌱").font(.headline).frame(height: 50)
            } else {
                Button { withAnimation { store.complete() } } label: { Text("できた！").foregroundStyle(.white) }
            }
        } else {
            Button(action: flip) { Text("今日の一枚を引く").foregroundStyle(.white) }
        }
    }

    private func flip() {
        withAnimation(.easeIn(duration: 0.25)) { angle = 90 } completion: {
            store.draw()
            angle = -90
            withAnimation(.spring(duration: 0.5)) { angle = 0 }
        }
    }
}
