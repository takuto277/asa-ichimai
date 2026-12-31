import SwiftUI

/// 画面の中の場所を覚えておく箱。スクロールのたびに画面を描き直さないよう、監視はしない。
final class Place { var point: CGPoint? }

extension View {
    /// 自分の中心(画面全体の座標)を、いつも最新にして覚える。
    func tracked(_ place: Place) -> some View {
        onGeometryChange(for: CGPoint.self) { let f = $0.frame(in: .global); return CGPoint(x: f.midX, y: f.midY) } action: { place.point = $0 }
    }
}

/// 「できた」から、キャラへ飛んでいく光。
struct Flight: Identifiable {
    static let time = 0.7, after = 0.7
    let id = UUID()
    let from: CGPoint
    private let clock = Clock()

    /// 描いたコマの分だけ進む時計。画面が一瞬止まっても、光の途中が飛ばない。
    private final class Clock { var last: Date?, elapsed = 0.0 }

    func elapsed(at date: Date) -> Double {
        clock.elapsed += min(max(date.timeIntervalSince(clock.last ?? date), 0), 0.05)
        clock.last = date
        return clock.elapsed
    }
}

/// 飛んでいる光と、キャラに入った瞬間の輪と火花。
struct Flights: View {
    var flights: [Flight]
    var target: Place
    /// キャラに入った光と、消えるところまで終わった光。
    var landed: (Flight.ID) -> Void
    var ended: (Flight.ID) -> Void

    var body: some View {
        GeometryReader { geo in
            let corner = geo.frame(in: .global).origin
            TimelineView(.animation) { timeline in
                let times = flights.map { (flight: $0, t: $0.elapsed(at: timeline.date)) }
                Canvas { context, _ in
                    guard let goal = target.point else { return }
                    context.translateBy(x: -corner.x, y: -corner.y)
                    context.blendMode = .plusLighter
                    for (flight, t) in times {
                        if t < Flight.time { fly(context, flight.from, goal, t / Flight.time) } else { land(context, goal, (t - Flight.time) / Flight.after) }
                    }
                }
                .onChange(of: times.filter { $0.t >= Flight.time }.map(\.flight.id)) { old, new in
                    new.filter { !old.contains($0) }.forEach(landed)
                }
                .onChange(of: times.filter { $0.t >= Flight.time + Flight.after }.map(\.flight.id)) { _, new in new.forEach(ended) }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func fly(_ context: GraphicsContext, _ a: CGPoint, _ b: CGPoint, _ t: Double) {
        // 左へふくらむ弧。はじめはふわっと、最後は吸いこまれるように速く
        let c = CGPoint(x: min(a.x, b.x) - 150, y: min(a.y, b.y) + abs(a.y - b.y) * 0.45)
        for i in stride(from: 16, through: 0, by: -1) {
            let u = pow(max(t - Double(i) * 0.016, 0), 1.7), v = 1 - u
            let p = CGPoint(x: v * v * a.x + 2 * v * u * c.x + u * u * b.x, y: v * v * a.y + 2 * v * u * c.y + u * u * b.y)
            let tail = 1 - Double(i) / 17
            glow(context, p, radius: 7 + 23 * tail * min(t * 5, 1), power: tail * tail * 0.75)
        }
    }

    private func land(_ context: GraphicsContext, _ p: CGPoint, _ u: Double) {
        guard u < 1 else { return }
        let out = 1 - pow(1 - u, 3)
        glow(context, p, radius: 60 + 50 * out, power: pow(1 - u, 2) * 0.9)
        let r = 24 + 62 * out
        context.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                       with: .color(Color(red: 1, green: 0.9, blue: 0.6).opacity(0.9 * (1 - u))), lineWidth: 5 * (1 - u) + 0.5)
        for i in 0..<12 {
            let angle = Double(i) / 12 * 2 * .pi + 0.2, far = 40 + (i % 2 == 0 ? 62.0 : 38) * out
            glow(context, CGPoint(x: p.x + cos(angle) * far, y: p.y + sin(angle) * far), radius: 9 * (1 - u) + 1, power: 1 - u)
        }
    }

    private func glow(_ context: GraphicsContext, _ p: CGPoint, radius r: Double, power: Double) {
        let gold = Color(red: 1, green: 0.78, blue: 0.35)
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(power), location: 0), .init(color: gold.opacity(power * 0.8), location: 0.3),
                                                            .init(color: gold.opacity(0), location: 1)]), center: p, startRadius: 0, endRadius: r))
    }
}
