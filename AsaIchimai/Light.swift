import SwiftUI

/// 1年の光の形。1日が1つの光になる。
enum LightStyle: String, Codable, CaseIterable {
    case rings = "年輪", flower = "花", tree = "木", river = "天の川", ridges = "山なみ"

    var icon: String {
        switch self {
        case .rings: "circle.hexagongrid"
        case .flower: "camera.macro"
        case .tree: "tree"
        case .river: "sparkles"
        case .ridges: "mountain.2"
        }
    }

    /// 真ん中が空いていて、達成率を中に置ける形。
    var hollow: Bool { self == .rings || self == .flower }
}

enum LightColor: String, Codable, CaseIterable {
    case seasons = "四季", gold = "金", sakura = "桜", aqua = "蒼"

    private var stops: [Color] {
        func c(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
        return switch self {
        case .seasons: [c(0.5, 0.72, 1), c(1, 0.5, 0.74), c(0.5, 0.92, 0.6), c(0.25, 0.8, 1), c(1, 0.74, 0.28), c(1, 0.46, 0.3), c(0.66, 0.55, 1)]
        case .gold: [c(1, 0.86, 0.48), c(1, 0.7, 0.24), c(1, 0.84, 0.45)]
        case .sakura: [c(1, 0.72, 0.84), c(1, 0.46, 0.69), c(0.8, 0.55, 1)]
        case .aqua: [c(0.45, 0.95, 0.9), c(0.2, 0.68, 1), c(0.48, 0.52, 1)]
        }
    }

    /// 1年のどのあたりか(0〜1)で決まる色。
    func color(_ u: Double) -> Color {
        let x = min(max(u, 0), 1) * Double(stops.count - 1), i = min(Int(x), stops.count - 2)
        return stops[i].mix(with: stops[i + 1], by: x - Double(i))
    }
}

/// 1日ずつ光をつないで、1年の形を紡ぐ。できた日が光り、ときどき光の筋が走る。
struct YearLight: View {
    var style: LightStyle
    var tint: LightColor
    var first: Date
    var end: Date
    /// シートで隠れている間は止める。
    var active = true
    var score: (String) -> Double?
    @State private var appeared = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let days = max(daysBetween(first, end), 1)
        let art = LightArt(
            style: style,
            scores: (0..<days).map { score(dayKey(cal.date(byAdding: .day, value: $0, to: first)!)) },
            colors: (0..<days).map { tint.color(Double($0) / Double(days)) },
            today: Date.now < first ? -1 : daysBetween(first, .now))
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion || !active)) { timeline in
            Canvas { context, size in
                let t = reduceMotion ? 60 : timeline.date.timeIntervalSince(appeared)
                art.draw(context, size, t)
            }
        }
        .onAppear { appeared = .now }
        .onChange(of: active) { _, new in if new { appeared = .now } }
        .accessibilityHidden(true)
    }
}

private struct LightArt {
    let style: LightStyle
    let scores: [Double?]
    let colors: [Color]
    let today: Int
    private var days: Int { scores.count }

    func draw(_ context: GraphicsContext, _ size: CGSize, _ t: Double) {
        let u = min(t / 2.2, 1)
        let shown = Int(Double(days) * (1 - pow(1 - u, 2)))
        if style == .ridges { return ridges(context, size, t, shown) }
        if style == .tree { branches(context, size, t, u) }
        if style == .river { dust(context, size, t) }

        let points = (0..<shown).map { point($0, size, t) }
        var light = context
        light.blendMode = .plusLighter
        threads(light, points)
        // 光っていない日は、まとめて一度に描く
        var passed = Path(), coming = Path()
        for (i, p) in points.enumerated() {
            guard let s = scores[i], s > 0 else {
                let r = i < today ? 1.5 : 1.2, box = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
                if i < today { passed.addEllipse(in: box) } else { coming.addEllipse(in: box) }
                continue
            }
            let flash = pulse(i, t)
            let r = 1.6 + 1.5 * s + 1.4 * flash
            let g = r * (3.6 + 0.6 * sin(t * 1.8 + Double(i))) + 5 * flash
            let c = colors[i]
            dot(light, p, g, .radialGradient(Gradient(colors: [c.opacity(0.5 + 0.4 * flash), c.opacity(0.14), c.opacity(0)]), center: p, startRadius: 0, endRadius: g))
            dot(context, p, r, .color(c))
            dot(context, p, r * 0.45, .color(.white.opacity(0.9)))
            if style == .river, i % 5 == 0 { sparkle(light, p, 7 + 3 * sin(t * 1.4 + Double(i)), c) }
        }
        light.fill(passed, with: .color(.white.opacity(0.4)))
        light.fill(coming, with: .color(.white.opacity(0.24)))
        if points.indices.contains(today) { marker(context, points[today], t) }
    }

    /// 始まりから今日まで、光の筋が走っていく。
    private func pulse(_ i: Int, _ t: Double) -> Double {
        let head = max(t - 2.6, 0) * 46
        let gap = head.truncatingRemainder(dividingBy: Double(max(today, 20)) + 120) - Double(i)
        return t > 2.6 && i <= today && gap > 0 && gap < 22 ? 1 - gap / 22 : 0
    }

    // MARK: 1日の置き場所

    private func point(_ i: Int, _ size: CGSize, _ t: Double) -> CGPoint {
        let u = Double(i) / Double(days)
        let k = min(Int(u * 12), 11), f = u * 12 - Double(k)
        let w = size.width, h = size.height, radius = min(w, h) / 2 - 10
        switch style {
        case .rings:
            let r = radius * (0.42 + 0.58 * u), a = u * 12 * .pi - .pi / 2 + t * 0.02
            return CGPoint(x: w / 2 + cos(a) * r, y: h / 2 + sin(a) * r)
        case .flower:
            // 1か月で花びらを1枚ふちどる
            let phi = f * 2 * .pi, open = 1 + 0.018 * sin(t * 0.8)
            let along = radius * (0.4 + 0.6 * (1 - cos(phi)) / 2) * open
            let side = radius * 0.17 * sin(phi) * (1 - 0.25 * cos(phi))
            let a = (Double(k) + 0.5) / 12 * 2 * .pi - .pi / 2 + 0.05 * sin(t * 0.25)
            return CGPoint(x: w / 2 + cos(a) * along - sin(a) * side, y: h / 2 + sin(a) * along + cos(a) * side)
        case .tree:
            let b = branch(k, size)
            let s = 0.28 + 0.72 * f
            let p = curve(b.from, b.bend, b.to, s)
            let spread = w * 0.06 * (0.4 + s)
            return CGPoint(x: p.x + (noise(i + 31) - 0.5) * 2 * spread + sway(p.y, h, t),
                           y: p.y + (noise(i + 631) - 0.5) * 2 * spread)
        case .river:
            let across = (noise(i + 17) + noise(i + 417) - 1) * h * 0.13
            return CGPoint(x: w * (0.05 + 0.9 * u) + across * 0.35,
                           y: h * (0.8 - 0.6 * u) + sin(u * 2 * .pi) * h * 0.13 + across + sin(t * 0.5 + Double(i)) * 1.5)
        case .ridges:
            return .zero
        }
    }

    // MARK: つなぐ糸

    private func threads(_ c: GraphicsContext, _ points: [CGPoint]) {
        guard style != .tree else { return }
        // 天の川は、近い日どうしを星座のように結ぶ
        let reach = style == .river ? 2 : 1
        var last: Int?
        for i in points.indices where (scores[i] ?? 0) > 0 {
            if let l = last, i - l <= reach {
                var p = Path()
                p.move(to: points[l]); p.addLine(to: points[i])
                c.stroke(p, with: .color(colors[i].opacity(style == .river ? 0.28 : 0.55)), lineWidth: style == .river ? 0.8 : 1.3)
            }
            last = i
        }
    }

    // MARK: 木

    private func branch(_ k: Int, _ size: CGSize) -> (from: CGPoint, bend: CGPoint, to: CGPoint) {
        let level = Double(k) / 11, side = k % 2 == 0 ? -1.0 : 1.0
        let from = CGPoint(x: size.width / 2, y: size.height * (0.8 - 0.36 * level))
        let a = (82 - 70 * level) * .pi / 180 * side
        let length = size.width * 0.44 * (1 - 0.22 * level)
        let to = CGPoint(x: from.x + sin(a) * length, y: from.y - cos(a) * length * 0.86 - size.height * 0.07)
        return (from, CGPoint(x: from.x + sin(a) * length * 0.55, y: from.y - cos(a) * length * 0.2), to)
    }

    private func curve(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ s: Double) -> CGPoint {
        let q = 1 - s
        return CGPoint(x: q * q * a.x + 2 * q * s * b.x + s * s * c.x, y: q * q * a.y + 2 * q * s * b.y + s * s * c.y)
    }

    private func sway(_ y: Double, _ h: Double, _ t: Double) -> Double { sin(t * 0.7 + y * 0.01) * 5 * (1 - y / h) }

    private func branches(_ context: GraphicsContext, _ size: CGSize, _ t: Double, _ grow: Double) {
        var c = context
        c.blendMode = .plusLighter
        let w = size.width, h = size.height, bark = Color(red: 1, green: 0.88, blue: 0.72)
        var trunk = Path()
        trunk.move(to: CGPoint(x: w / 2 - 11, y: h))
        trunk.addQuadCurve(to: CGPoint(x: w / 2 + sway(h * 0.42, h, t), y: h * 0.42), control: CGPoint(x: w / 2 - 2, y: h * 0.8))
        trunk.addQuadCurve(to: CGPoint(x: w / 2 + 11, y: h), control: CGPoint(x: w / 2 + 3, y: h * 0.8))
        c.fill(trunk, with: .linearGradient(Gradient(colors: [bark.opacity(0.1), bark.opacity(0.6)]), startPoint: CGPoint(x: 0, y: h * 0.42), endPoint: CGPoint(x: 0, y: h * 0.9)))
        for k in 0..<12 {
            let b = branch(k, size), span = days / 12
            let month = scores[min(k * span, days - 1)..<min((k + 1) * span, days)]
            let filled = month.reduce(0) { $0 + ($1 ?? 0) } / Double(max(month.count, 1))
            var p = Path()
            p.move(to: CGPoint(x: b.from.x + sway(b.from.y, h, t), y: b.from.y))
            p.addQuadCurve(to: CGPoint(x: b.to.x + sway(b.to.y, h, t), y: b.to.y), control: b.bend)
            c.stroke(p.trimmedPath(from: 0, to: min(max(grow * 2 - Double(k) / 12, 0.001), 1)),
                     with: .color(bark.opacity(0.2 + 0.6 * filled)), style: .init(lineWidth: 1.4 + 1.6 * filled, lineCap: .round))
        }
    }

    // MARK: 天の川

    private func dust(_ context: GraphicsContext, _ size: CGSize, _ t: Double) {
        var c = context
        c.blendMode = .plusLighter
        for i in 0..<150 {
            let u = noise(i + 2000), off = (noise(i + 2300) + noise(i + 2600) - 1) * size.height * 0.36
            let p = CGPoint(x: size.width * u, y: size.height * (0.8 - 0.6 * u) + sin(u * 2 * .pi) * size.height * 0.13 + off)
            dot(c, p, 0.5 + noise(i + 2900) * 0.7, .color(.white.opacity(0.12 + 0.3 * abs(sin(t * 0.6 + Double(i))))))
        }
    }

    private func sparkle(_ c: GraphicsContext, _ p: CGPoint, _ r: Double, _ color: Color) {
        var s = Path()
        s.move(to: CGPoint(x: p.x - r, y: p.y)); s.addLine(to: CGPoint(x: p.x + r, y: p.y))
        s.move(to: CGPoint(x: p.x, y: p.y - r)); s.addLine(to: CGPoint(x: p.x, y: p.y + r))
        c.stroke(s, with: .color(color.opacity(0.7)), lineWidth: 0.7)
    }

    // MARK: 山なみ

    /// 1か月が1本の稜線。できた日が続くほど、山が高くなる。
    private func ridges(_ context: GraphicsContext, _ size: CGSize, _ t: Double, _ shown: Int) {
        let row = size.height / 13.5, span = Double(days) / 12
        for k in 0..<12 {
            let from = Int(Double(k) * span), to = min(Int(Double(k + 1) * span), days - 1)
            guard from < shown else { return }
            let base = row * (Double(k) + 2.4), count = max(to - from, 1)
            let points = (from...max(to, from)).prefix(max(shown - from, 1)).map { i -> CGPoint in
                let near = (-3...3).reduce(0.0) { sum, d in
                    let s = scores.indices.contains(i + d) ? scores[i + d] ?? 0 : 0
                    return sum + s * exp(-Double(d * d) / 2.4)
                }
                let edge = sin(Double(i - from) / Double(count) * .pi)
                let swell = 1 + 0.06 * sin(t * 1.1 + Double(i) * 0.35)
                return CGPoint(x: 12 + (size.width - 24) * Double(i - from) / Double(count),
                               y: base - near / 2.7 * row * 2.5 * (0.35 + 0.65 * edge) * swell)
            }
            var line = Path()
            line.move(to: points[0])
            for (a, b) in zip(points, points.dropFirst()) {
                line.addQuadCurve(to: CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2), control: a)
            }
            line.addLine(to: points.last!)
            let past = from <= today, color = colors[min((from + to) / 2, days - 1)]
            if past {
                // 奥の稜線を少し隠して、重なりを見せる
                var body = line
                body.addLine(to: CGPoint(x: points.last!.x, y: base + 4)); body.addLine(to: CGPoint(x: points[0].x, y: base + 4)); body.closeSubpath()
                let ends = (CGPoint(x: 0, y: base - row * 2.4), CGPoint(x: 0, y: base + 4))
                context.fill(body, with: .linearGradient(Gradient(colors: [.black.opacity(0.55), .black.opacity(0)]), startPoint: ends.0, endPoint: ends.1))
                context.fill(body, with: .linearGradient(Gradient(colors: [color.opacity(0.65), color.opacity(0)]), startPoint: ends.0, endPoint: ends.1))
            }
            var light = context
            light.blendMode = .plusLighter
            for (width, alpha) in past ? [(7.0, 0.12), (3.5, 0.25), (1.4, 0.95)] : [(1.0, 0.22)] {
                light.stroke(line, with: .color((past ? color : .white).opacity(alpha)), style: .init(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
            for (n, p) in points.enumerated() {
                let flash = pulse(from + n, t)
                if flash > 0.05 { dot(light, p, 1 + 2.4 * flash, .color(.white.opacity(flash))) }
                if from + n == today { marker(context, p, t) }
            }
        }
    }

    // MARK: 共通

    private func dot(_ c: GraphicsContext, _ p: CGPoint, _ r: Double, _ s: GraphicsContext.Shading) {
        c.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: s)
    }

    private func marker(_ c: GraphicsContext, _ p: CGPoint, _ t: Double) {
        let g = 7 + 2 * sin(t * 3)
        c.stroke(Path(ellipseIn: CGRect(x: p.x - g, y: p.y - g, width: g * 2, height: g * 2)), with: .color(.white), lineWidth: 1.5)
    }
}
