import SwiftUI

/// 背景のテーマ。「おまかせ」は時刻で切り替わる。
enum Theme: String, Codable, CaseIterable {
    case auto = "おまかせ", dawn = "初日の出", night = "新年の夜"

    var isNight: Bool {
        switch self {
        case .auto: !(5..<17).contains(cal.component(.hour, from: .now))
        case .dawn: false
        case .night: true
        }
    }
}

/// 生成画像の景色に、光の粒と花びらを浮かべる。できた回数だけ梅の花が増える。
struct Scenery: View {
    var flowers: Int
    var paused = false
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drifting = false

    private static let red = Color(red: 0.93, green: 0.22, blue: 0.25)
    private static let gold = Color(red: 1, green: 0.86, blue: 0.5)

    var body: some View {
        let night = (store.settings.theme ?? .auto).isNight
        Color.clear
            .overlay(alignment: .bottom) {
                Image(night ? "night" : "dawn").resizable().scaledToFill()
                    .scaleEffect(drifting ? 1.09 : 1.02, anchor: .bottom)
                    .id(night).transition(.opacity)
            }
            .overlay {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || paused)) { timeline in
                    Canvas { context, size in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        if night { stars(&context, size, t) }
                        glows(&context, size, t, night)
                        blossoms(&context, size, t)
                    }
                }
            }
            .clipped()
            .animation(.easeInOut(duration: 0.8), value: night)
            .ignoresSafeArea()
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 16).repeatForever(autoreverses: true)) { drifting = true }
            }
            .accessibilityHidden(true)
    }

    private func dot(_ c: inout GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ s: GraphicsContext.Shading) {
        c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: s)
    }

    private func stars(_ c: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        for i in 0..<60 {
            let a = 0.2 + 0.7 * abs(sin(t * (0.3 + noise(i + 70)) + Double(i)))
            dot(&c, noise(i) * size.width, noise(i + 500) * size.height * 0.5, 0.6 + noise(i + 900) * 1.1, .color(.white.opacity(a)))
        }
    }

    /// 下から上へ、ふわふわ昇る金色の光。大きいものほど淡く、手前に見せる。
    private func glows(_ c: inout GraphicsContext, _ size: CGSize, _ t: Double, _ night: Bool) {
        for i in 0..<26 {
            let depth = noise(i + 40)
            let rise = (noise(i + 11) + t * (0.012 + 0.022 * depth)).truncatingRemainder(dividingBy: 1)
            let x = noise(i) * size.width + sin(t * (0.3 + depth * 0.4) + Double(i)) * 26
            let y = size.height * (1.05 - rise * 1.1)
            let r = 2 + pow(depth, 3) * 20
            let a = sin(rise * .pi) * (depth > 0.7 ? 0.28 : 0.8) * (0.7 + 0.3 * sin(t * 1.7 + Double(i)))
            let color = night ? Self.gold : Color(red: 1, green: 0.95, blue: 0.78)
            dot(&c, x, y, r * 2, .radialGradient(Gradient(colors: [color.opacity(a), color.opacity(a * 0.35), color.opacity(0)]),
                                                center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r * 2))
        }
    }

    /// 舞い落ちる紅白の梅。はじめは6輪、できた回数だけ増えて最大40輪。
    private func blossoms(_ c: inout GraphicsContext, _ size: CGSize, _ t: Double) {
        for i in 0..<min(6 + flowers, 40) {
            let depth = noise(i + 300)
            let fall = (noise(i + 211) + t * (0.018 + 0.03 * depth)).truncatingRemainder(dividingBy: 1)
            let x = noise(i + 77) * size.width + sin(t * 0.6 + Double(i) * 1.7) * 34
            var f = c
            f.opacity = min(sin(fall * .pi) * 2, 1) * (0.55 + 0.4 * depth)
            f.translateBy(x: x, y: size.height * (fall * 1.1 - 0.05))
            f.rotate(by: .radians(t * (0.3 + depth * 0.5) + Double(i)))
            // 横幅を揺らして、ひらひら裏返るように見せる
            f.scaleBy(x: 0.45 + 0.55 * abs(cos(t * 0.9 + Double(i))), y: 1)
            Self.plum(&f, 3 + depth * 4, i % 2 == 0 ? Self.red : .white)
        }
    }

    static func plum(_ c: inout GraphicsContext, _ r: Double, _ color: Color) {
        for p in 0..<5 {
            let a = Double(p) / 5 * 2 * .pi
            c.fill(Path(ellipseIn: CGRect(x: cos(a) * r - r * 0.78, y: sin(a) * r - r * 0.78, width: r * 1.56, height: r * 1.56)), with: .color(color))
        }
        c.fill(Path(ellipseIn: CGRect(x: -r * 0.45, y: -r * 0.45, width: r * 0.9, height: r * 0.9)), with: .color(gold))
    }
}

/// 「できた」の瞬間に広がる光の輪と花びら。
struct Petals: View {
    static let colors: [Color] = [
        Color(red: 1, green: 0.72, blue: 0.78), Color(red: 1, green: 0.85, blue: 0.55),
        Color(red: 0.80, green: 0.78, blue: 1), Color(red: 1, green: 0.62, blue: 0.55),
        Color(red: 0.72, green: 0.93, blue: 0.95),
    ]
    /// 紅白と金。
    static let festive: [Color] = [Color(red: 0.95, green: 0.25, blue: 0.28), .white, Color(red: 1, green: 0.82, blue: 0.4),
                                   Color(red: 1, green: 0.7, blue: 0.75)]
    var start: Date
    var count = 90

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t >= 0, t < 2.6 else { return }
                let origin = CGPoint(x: size.width / 2, y: size.height * 0.48)
                for ring in 0..<3 {
                    let u = (t - Double(ring) * 0.13) / 0.9
                    guard u > 0, u < 1 else { continue }
                    let r = 40 + 260 * (1 - pow(1 - u, 3))
                    context.stroke(Path(ellipseIn: CGRect(x: origin.x - r, y: origin.y - r, width: r * 2, height: r * 2)),
                                   with: .color(.white.opacity(0.6 * (1 - u))), lineWidth: 5 * (1 - u) + 0.5)
                }
                for i in 0..<count {
                    let angle = noise(i) * 2 * .pi, speed = 160 + noise(i + 200) * 420
                    let travel = speed * (1 - exp(-2.4 * t)) / 2.4
                    let x = origin.x + cos(angle) * travel + sin(t * 3 + Double(i)) * 10
                    let y = origin.y + sin(angle) * travel + 95 * t * t
                    let w = 7 + noise(i + 400) * 9
                    var petal = context
                    petal.opacity = max(1 - t / 2.6, 0)
                    petal.translateBy(x: x, y: y)
                    petal.rotate(by: .radians(t * (2 + noise(i + 50) * 4) + Double(i)))
                    // 横幅を揺らして、ひらひら裏返るように見せる
                    petal.scaleBy(x: abs(cos(t * 4 + Double(i))) * 0.8 + 0.2, y: 1)
                    petal.fill(Path(ellipseIn: CGRect(x: -w / 2, y: -w * 0.35, width: w, height: w * 0.7)),
                               with: .color(Self.festive[i % Self.festive.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 1年を1日1つの光で描く「年輪」。内側が始まりの日、外側が12月31日。
struct YearRings: View {
    var first: Date
    var end: Date
    var paused = false
    var score: (String) -> Double?
    @State private var appeared = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let days = max(daysBetween(first, end), 1)
        let scores = (0..<days).map { score(dayKey(cal.date(byAdding: .day, value: $0, to: first)!)) }
        let today = Date.now < first ? -1 : daysBetween(first, .now)
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || paused)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(appeared)
                let radius = min(size.width, size.height) / 2 - 8
                let shown = reduceMotion ? days : Int(Double(days) * min(t / 1.6, 1))
                for i in 0..<shown {
                    let u = Double(i) / Double(days)
                    let r = radius * (0.42 + 0.58 * u)
                    let a = u * 2 * .pi * 6 - .pi / 2 + t * 0.02
                    let p = CGPoint(x: size.width / 2 + cos(a) * r, y: size.height / 2 + sin(a) * r)
                    let color: Color, dot: Double
                    if let s = scores[i] {
                        color = s > 0 ? Petals.colors[1].mix(with: Petals.colors[0], by: 1 - s) : .white.opacity(0.4)
                        dot = s > 0 ? 2.6 + 1.8 * s : 2
                        if s > 0 {
                            let g = dot * (2.4 + 0.5 * sin(t * 2 + Double(i)))
                            context.fill(Path(ellipseIn: CGRect(x: p.x - g, y: p.y - g, width: g * 2, height: g * 2)), with: .color(color.opacity(0.22)))
                        }
                    } else {
                        color = .white.opacity(i < today ? 0.4 : 0.28)
                        dot = 1.5
                    }
                    context.fill(Path(ellipseIn: CGRect(x: p.x - dot, y: p.y - dot, width: dot * 2, height: dot * 2)), with: .color(color))
                    if i == today {
                        let g = 7 + 2 * sin(t * 3)
                        context.stroke(Path(ellipseIn: CGRect(x: p.x - g, y: p.y - g, width: g * 2, height: g * 2)), with: .color(.white), lineWidth: 1.5)
                    }
                }
            }
        }
        .onAppear { appeared = .now }
        .accessibilityHidden(true)
    }
}

extension ShapeStyle where Self == Color {
    static var coral: Color { Color(red: 0.93, green: 0.40, blue: 0.42) }
}

extension View {
    /// 標準のリキッドグラスの板。
    func glass(_ radius: CGFloat = 24, interactive: Bool = false) -> some View {
        glassEffect(.regular.tint(Color(red: 0.2, green: 0.04, blue: 0.16).opacity(0.34)).interactive(interactive), in: .rect(cornerRadius: radius))
    }

    /// 画面でいちばん大事なボタン。
    func mainButton() -> some View {
        buttonStyle(.glassProminent).tint(Color(red: 0.86, green: 0.13, blue: 0.2)).controlSize(.large).font(.headline)
    }
}
