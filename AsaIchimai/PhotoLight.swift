import ImageIO
import SwiftUI
import UniformTypeIdentifiers

/// 「写真」の光の元。暗い白黒にした写真と、光を置く場所の候補。
struct PhotoLight {
    let image: UIImage
    let spots: [Spot]
    /// 日数ごとの場所。同じ計算をくり返さない。
    private let cache = Cache()

    init(image: UIImage, spots: [Spot]) { self.image = image; self.spots = spots }

    private final class Cache { var places: [Int: [CGPoint]] = [:] }

    var aspect: Double { image.size.width / image.size.height }

    /// 1日ずつの場所(左上からの割合)。全体が少しずつ浮かぶよう、順番はばらばらにする。
    @MainActor func places(_ days: Int) -> [CGPoint] {
        if let made = cache.places[days] { return made }
        let chosen = PhotoSpots.choose(spots, count: days, aspect: aspect).map { CGPoint(x: $0.x, y: $0.y) }
        let made = chosen.enumerated().sorted { noise($0.offset + 77) < noise($1.offset + 77) }.map(\.element)
        cache.places[days] = made
        return made
    }

    // MARK: 作る

    /// 選んだ写真から作る。元の写真は残さず、小さく暗い白黒にしたものだけを使う。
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
            guard !spots.isEmpty else { return nil }
            let gray = CIImage(cgImage: photo).applyingFilter("CIColorControls", parameters: [
                "inputSaturation": 0, "inputBrightness": -0.12, "inputContrast": 0.75,
            ]).applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: 0.13, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: 0.13, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: 0.13, w: 0),
            ])
            guard let made = CIContext().createCGImage(gray, from: gray.extent) else { return nil }
            return PhotoLight(image: UIImage(cgImage: made), spots: spots)
        }.value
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
    private static var imageURL: URL { folder.appending(path: "photo.jpg") }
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
