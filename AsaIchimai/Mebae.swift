import SwiftUI

/// このアプリのオリジナルキャラ「めばえ」。ふわふわ浮いて、うれしいと跳ねる。
struct Mebae: View {
    var happy = false
    var size: CGFloat = 130
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let hop = abs(sin(t * 3.4))
            Image("mebae").resizable().scaledToFit()
                .scaleEffect(x: 1 + sin(t * 2) * 0.015, y: 1 - sin(t * 2) * 0.02, anchor: .bottom)
                .rotationEffect(.degrees(sin(t * 1.3) * 3), anchor: .bottom)
                .offset(y: size * (happy ? -0.09 * hop : 0.03 * sin(t * 1.5)))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
