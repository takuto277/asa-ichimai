import SwiftUI

/// このアプリのオリジナルキャラ「めばえ」。背景のテーマに合わせて着替える。ふわふわ浮いて、うれしいと跳ねる。
struct Mebae: View {
    var happy = false
    var size: CGFloat = 130
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let outfit = (store.settings.theme ?? .auto).current.theme.mascot
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let hop = abs(sin(t * 3.4))
            Image(outfit).resizable().scaledToFit()
                .scaleEffect(x: 1 + sin(t * 2) * 0.015, y: 1 - sin(t * 2) * 0.02, anchor: .bottom)
                .rotationEffect(.degrees(sin(t * 1.3) * 3), anchor: .bottom)
                .offset(y: size * (happy ? -0.09 * hop : 0.03 * sin(t * 1.5)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
