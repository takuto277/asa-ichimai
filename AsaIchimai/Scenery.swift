import SwiftUI

/// 時刻で色が変わる空と丘。できた回数だけ花が咲く。
struct Scenery: View {
    var flowers: Int
    var paused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Palette {
        var sky: [Color]
        var hills: [Color]
        var night: Bool
    }

    static func palette(hour: Int) -> Palette {
        func c(_ hex: Int) -> Color {
            Color(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
        }
        switch hour {
        case 5..<10:
            return Palette(sky: [c(0x4C5FB8), c(0x7A62B8), c(0x5A78C8), c(0xC96E9A), c(0xE98A86), c(0xB673B0), c(0xF5A673), c(0xF7BC7C), c(0xEE9180)],
                           hills: [c(0x9A6A9E), c(0x5F5A93), c(0x34447A)], night: false)
        case 10..<16:
            return Palette(sky: [c(0x1D5FAE), c(0x2B7CC4), c(0x2468B8), c(0x3E9BCB), c(0x55B2CC), c(0x3C94CC), c(0x86CDC8), c(0x9AD6C4), c(0x7CC6CC)],
                           hills: [c(0x5DAFA5), c(0x34898C), c(0x1D6172)], night: false)
        case 16..<19:
            return Palette(sky: [c(0x3A3A8C), c(0x5B3F94), c(0x443C90), c(0xB04C86), c(0xD85F72), c(0x9A4890), c(0xF08A55), c(0xF6A355), c(0xE5705F)],
                           hills: [c(0x8E4A7C), c(0x573A78), c(0x2F2A5E)], night: false)
        default:
            return Palette(sky: [c(0x0B1038), c(0x141A50), c(0x0D133F), c(0x232A70), c(0x35378A), c(0x1F2868), c(0x4A4A9C), c(0x6554A4), c(0x3D4494)],
                           hills: [c(0x373C82), c(0x232A64), c(0x131943)], night: true)
        }
    }

    var body: some View {
        let palette = Self.palette(hour: cal.component(.hour, from: .now))
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || paused)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                sky(palette, t)
                Canvas { context, size in
                    drawLight(&context, size, palette, t)
                    drawHills(&context, size, palette, t)
                }
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func sky(_ palette: Palette, _ t: Double) -> some View {
        let x = Float(0.5 + 0.18 * sin(t * 0.21)), y = Float(0.5 + 0.12 * cos(t * 0.17))
        let left = Float(0.5 + 0.1 * sin(t * 0.13)), right = Float(0.5 + 0.1 * cos(t * 0.19))
        return MeshGradient(width: 3, height: 3,
                            points: [[0, 0], [0.5, 0], [1, 0], [0, left], [x, y], [1, right], [0, 1], [0.5, 1], [1, 1]],
                            colors: palette.sky)
    }

    private func drawLight(_ context: inout GraphicsContext, _ size: CGSize, _ palette: Palette, _ t: Double) {
        let center = CGPoint(x: size.width * 0.2, y: size.height * 0.24)
        let glow = 150 + 10 * sin(t * 0.8)
        context.fill(Path(ellipseIn: CGRect(x: center.x - glow, y: center.y - glow, width: glow * 2, height: glow * 2)),
                     with: .radialGradient(Gradient(colors: [.white.opacity(0.45), .white.opacity(0)]),
                                           center: center, startRadius: 10, endRadius: glow))
        context.fill(Path(ellipseIn: CGRect(x: center.x - 26, y: center.y - 26, width: 52, height: 52)),
                     with: .color(.white.opacity(0.92)))
        // 夜は星、昼は漂う光の粒
        for i in 0..<(palette.night ? 70 : 24) {
            let drift = palette.night ? 0 : t * (4 + noise(i + 9) * 6)
            let x = (noise(i) * size.width + drift).truncatingRemainder(dividingBy: size.width)
            let y = noise(i + 500) * size.height * 0.6 + (palette.night ? 0 : 10 * sin(t * 0.5 + Double(i)))
            let r = 0.8 + noise(i + 900) * (palette.night ? 1.4 : 2.4)
            let alpha = 0.25 + 0.55 * abs(sin(t * (0.4 + noise(i + 70)) + Double(i)))
            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r * 2, height: r * 2)), with: .color(.white.opacity(alpha)))
        }
    }

    private func ridge(_ layer: Int, _ x: Double, _ size: CGSize, _ t: Double) -> Double {
        let u = x / size.width, k = Double(layer)
        let base = size.height * (0.70 + 0.08 * k)
        return base + 20 * sin(u * (4.2 - k) + k * 2.1 + t * 0.03) + 9 * sin(u * 9 + k * 4)
    }

    private func drawHills(_ context: inout GraphicsContext, _ size: CGSize, _ palette: Palette, _ t: Double) {
        for layer in 0..<3 {
            var path = Path()
            path.move(to: CGPoint(x: 0, y: size.height))
            for x in stride(from: 0, through: size.width + 8, by: 8) {
                path.addLine(to: CGPoint(x: x, y: ridge(layer, x, size, t)))
            }
            path.addLine(to: CGPoint(x: size.width, y: size.height))
            context.fill(path, with: .linearGradient(
                Gradient(colors: [palette.hills[layer], palette.hills[layer].mix(with: .black, by: 0.25)]),
                startPoint: CGPoint(x: 0, y: size.height * 0.7), endPoint: CGPoint(x: 0, y: size.height)))
            // 花は120本まで描く。奥の丘ほど小さい。
            for i in stride(from: layer, to: min(flowers, 120), by: 3) {
                drawFlower(&context, i, layer, size, t)
            }
        }
    }

    private func drawFlower(_ context: inout GraphicsContext, _ i: Int, _ layer: Int, _ size: CGSize, _ t: Double) {
        let scale = 0.55 + 0.3 * Double(layer)
        let x = (0.03 + 0.94 * noise(i + 31)) * size.width
        let y = ridge(layer, x, size, t) + 4 + noise(i + 77) * 26
        let height = (20 + noise(i + 5) * 18) * scale
        let sway = sin(t * 1.1 + x * 0.03) * 3.5 * scale
        let head = CGPoint(x: x + sway, y: y - height)
        var stem = Path()
        stem.move(to: CGPoint(x: x, y: y))
        stem.addQuadCurve(to: head, control: CGPoint(x: x, y: y - height * 0.6))
        context.stroke(stem, with: .color(Color(red: 0.55, green: 0.85, blue: 0.65).opacity(0.85)), lineWidth: 1.6 * scale)
        let color = Petals.colors[i % Petals.colors.count]
        let petal = 4.2 * scale
        for p in 0..<5 {
            let a = Double(p) / 5 * 2 * .pi + noise(i) * 6
            let c = CGPoint(x: head.x + cos(a) * petal, y: head.y + sin(a) * petal)
            context.fill(Path(ellipseIn: CGRect(x: c.x - petal * 0.8, y: c.y - petal * 0.8, width: petal * 1.6, height: petal * 1.6)), with: .color(color))
        }
        context.fill(Path(ellipseIn: CGRect(x: head.x - petal * 0.55, y: head.y - petal * 0.55, width: petal * 1.1, height: petal * 1.1)), with: .color(.white))
    }
}

/// 「できた」の瞬間に広がる光の輪と花びら。
struct Petals: View {
    static let colors: [Color] = [
        Color(red: 1, green: 0.72, blue: 0.78), Color(red: 1, green: 0.85, blue: 0.55),
        Color(red: 0.80, green: 0.78, blue: 1), Color(red: 1, green: 0.62, blue: 0.55),
        Color(red: 0.72, green: 0.93, blue: 0.95),
    ]
    var start: Date
    var count = 70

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
                               with: .color(Self.colors[i % Self.colors.count]))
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
    /// 景色の上に置く、ガラス風の板。動く景色の上でぼかすと重いので、塗りだけで見せる。
    func glass(_ radius: CGFloat = 24) -> some View {
        background(LinearGradient(colors: [Color(red: 0.13, green: 0.2, blue: 0.36).opacity(0.58),
                                           Color(red: 0.08, green: 0.13, blue: 0.27).opacity(0.7)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: radius))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(.white.opacity(0.25)) }
    }
}

struct Pressable: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(duration: 0.25, bounce: 0.5), value: configuration.isPressed)
    }
}

/// 行のどこを押しても切り替わるスイッチ。
struct RowSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            withAnimation(.spring(duration: 0.3, bounce: 0.35)) { configuration.isOn.toggle() }
        } label: {
            HStack {
                configuration.label.multilineTextAlignment(.leading)
                Spacer()
                Capsule().fill(configuration.isOn ? AnyShapeStyle(.coral) : AnyShapeStyle(.gray.opacity(0.5)))
                    .frame(width: 54, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).padding(3)
                    }
            }
            .frame(minHeight: 44).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
