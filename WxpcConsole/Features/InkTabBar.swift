import SwiftUI

/// 悬浮玻璃标签栏：整条高 62、左右各留 20、每项最宽 82×52。
/// 选中块的位置完全由 index 推导（拖动只是临时偏移），避免"框没跟上"。
struct InkTabBar: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Binding var index: Int
    let titles: [String]
    let icons: [String]

    private let barHeight: CGFloat = 62
    private let itemHeight: CGFloat = 52
    private let maxItemWidth: CGFloat = 82
    private let pillInset: CGFloat = 4
    private var pillHeight: CGFloat { itemHeight - 4 }

    @State private var dragStartIndex: Int = 0
    @GestureState private var dragTranslation: CGFloat = 0
    @State private var isDragging = false

    private var springCurve: Animation { .spring(response: 0.6, dampingFraction: 0.72) }

    var body: some View {
        GeometryReader { geo in
            let count = max(titles.count, 1)
            let itemWidth = min(maxItemWidth, geo.size.width / CGFloat(count))
            let contentWidth = itemWidth * CGFloat(count)
            let pillWidth = itemWidth - pillInset * 2

            ZStack(alignment: .leading) {
                glassPill(width: pillWidth)
                    .offset(x: pillX(itemWidth: itemWidth) + pillInset, y: 0)
                    .animation(isDragging ? nil : springCurve, value: index)

                HStack(spacing: 0) {
                    ForEach(titles.indices, id: \.self) { i in
                        tabItem(i)
                            .frame(width: itemWidth, height: itemHeight)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if index != i {
                                    index = i
                                    Haptic.tap()
                                }
                            }
                    }
                }
            }
            .frame(width: contentWidth, height: barHeight)
            .background {
                if reduceTransparency {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.surface)
                } else {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.ultraThinMaterial)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [Color.white.opacity(0.65),
                        Color.white.opacity(0.08), Color.white.opacity(0.3)],
                        startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.8)
            )
            .shadow(color: Theme.ink.opacity(0.10), radius: 12, x: 0, y: 6)
            .contentShape(Rectangle())
            .simultaneousGesture(dragGesture(itemWidth: itemWidth))
            .frame(maxWidth: .infinity)
        }
        .frame(height: barHeight)
    }

    private func tabItem(_ i: Int) -> some View {
        let selected = index == i
        return HStack(spacing: 5) {
            Image(systemName: icons[i])
                .font(.system(size: selected ? 20 : 22, weight: .medium))
                .scaleEffect(selected ? 1.0 : 0.96)
            if selected {
                Text(titles[i])
                    .font(.system(size: 12, weight: .semibold))
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .move(edge: .trailing)).combined(with: .scale(scale: 0.9)),
                            removal: .opacity.combined(with: .scale(scale: 0.9))
                        )
                    )
            }
        }
        .foregroundStyle(selected ? Theme.ink : Theme.ink3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(springCurve, value: index)
    }

    private func glassPill(width: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
            .fill(Theme.surface.opacity(reduceTransparency ? 1 : 0.12))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .fill(Color.white.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.7), Color.white.opacity(0.12)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .inset(by: 1.5)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8)
            )
            .frame(width: width, height: pillHeight)
            .shadow(color: Theme.ink.opacity(0.06), radius: 4, x: 0, y: 1)
    }

    /// 位置只由 index 决定；拖动时临时叠加手指位移。
    private func pillX(itemWidth: CGFloat) -> CGFloat {
        let base = CGFloat(isDragging ? dragStartIndex : index) * itemWidth
        let raw = base + (isDragging ? dragTranslation : 0)
        let maxX = itemWidth * CGFloat(max(titles.count - 1, 0))
        return min(max(raw, 0), maxX)
    }

    private func dragGesture(itemWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .updating($dragTranslation) { value, state, _ in
                state = value.translation.width
            }
            .onChanged { _ in
                if !isDragging {
                    dragStartIndex = index
                    isDragging = true
                    Haptic.tap()
                }
            }
            .onEnded { value in
                let raw = CGFloat(dragStartIndex) * itemWidth + value.translation.width
                let clamped = min(max(Int((raw / itemWidth).rounded()), 0), titles.count - 1)
                isDragging = false
                index = clamped
                Haptic.tap()
            }
    }
}