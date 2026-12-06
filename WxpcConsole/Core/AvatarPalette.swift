import SwiftUI
import UIKit

struct AvatarColorKey: PreferenceKey {
    static var defaultValue: UIColor? = nil
    static func reduce(value: inout UIColor?, nextValue: () -> UIColor?) {
        if let next = nextValue() { value = next }
    }
}

/// Quantized dominant chromatic bucket; avoid white/black backgrounds.
enum AvatarPalette {
    static func dominant(_ image: UIImage) -> UIColor? {
        guard let cg = image.cgImage else { return nil }
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }
        var buckets: [Int: (score: Double, r: Double, g: Double, b: Double, count: Int)] = [:]
        for i in stride(from: 0, to: pixels.count, by: 4) {
            guard pixels[i + 3] > 200 else { continue }
            let r = Double(pixels[i]) / 255, g = Double(pixels[i + 1]) / 255, b = Double(pixels[i + 2]) / 255
            let hi = max(r, max(g, b)), lo = min(r, min(g, b))
            let saturation = hi > 0 ? (hi - lo) / hi : 0
            guard hi > 0.15, saturation > 0.18 else { continue }
            let key = (Int(r * 7) << 6) | (Int(g * 7) << 3) | Int(b * 7)
            var bucket = buckets[key] ?? (0, 0, 0, 0, 0)
            bucket.score += 0.5 + saturation
            bucket.r += r; bucket.g += g; bucket.b += b; bucket.count += 1
            buckets[key] = bucket
        }
        guard let winner = buckets.values.max(by: { $0.score < $1.score }) else { return nil }
        let n = Double(winner.count)
        return UIColor(red: CGFloat(winner.r / n), green: CGFloat(winner.g / n),
                       blue: CGFloat(winner.b / n), alpha: 1)
    }
}
