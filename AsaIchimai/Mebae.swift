import SwiftUI

/// このアプリのオリジナルキャラ「めばえ」。呼吸とまばたきをする。
struct Mebae: View {
    var happy = false
    var size: CGFloat = 130
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let breath = sin(t * 2) * 0.02
            let blink = !happy && t.truncatingRemainder(dividingBy: 4.2) < 0.14
            ZStack {
                Ellipse().fill(Color(red: 0.45, green: 0.82, blue: 0.5).gradient).frame(width: 34, height: 18)
                    .rotationEffect(.degrees(-30 + sin(t * 1.6) * 8), anchor: .leading).offset(x: 10, y: -52)
                UnevenRoundedRectangle(topLeadingRadius: 55, bottomLeadingRadius: 30,
                                       bottomTrailingRadius: 30, topTrailingRadius: 55)
                    .fill(LinearGradient(colors: [.white, Color(red: 1, green: 0.93, blue: 0.9)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 110, height: 90)
                HStack(spacing: 46) { cheek; cheek }.offset(y: 8)
                HStack(spacing: 30) { eye(blink); eye(blink) }.offset(y: -6)
                Capsule().fill(.brown).frame(width: happy ? 20 : 10, height: happy ? 8 : 4).offset(y: 14)
            }
            .frame(width: 130, height: 130)
            .scaleEffect(x: 1 + breath, y: 1 - breath, anchor: .bottom)
            .offset(y: happy ? -abs(sin(t * 4)) * 8 : 0)
        }
        .scaleEffect(size / 130)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var cheek: some View { Ellipse().fill(.pink.opacity(0.35)).frame(width: 14, height: 8) }
    private func eye(_ blink: Bool) -> some View {
        Capsule().fill(.brown).frame(width: 9, height: happy ? 4 : blink ? 1.5 : 11)
    }
}
