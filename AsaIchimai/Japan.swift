import SwiftUI

/// 日本列島の形。海岸線は手で起こした目安の線で、測量したものではない。
/// 沖縄は天気図のように、九州の近くへ寄せて2倍の大きさで描く。
enum Japan {
    /// (経度, 緯度)。北から順に、北海道・本州・四国・九州・沖縄。
    private static let outlines: [[(Double, Double)]] = [
        // 北海道
        [(140.20, 41.40), (140.75, 41.75), (141.20, 41.80), (140.60, 42.10), (140.40, 42.50), (141.00, 42.30), (141.60, 42.60), (142.80, 42.15), (143.25, 41.93), (143.30, 42.30), (144.40, 42.97), (145.10, 43.05), (145.80, 43.37), (145.20, 43.60), (145.10, 44.00), (145.33, 44.34), (144.65, 43.92), (144.30, 44.03), (143.40, 44.36), (142.60, 44.94), (141.94, 45.52), (141.65, 45.42), (141.72, 44.90), (141.63, 43.95), (141.30, 43.75), (141.35, 43.25), (141.00, 43.20), (140.35, 43.35), (140.50, 43.00), (140.20, 42.80), (139.85, 42.45), (140.10, 41.87)],
        // 本州
        [(140.90, 41.53), (141.46, 41.43), (141.40, 40.70), (141.55, 40.53), (142.05, 39.60), (141.90, 39.25), (141.60, 38.85), (141.53, 38.27), (141.00, 38.20), (140.95, 37.80), (140.98, 36.95), (140.58, 36.30), (140.85, 35.72), (140.40, 35.40), (140.30, 35.13), (139.88, 34.90), (139.80, 35.30), (140.10, 35.60), (139.80, 35.63), (139.65, 35.40), (139.65, 35.14), (139.15, 35.24), (138.85, 34.60), (138.80, 35.08), (138.50, 34.95), (138.22, 34.60), (137.60, 34.65), (137.02, 34.58), (136.85, 35.05), (136.55, 34.70), (136.90, 34.28), (136.25, 34.05), (136.00, 33.70), (135.76, 33.44), (135.35, 33.70), (135.10, 34.20), (135.42, 34.60), (135.15, 34.67), (134.60, 34.76), (133.95, 34.53), (133.40, 34.42), (132.45, 34.33), (132.25, 34.10), (132.10, 33.90), (131.55, 34.00), (130.92, 33.98), (130.88, 34.35), (131.40, 34.42), (132.05, 34.90), (132.63, 35.43), (133.32, 35.58), (133.40, 35.45), (134.20, 35.54), (134.65, 35.66), (135.22, 35.78), (135.40, 35.53), (136.05, 35.68), (135.96, 35.98), (136.60, 36.60), (136.70, 37.20), (136.90, 37.40), (137.33, 37.52), (137.00, 37.10), (137.20, 36.76), (137.85, 37.05), (138.25, 37.18), (138.55, 37.38), (139.00, 37.95), (139.45, 38.25), (139.82, 38.90), (140.05, 39.70), (139.70, 39.90), (140.00, 40.20), (139.87, 40.60), (140.20, 40.78), (140.35, 41.25), (140.75, 40.85), (141.15, 40.90), (141.20, 41.20), (140.80, 41.15)],
        // 四国
        [(134.05, 34.35), (134.65, 34.23), (134.75, 33.83), (134.18, 33.25), (133.55, 33.50), (133.02, 32.73), (132.65, 32.90), (132.45, 33.20), (132.02, 33.34), (132.50, 33.60), (132.70, 33.88), (133.00, 34.10), (133.30, 33.97), (133.65, 34.13)],
        // 九州
        [(130.98, 33.93), (131.73, 33.65), (131.60, 33.27), (131.90, 33.26), (132.08, 32.94), (131.70, 32.55), (131.47, 31.90), (131.35, 31.37), (131.10, 31.47), (130.66, 31.00), (130.75, 31.50), (130.55, 31.60), (130.60, 31.16), (130.25, 31.26), (130.20, 31.85), (130.00, 32.25), (130.60, 32.50), (130.60, 32.80), (130.40, 33.05), (130.25, 33.15), (130.15, 32.87), (130.35, 32.75), (130.18, 32.60), (129.75, 32.58), (129.65, 33.05), (129.55, 33.35), (129.95, 33.50), (130.35, 33.62)],
        // 沖縄
        [(128.00, 28.16), (128.40, 28.30), (128.40, 28.80), (129.30, 29.50), (129.20, 29.74), (128.60, 29.40), (128.50, 28.96), (128.10, 28.60)],
    ]

    /// 横は、緯度36度での長さに合わせて縮める。
    private static func flat(_ p: (Double, Double)) -> CGPoint { CGPoint(x: (p.0 - 127.8) * 0.81, y: 45.6 - p.1) }

    static let islands: [[CGPoint]] = outlines.map { $0.map(flat) }

    /// 本州は、青森から下関へ向かう線にそって並べる。
    private static let spine = [(140.9, 41.5), (140.6, 38), (139, 36), (136, 35), (130.9, 34.2)].map(flat)

    private static let bounds = islands.map { path($0).boundingRect }.reduce(CGRect.null) { $0.union($1) }

    static func path(_ island: [CGPoint]) -> Path {
        var p = Path()
        p.addLines(island)
        p.closeSubpath()
        return p
    }

    static func fit(_ size: CGSize) -> CGAffineTransform {
        let s = min((size.width - 16) / bounds.width, (size.height - 16) / bounds.height)
        return CGAffineTransform(translationX: (size.width - bounds.width * s) / 2, y: (size.height - bounds.height * s) / 2)
            .scaledBy(x: s, y: s).translatedBy(x: -bounds.minX, y: -bounds.minY)
    }

    @MainActor private static var cache: [Int: [CGPoint]] = [:]

    /// 1日ずつの場所。島の広さに合わせて日数を分け、北から南へ並べる。どの島にも1日は置く。
    @MainActor static func places(_ days: Int) -> [CGPoint] {
        if let made = cache[days] { return made }
        let areas = islands.map(area), total = areas.reduce(0, +)
        var counts = areas.map { max(Int(Double(days) * $0 / total), 1) }
        counts[1] += days - counts.reduce(0, +)
        let made = islands.indices.flatMap { n in
            spread(islands[n], max(counts[n], 1), area: areas[n]).sorted { order($0, n) < order($1, n) }
        }
        cache[days] = made
        return made
    }

    private static func area(_ p: [CGPoint]) -> Double {
        abs(p.indices.reduce(0.0) { sum, i in
            let a = p[i], b = p[(i + 1) % p.count]
            return sum + a.x * b.y - b.x * a.y
        }) / 2
    }

    /// 島の中に、count 個の点をほぼ同じ間かくで置く。
    private static func spread(_ island: [CGPoint], _ count: Int, area: Double) -> [CGPoint] {
        let shape = path(island), box = shape.boundingRect
        var step = (area / Double(count)).squareRoot() * 1.15, found: [CGPoint] = []
        while found.count < count {
            found = []
            var y = box.minY + step * 0.4, odd = false
            while y < box.maxY {
                var x = box.minX + step * (odd ? 0.75 : 0.25)
                while x < box.maxX {
                    if shape.contains(CGPoint(x: x, y: y)) { found.append(CGPoint(x: x, y: y)) }
                    x += step
                }
                y += step * 0.866
                odd.toggle()
            }
            step *= 0.97
        }
        return (0..<count).map { found[$0 * found.count / count] }
    }

    private static func order(_ p: CGPoint, _ island: Int) -> Double {
        switch island {
        case 1: along(p)
        case 2: -p.x
        default: p.y
        }
    }

    /// spine のどのあたりか。
    private static func along(_ p: CGPoint) -> Double {
        var best = (distance: Double.infinity, at: 0.0), passed = 0.0
        for (a, b) in zip(spine, spine.dropFirst()) {
            let dx = b.x - a.x, dy = b.y - a.y, length = hypot(dx, dy)
            let u = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / (length * length), 0), 1)
            let d = hypot(p.x - a.x - dx * u, p.y - a.y - dy * u)
            if d < best.distance { best = (d, passed + length * u) }
            passed += length
        }
        return best.at
    }
}
