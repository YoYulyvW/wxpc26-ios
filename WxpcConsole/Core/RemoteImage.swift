import SwiftUI
import UIKit

final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 200
    }

    func get(_ key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func set(_ key: String, _ image: UIImage) {
        cache.setObject(image, forKey: key as NSString)
    }
}

/// 头像用 URLSession 直接拉，避免 AsyncImage 在自签环境里静默失败。
struct RemoteImage: View {
    let url: URL

    @State private var image: UIImage?
    @State private var dominantColor: UIColor?

    var body: some View {
        Group {
            if let image = image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Theme.surfaceSunken
            }
        }
        .preference(key: AvatarColorKey.self, value: dominantColor)
        .task(id: url.absoluteString) {
            await load()
        }
    }

    private func load() async {
        if let cached = ImageCache.shared.get(url.absoluteString) {
            image = cached
            dominantColor = AvatarPalette.dominant(cached)
            return
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 16_4 like Mac OS X)", forHTTPHeaderField: "User-Agent")
        request.setValue("image/*", forHTTPHeaderField: "Accept")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let decoded = UIImage(data: data) else { return }
        ImageCache.shared.set(url.absoluteString, decoded)
        image = decoded
        dominantColor = AvatarPalette.dominant(decoded)
    }
}
