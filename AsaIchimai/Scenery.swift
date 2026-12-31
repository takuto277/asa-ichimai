import SwiftUI

/// 背景のテーマ。「おまかせ」は月と時刻で切り替わる。
enum Theme: String, Codable, CaseIterable {
    case auto = "おまかせ", dawn = "初日の出", night = "新年の夜", sakura = "桜", summer = "夏", autumn = "紅葉"

    /// 12〜2月は新年、3〜5月は桜、6〜8月は夏、9〜11月は紅葉。
    static func automatic(month: Int, hour: Int) -> Theme {
        switch month {
        case 3...5: .sakura
        case 6...8: .summer
        case 9...11: .autumn
        default: isDark(hour) ? .night : .dawn
        }
    }

    static func isDark(_ hour: Int) -> Bool { !(5..<17).contains(hour) }

    /// いま表示するテーマ。季節のテーマは、おまかせのときだけ夜に暗くする。
    var current: (theme: Theme, dimmed: Bool) {
        guard self == .auto else { return (self, false) }
        var month = cal.component(.month, from: .now), hour = cal.component(.hour, from: .now)
        #if DEBUG
        // 画面確認用: `-month 4 -hour 21` で起動する
        month = UserDefaults.standard.string(forKey: "month").flatMap(Int.init) ?? month
        hour = UserDefaults.standard.string(forKey: "hour").flatMap(Int.init) ?? hour
        #endif
        let theme = Self.automatic(month: month, hour: hour)
        return (theme, theme != .dawn && theme != .night && Self.isDark(hour))
    }

    var image: String {
        switch self {
        case .auto, .dawn: "dawn"
        case .night: "night"
        case .sakura: "sakura"
        case .summer: "summer"
        case .autumn: "autumn"
        }
    }

    /// めばえの衣装。新年は紅白の紐と鈴。
    var mascot: String {
        switch self {
        case .sakura: "mebae-sakura"
        case .summer: "mebae-summer"
        case .autumn: "mebae-autumn"
        default: "mebae"
        }
    }

    /// できた回数だけ増えるもの。
    var bloom: String {
        switch self {
        case .sakura: "桜"
        case .summer: "朝顔"
        case .autumn: "もみじ"
        default: "梅の花"
        }
    }
}

/// 生成画像の景色に、光の粒と花びらを浮かべる。できた回数だけ季節の花や葉が増える。
struct Scenery: View {
    var flowers: Int
    var paused = false
    @Environment(AppStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// アプリに戻ったときに、月と時刻を見直すために読む。
    @Environment(\.scenePhase) private var phase
    @State private var drifting = false

    private static let red = Color(red: 0.93, green: 0.22, blue: 0.25)
    private static let gold = Color(red: 1, green: 0.86, blue: 0.5)

    var body: some View {
        let _ = phase
        let (theme, dimmed) = (store.settings.theme ?? .auto).current
        let dark = theme == .night || dimmed
        Color.clear
            .overlay(alignment: .bottom) {
                Image(theme.image).resizable().scaledToFill()
                    .scaleEffect(drifting ? 1.09 : 1.02, anchor: .bottom)
                    .id(theme).transition(.opacity)
            }
            .overlay { Color(red: 0.03, green: 0.05, blue: 0.2).opacity(dimmed ? 0.6 : 0) }
            .overlay {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || paused)) { timeline in
                    Canvas { context, size in
                        let t = timeline.date.timeIntervalSinceReferenceDate
                        if dark { stars(&context, size, t) }
                        glows(&context, size, t, dark)
                        blossoms(&context, size, t, theme)
                    }
                }
            }
            .clipped()
            .animation(.easeInOut(duration: 0.8), value: theme)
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

    /// 舞い落ちる季節の花や葉。はじめは6つ、できた回数だけ増えて最大40。
    private func blossoms(_ c: inout GraphicsContext, _ size: CGSize, _ t: Double, _ theme: Theme) {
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
            let r = 3 + depth * 4
            switch theme {
            case .sakura:
                if i % 3 == 0 { Self.plum(&f, r, Self.pink) } else { Self.petal(&f, r * 1.3) }
            case .summer: Self.asagao(&f, r * 1.7, Self.blues[i % 3])
            case .autumn: Self.maple(&f, r * 2.2, Self.reds[i % 4])
            default: Self.plum(&f, r, i % 2 == 0 ? Self.red : .white)
            }
        }
    }

    private static let pink = Color(red: 1, green: 0.8, blue: 0.87)
    private static let blues = [Color(red: 0.36, green: 0.45, blue: 0.95), Color(red: 0.62, green: 0.42, blue: 0.9), Color(red: 0.95, green: 0.5, blue: 0.72)]
    private static let reds = [Color(red: 0.96, green: 0.27, blue: 0.18), Color(red: 0.96, green: 0.47, blue: 0.13),
                               Color(red: 0.98, green: 0.72, blue: 0.2), Color(red: 0.88, green: 0.2, blue: 0.22)]

    /// 先が少し割れた、桜の花びら。
    private static func petal(_ c: inout GraphicsContext, _ r: Double) {
        var p = Path()
        p.move(to: CGPoint(x: 0, y: r))
        p.addQuadCurve(to: CGPoint(x: -r * 0.3, y: -r), control: CGPoint(x: -r * 1.2, y: -r * 0.1))
        p.addLine(to: CGPoint(x: 0, y: -r * 0.65))
        p.addLine(to: CGPoint(x: r * 0.3, y: -r))
        p.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * 1.2, y: -r * 0.1))
        c.fill(p, with: .color(pink))
    }

    private static func asagao(_ c: inout GraphicsContext, _ r: Double, _ color: Color) {
        c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)),
               with: .radialGradient(Gradient(stops: [.init(color: .white, location: 0.15), .init(color: color, location: 0.55), .init(color: color, location: 1)]),
                                     center: .zero, startRadius: 0, endRadius: r))
        var star = Path()
        for i in 0..<5 {
            let a = Double(i) / 5 * 2 * .pi
            star.move(to: .zero)
            star.addLine(to: CGPoint(x: cos(a) * r * 0.85, y: sin(a) * r * 0.85))
        }
        c.stroke(star, with: .color(.white.opacity(0.75)), lineWidth: r * 0.14)
    }

    /// 7つに裂けた、もみじの葉。
    private static func maple(_ c: inout GraphicsContext, _ r: Double, _ color: Color) {
        let tips = [0.5, 0.8, 0.95, 1.0, 0.95, 0.8, 0.5]
        var leaf = Path()
        leaf.move(to: CGPoint(x: 0, y: r * 0.22))
        for (i, length) in tips.enumerated() {
            let a = (-90 + Double(i - 3) * 42) * .pi / 180
            leaf.addLine(to: CGPoint(x: cos(a) * r * length, y: sin(a) * r * length))
            if i < 6 {
                let b = a + 21 * .pi / 180
                leaf.addLine(to: CGPoint(x: cos(b) * r * 0.36, y: sin(b) * r * 0.36))
            }
        }
        leaf.closeSubpath()
        c.fill(leaf, with: .color(color))
        var stem = Path()
        stem.move(to: CGPoint(x: 0, y: r * 0.15)); stem.addLine(to: CGPoint(x: r * 0.08, y: r * 0.8))
        c.stroke(stem, with: .color(color), lineWidth: r * 0.09)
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
