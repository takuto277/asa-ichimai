import SwiftUI

/// 選んだキャラ。ともした光の数で育ち、左右に揺れる。うれしいと跳ねて、明るく光る。
struct BuddyView: View {
    var growth: Growth
    var happy = false
    var size: CGFloat = 130
    /// 設定で見比べるときだけ、選んでいないキャラを出す。
    var kind: Buddy?
    /// 光が入った時刻。しばらく明るくなり、ぷるんと弾む。
    var lit = Date.distantPast
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let buddy = kind ?? store.buddy, stage = growth.stage
        let glow = stage == 0 ? 0 : happy || stage == Growth.last ? 0.85 : 0.15 + 0.4 * min(Double(growth.lights) / Double(Growth.steps.last!), 1)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let sway = sway(buddy, t)
            let since = reduceMotion ? 9 : max(timeline.date.timeIntervalSince(lit), 0)
            let flash = exp(-since * 3), bounce = exp(-since * 4.5) * cos(since * 17) * 0.2
            Image(buddy.image(stage)).resizable().scaledToFit()
                .brightness(flash * 0.45)
                .scaleEffect(x: 1 + bounce, y: sway.stretch - bounce * 0.7, anchor: .bottom)
                // だるまは底の丸みで、起き上がりこぼしのように揺れる
                .rotationEffect(.degrees(sway.angle), anchor: UnitPoint(x: 0.5, y: 0.95))
                .offset(x: sway.angle / 9 * size * 0.03, y: happy ? -size * 0.08 * abs(sin(t * 3.4)) : 0)
                .background {
                    let light = Color(red: 1, green: 0.8, blue: 0.4), power = min(glow * (0.9 + 0.1 * sin(t * 2.6)) + flash, 1)
                    RadialGradient(stops: [.init(color: light.opacity(power), location: 0), .init(color: light.opacity(power * 0.55), location: 0.5),
                                           .init(color: light.opacity(power * 0.12), location: 0.82), .init(color: light.opacity(0), location: 1)],
                                   center: .center, startRadius: 0, endRadius: size * 0.68)
                        .frame(width: size * 1.4, height: size * 1.4)
                }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func sway(_ buddy: Buddy, _ t: Double) -> (angle: Double, stretch: Double) {
        switch buddy {
        case .daruma: (sin(t * 2.3) * 9, 1)
        case .light: (sin(t * 1.9) * 7 + sin(t * 4.7) * 1.5, 1 + sin(t * 3.1) * 0.025)
        case .owl: (sin(t * 1.6) * 7, 1 + sin(t * 3.2) * 0.012)
        }
    }
}
