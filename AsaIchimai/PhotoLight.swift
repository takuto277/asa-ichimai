import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// 写真の見せ方。
enum PhotoMode: String, Codable, CaseIterable {
    case color = "色がもどる", light = "光がともる", both = "色と光"
}

/// 「写真」の光の元。小さくした写真と、光を置く場所の候補。
struct PhotoLight {
    let image: UIImage
    /// 暗い白黒。ここから色がもどっていく。
    let gray: UIImage
    /// 元の明るさの白黒。
    private let mono: UIImage
    let spots: [Spot]
    /// 日数や達成率ごとの結果。同じ計算をくり返さない。
    private let cache = Cache()

    private final class Cache {
        var places: [Int: [CGPoint]] = [:]
        var colored: (step: Int, image: UIImage)?
    }

    init?(image: UIImage, spots: [Spot]) {
        guard let (gray, mono) = Self.grays(image) else { return nil }
        self.image = image
        self.gray = gray
        self.mono = mono
        self.spots = spots
    }

    var aspect: Double { image.size.width / image.size.height }

    /// 達成率の分だけ、色のもどった写真。水彩がにじむように、あちこちから広がる。
    @MainActor func colored(_ rate: Double) -> UIImage {
        let step = Int(min(max(rate, 0), 1) * 1000)
        if step == 0 { return gray }
        if step == 1000 { return image }
        if let made = cache.colored, made.step == step { return made.image }
        let rate = Double(step) / 1000
        let box = CGRect(origin: .zero, size: image.size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let mask = stain(rate)
        let made = UIGraphicsImageRenderer(size: image.size, format: format).image { context in
            // 明るさは全体で少しずつ。場所ごとに変えると、顔にシミがあるように見える
            gray.draw(in: box)
            let c = context.cgContext
            c.setAlpha(pow(rate, 0.6))
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            mono.draw(in: box)
            // 色だけが、にじんで広がる
            c.beginTransparencyLayer(auxiliaryInfo: nil)
            c.interpolationQuality = .high
            mask?.draw(in: box)
            image.draw(in: box, blendMode: .sourceIn, alpha: 1)
            c.endTransparencyLayer()
            c.endTransparencyLayer()
        }
        cache.colored = (step, made)
        return made
    }

    /// 色のついた所を表す、小さな絵。色のついた面積が、達成率と同じになる。
    private func stain(_ rate: Double) -> UIImage? {
        let w = 60, h = max(Int((60 / aspect).rounded()), 1)
        // なめらかなでこぼこを作り、低い所から順に色をつける
        func bump(_ x: Double, _ y: Double, _ seed: Int) -> Double {
            let i = Int(x), j = Int(y)
            func ease(_ v: Double) -> Double { v * v * (3 - 2 * v) }
            func at(_ a: Int, _ b: Int) -> Double { noise(seed + a + b * 31) }
            let u = ease(x - Double(i)), v = ease(y - Double(j))
            return (at(i, j) * (1 - u) + at(i + 1, j) * u) * (1 - v) + (at(i, j + 1) * (1 - u) + at(i + 1, j + 1) * u) * v
        }
        let heights = (0..<w * h).map { k in
            let x = Double(k % w), y = Double(k / w)
            return bump(x / 15, y / 15, 501) + 0.4 * bump(x / 6, y / 6, 1501)
        }
        let soft = 0.45
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        for (rank, k) in heights.indices.sorted(by: { heights[$0] < heights[$1] }).enumerated() {
            let alpha = min(max((rate * (1 + soft) - Double(rank) / Double(w * h)) / soft, 0), 1)
            for c in 0..<4 { pixels[k * 4 + c] = UInt8(alpha * 255) }
        }
        guard let data = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                       space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent).map { UIImage(cgImage: $0) }
    }

    /// 1日ずつの場所(左上からの割合)。全体が少しずつ浮かぶよう、順番はばらばらにする。
    @MainActor func places(_ days: Int) -> [CGPoint] {
        if let made = cache.places[days] { return made }
        let chosen = PhotoSpots.choose(spots, count: days, aspect: aspect).map { CGPoint(x: $0.x, y: $0.y) }
        let made = chosen.enumerated().sorted { noise($0.offset + 77) < noise($1.offset + 77) }.map(\.element)
        cache.places[days] = made
        return made
    }

    // MARK: 作る

    /// 選んだ写真から作る。元の大きさの写真は残さず、小さくしたものだけを使う。
    static func make(from data: Data) async -> PhotoLight? {
        await Task.detached(priority: .userInitiated) { () -> PhotoLight? in
            guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let small = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                      kCGImageSourceCreateThumbnailFromImageAlways: true,
                      kCGImageSourceCreateThumbnailWithTransform: true,
                      kCGImageSourceThumbnailMaxPixelSize: 1200,
                  ] as CFDictionary),
                  let photo = framed(small) else { return nil }
            let spots = PhotoSpots.find(photo)
            return PhotoLight(image: UIImage(cgImage: photo), spots: spots)
        }.value
    }

    private static func grays(_ image: UIImage) -> (dark: UIImage, plain: UIImage)? {
        guard let photo = image.cgImage else { return nil }
        let gray = CIImage(cgImage: photo).applyingFilter("CIColorControls", parameters: [
            "inputSaturation": 0, "inputBrightness": -0.12, "inputContrast": 0.75,
        ]).applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0.13, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: 0, y: 0.13, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0.13, w: 0),
        ])
        let plain = CIImage(cgImage: photo).applyingFilter("CIColorControls", parameters: ["inputSaturation": 0])
        let context = CIContext()
        guard let a = context.createCGImage(gray, from: gray.extent), let b = context.createCGImage(plain, from: plain.extent) else { return nil }
        return (UIImage(cgImage: a), UIImage(cgImage: b))
    }

    /// 極端に長い写真は、真ん中を 3:4〜4:3 に切る。透明なところは黒にする。
    private static func framed(_ image: CGImage) -> CGImage? {
        let w = Double(image.width), h = Double(image.height)
        let size = CGSize(width: min(w, h * 4 / 3).rounded(.down), height: min(h, w * 4 / 3).rounded(.down))
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIImage(cgImage: image).draw(in: CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
        }.cgImage
    }

    // MARK: 端末の中に保存する

    private static let folder = URL.applicationSupportDirectory.appending(path: "PhotoLight")
    private static var imageURL: URL { folder.appending(path: "color.jpg") }
    private static var spotsURL: URL { folder.appending(path: "spots.json") }

    static func load() -> PhotoLight? {
        guard let image = (try? Data(contentsOf: imageURL)).flatMap(UIImage.init(data:)),
              let spots = (try? Data(contentsOf: spotsURL)).flatMap({ try? JSONDecoder().decode([Spot].self, from: $0) }) else { return nil }
        return PhotoLight(image: image, spots: spots)
    }

    func save() throws {
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try image.jpegData(compressionQuality: 0.85)?.write(to: Self.imageURL, options: .atomic)
        try JSONEncoder().encode(spots).write(to: Self.spotsURL, options: .atomic)
    }

    static func remove() { try? FileManager.default.removeItem(at: folder) }
}
