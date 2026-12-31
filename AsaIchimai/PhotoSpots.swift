import CoreImage
import Vision

/// 写真の上の、光を置く場所の候補。x と y は左上からの割合。
struct Spot: Codable {
    var x: Double, y: Double
    /// 大きいほど先に選ぶ。目や輪郭が大きい。
    var weight: Double
}

/// 写真から、光らせると形がわかる場所を拾う。すべて端末の中で処理する。
enum PhotoSpots {
    private static let side = 240

    static func find(_ image: CGImage) -> [Spot] {
        let w = image.width >= image.height ? side : max(side * image.width / image.height, 40)
        let h = image.width >= image.height ? max(side * image.height / image.width, 40) : side
        let handler = VNImageRequestHandler(cgImage: image)
        let mask = subject(handler, w, h)
        let (faceSpots, faceBox) = faces(handler)
        var spots = faceSpots
        let person = mask == nil ? around(faceBox) : nil
        let gray = blurred(pixels(image, w, h), w, h)

        // 明るさの境目。主役(人や動物)の中を優先する
        var edges: [Spot] = [], strongest = 0.0001
        for y in 2..<(h - 2) {
            for x in 2..<(w - 2) {
                func g(_ dx: Int, _ dy: Int) -> Double { gray[(y + dy) * w + x + dx] }
                let gx = g(1, -1) + 2 * g(1, 0) + g(1, 1) - g(-1, -1) - 2 * g(-1, 0) - g(-1, 1)
                let gy = g(-1, 1) + 2 * g(0, 1) + g(1, 1) - g(-1, -1) - 2 * g(0, -1) - g(1, -1)
                let m = hypot(gx, gy)
                strongest = max(strongest, m)
                edges.append(Spot(x: (Double(x) + 0.5) / Double(w), y: (Double(y) + 0.5) / Double(h), weight: m))
            }
        }
        for var e in edges {
            e.weight = (e.weight / strongest).squareRoot()
            if let mask {
                let inside = mask[min(Int(e.y * Double(h)), h - 1) * w + min(Int(e.x * Double(w)), w - 1)] > 0.5
                e.weight *= inside ? 1 : 0.25
            } else if let person, !person(e) {
                e.weight *= 0.2
            }
            // 顔の目鼻のすぐ近くは、顔の点にまかせる
            if e.weight > 0.12, !faceSpots.contains(where: { hypot($0.x - e.x, $0.y - e.y) < 0.012 }) { spots.append(e) }
        }
        // 主役の輪郭
        if let mask {
            for y in 2..<(h - 2) {
                for x in 2..<(w - 2) where mask[y * w + x] > 0.5 {
                    if [mask[y * w + x - 1], mask[y * w + x + 1], mask[(y - 1) * w + x], mask[(y + 1) * w + x]].contains(where: { $0 <= 0.5 }) {
                        spots.append(Spot(x: (Double(x) + 0.5) / Double(w), y: (Double(y) + 0.5) / Double(h), weight: 1.6))
                    }
                }
            }
        }
        return thin(spots)
    }

    /// 近すぎる候補を落として、数を減らす。
    private static func thin(_ spots: [Spot]) -> [Spot] {
        var taken = Set<Int>(), kept: [Spot] = []
        for s in spots.sorted(by: { $0.weight > $1.weight }) {
            let cell = Int(s.y * 110) * 1000 + Int(s.x * 110)
            if taken.insert(cell).inserted { kept.append(s) }
            if kept.count == 2400 { break }
        }
        return kept
    }

    /// 日数分の場所を、重い順に、近づきすぎないように選ぶ。aspect は 横 / 縦。
    static func choose(_ spots: [Spot], count: Int, aspect: Double) -> [Spot] {
        guard !spots.isEmpty else { return [] }
        var gap = 0.9 / Double(count).squareRoot(), picked: [Spot] = []
        while true {
            picked = []
            for s in spots {
                // 大事なところほど、つめて置く
                let near = gap * (s.weight > 2 ? 0.55 : s.weight > 1.5 ? 0.8 : 1.15)
                if picked.allSatisfy({ hypot(($0.x - s.x) * aspect, $0.y - s.y) > near }) { picked.append(s) }
                if picked.count == count { return picked }
            }
            if gap < 0.002 { break }
            gap *= 0.9
        }
        // 候補が足りないときは、同じ場所を少しずらして使う
        return (0..<count).map { i in
            var s = picked[i % picked.count]
            s.x += Double(i / picked.count) * 0.006
            return s
        }
    }

    /// 切り抜けなかったときに、顔の枠から見積もった、頭から肩までの範囲。
    private static func around(_ face: CGRect?) -> ((Spot) -> Bool)? {
        guard let face else { return nil }
        return { s in
            if s.y < face.maxY {
                return hypot((s.x - face.midX) / (face.width * 0.75), (s.y - (face.minY + face.height * 0.35)) / (face.height * 0.95)) < 1
            }
            // あごの下は、肩へ向かって広がる
            return abs(s.x - face.midX) < face.width * (0.5 + 1.5 * min((s.y - face.maxY) / face.height, 1))
        }
    }

    // MARK: Vision

    private static func run(_ request: VNImageBasedRequest, _ handler: VNImageRequestHandler) {
        #if targetEnvironment(simulator)
        // シミュレータでは、CPUでしか動かない(主役の切り抜きは動かない)
        for (stage, devices) in (try? request.supportedComputeStageDevices) ?? [:] {
            let cpu = devices.first { if case .cpu = $0 { true } else { false } }
            request.setComputeDevice(cpu, for: stage)
        }
        #endif
        do { try handler.perform([request]) } catch {
            #if DEBUG
            print("Vision", type(of: request), error)
            #endif
        }
    }

    /// 目鼻と輪郭の点と、いちばん大きい顔の枠(左上から)。
    private static func faces(_ handler: VNImageRequestHandler) -> ([Spot], CGRect?) {
        let request = VNDetectFaceLandmarksRequest()
        run(request, handler)
        let found = (request.results ?? []).sorted { $0.boundingBox.width > $1.boundingBox.width }.prefix(4)
        let box = found.first.map { CGRect(x: $0.boundingBox.minX, y: 1 - $0.boundingBox.maxY, width: $0.boundingBox.width, height: $0.boundingBox.height) }
        #if targetEnvironment(simulator)
        // シミュレータは目鼻の位置をまちがえるので、枠だけを使う
        return ([], box)
        #else
        return (found.flatMap { face -> [Spot] in
            guard let marks = face.landmarks else { return [] }
            let parts: [(VNFaceLandmarkRegion2D?, Double, Bool)] = [
                (marks.leftEye, 4, true), (marks.rightEye, 4, true), (marks.outerLips, 3, true),
                (marks.leftEyebrow, 2.8, false), (marks.rightEyebrow, 2.8, false),
                (marks.nose, 2.4, false), (marks.faceContour, 2.2, false),
            ]
            return parts.flatMap { region, weight, closed -> [Spot] in
                guard let region, region.pointCount > 1 else { return [] }
                var points = region.normalizedPoints.map { p in
                    CGPoint(x: face.boundingBox.minX + p.x * face.boundingBox.width,
                            y: 1 - face.boundingBox.minY - p.y * face.boundingBox.height)
                }
                if closed { points.append(points[0]) }
                return zip(points, points.dropFirst()).flatMap { a, b in
                    (0..<6).map { n in
                        let u = Double(n) / 6
                        return Spot(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u, weight: weight)
                    }
                }
            }
        }.filter { (0...1).contains($0.x) && (0...1).contains($0.y) }, box)
        #endif
    }

    /// 写真の主役を切り抜いた形。見つからなければ nil。
    private static func subject(_ handler: VNImageRequestHandler, _ w: Int, _ h: Int) -> [Double]? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        run(request, handler)
        guard let found = request.results?.first,
              let buffer = try? found.generateScaledMaskForImage(forInstances: found.allInstances, from: handler) else { return nil }
        let image = CIImage(cvPixelBuffer: buffer)
        guard let cg = CIContext().createCGImage(image, from: image.extent) else { return nil }
        let mask = pixels(cg, w, h), share = mask.filter { $0 > 0.5 }.count
        return share > w * h / 50 && share < w * h * 49 / 50 ? mask : nil
    }

    // MARK: 画素

    private static func pixels(_ image: CGImage, _ w: Int, _ h: Int) -> [Double] {
        var bytes = [UInt8](repeating: 0, count: w * h)
        bytes.withUnsafeMutableBytes { raw in
            let c = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                              space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)
            c?.interpolationQuality = .high
            c?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return bytes.map { Double($0) / 255 }
    }

    /// 細かい模様を拾いすぎないように、少しぼかす。
    private static func blurred(_ p: [Double], _ w: Int, _ h: Int) -> [Double] {
        var out = p
        for _ in 0..<2 {
            let src = out
            for y in 1..<(h - 1) {
                for x in 1..<(w - 1) {
                    var sum = 0.0
                    for dy in -1...1 { for dx in -1...1 { sum += src[(y + dy) * w + x + dx] } }
                    out[y * w + x] = sum / 9
                }
            }
        }
        return out
    }
}
