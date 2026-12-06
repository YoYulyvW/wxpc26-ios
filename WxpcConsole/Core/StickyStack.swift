import SwiftUI

/// Geometry is measured on the natural layout slot, outside the transformed content.
enum StickyStackGeometry {
    static func overflows(_ frames: [Int: CGRect], viewport: CGFloat) -> Bool {
        guard viewport > 0, let top = frames.values.map({ $0.minY }).min(),
              let bottom = frames.values.map({ $0.maxY }).max() else { return false }
        return bottom - top > viewport + 1
    }

    static func depth(_ index: Int, frames: [Int: CGRect]) -> CGFloat {
        guard let frame = frames[index], frame.height > 0 else { return 0 }
        return frames.reduce(CGFloat(0)) { result, entry in
            guard entry.key > index else { return result }
            let coverage = (CGFloat(index) * 10 + frame.height - entry.value.minY) / frame.height
            return result + min(1, max(0, (coverage - 1.0 / 3.0) / (2.0 / 3.0)))
        }
    }
}

struct StickyStackItem<Content: View>: View {
    let index: Int
    let frames: [Int: CGRect]
    let enabled: Bool
    let coordinateSpace: String
    @ViewBuilder var content: Content

    private var depth: CGFloat { enabled ? StickyStackGeometry.depth(index, frames: frames) : 0 }
    private var offset: CGFloat {
        guard enabled, let frame = frames[index] else { return 0 }
        return max(0, CGFloat(index) * 10 - frame.minY)
    }

    var body: some View {
        ZStack(alignment: .top) {
            content
                .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius)
                    .fill(Color.black.opacity(1 - pow(0.78, Double(depth))))
                    .allowsHitTesting(false))
                .scaleEffect(max(0.5, pow(CGFloat(0.94), depth)), anchor: .top)
                .offset(y: offset)
        }
        .background(GeometryReader { geometry in
            Color.clear.preference(key: AccountCardFramesKey.self,
                value: [index: geometry.frame(in: .named(coordinateSpace))])
        })
        .zIndex(Double(index))
    }
}
