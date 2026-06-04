import UIKit

final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache()

    private let dir: URL?

    private init() {
        dir = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)?
            .appendingPathComponent("WidgetThumbnails")
        if let d = dir {
            try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        }
    }

    func thumbnail(photoID: UUID?, imageData: Data?, size: Size) -> Data? {
        guard let photoID else { return nil }
        guard let dir else { return nil }

        let cacheFile = dir.appendingPathComponent("\(photoID.uuidString)_\(size.rawValue).jpg")

        if let cached = try? Data(contentsOf: cacheFile) { return cached }

        guard let imageData, let image = UIImage(data: imageData) else { return nil }
        let resized = image.resized(maxDimension: size.maxDimension)
        guard let jpeg = resized.jpegData(compressionQuality: 0.8) else { return nil }
        try? jpeg.write(to: cacheFile)
        return jpeg
    }

    enum Size: String {
        case small = "small"  // 200 px — list thumbnails
        case hero  = "hero"   // 400 px — systemSmall background

        var maxDimension: CGFloat {
            switch self {
            case .small: return 200
            case .hero:  return 400
            }
        }
    }
}
