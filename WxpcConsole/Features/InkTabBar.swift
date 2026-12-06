import SwiftUI

/// 悬浮玻璃标签栏：整条高 62、左右各留 20、每项最宽 82×52。
/// 选中项是一块可按住拖动的玻璃胶囊，切换用 600ms 弹簧曲线。
/// 结构照搬「海鲜台账」的 InkTabBar，只把配色接到本应用的 Theme 上。
struct InkTabBar: View {
    @Binding var index: Int
    let titles: [String]
    let icons: [String]

    private let barHeight: CGFloat = 62
    private let itemHeight: CGFloat = 52
    private let maxItemWidth: CGFloat = 82
    private let pillInset: CGFloat = 4
    private var pillHeight: CGFloat { itemHeight - 4 }

    @State private var dragStartIndex: Int = 0
    @State private var pillIndex: CGFloat = 0
    @GestureState private var dragTranslation: CGFloat = 0
    @State private var isDragging = false

    private var springCurve: Animation { .spring(response: 0.6, dampingFraction: 0.72) }

    var body: some View {
        GeometryReader { geo in
            let count = max(titles.count, 1)
            let itemWidth = min(maxItemWidth, geo.size.width / CGFloat(count))
            let contentWidth = itemWidth * CGFloat(count)
            let leading: CGFloat = 0
            let pillWidth = itemWidth - pillInset * 2

            ZStack(alignment: .leading) {
                glassPill(width: pillWidth)
                    .offset(x: leading + pillOffset(itemWidth: itemWidth) + pillInset, y: 0)

                HStack(spacing: 0) {
                    ForEach(titles.indices, id: \.self) { i in
                        tabItem(i)
                            .frame(width: itemWidth, height: itemHeight)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(springCurve) {
                                    pillIndex = CGFloat(i)
                                    index = i
                                }
                                Haptic.tap()
                            }
                    }
                }
                .padding(.leading, leading)
            }
            .frame(width: contentWidth, height: barHeight)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(.regularMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: 26, style: .continuous)
                            .fill(Theme.surface.opacity(0.35))
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(Theme.ruleSoft.opacity(0.9), lineWidth: 0.8)
            )
            .shadow(color: Theme.ink.opacity(0.10), radius: 12, x: 0, y: 6)
            .contentShape(Rectangle())
            .simultaneousGesture(dragGesture(itemWidth: itemWidth))
            .frame(maxWidth: .infinity)
        }
        .frame(height: barHeight)
        .onAppear { pillIndex = CGFloat(index) }
        .onChange(of: index) { value in
            if !isDragging {
                withAnimation(springCurve) { pillIndex = CGFloat(value) }
            }
        }
        .onChange(of: titles.count) { count in
            // 页签数量变化时把胶囊收回合法范围
            if Int(pillIndex.rounded()) > count - 1 {
                pillIndex = CGFloat(max(count - 1, 0))
            }
        }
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
            .fill(.ultraThinMaterial)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .fill(Theme.surface.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Theme.ruleSoft, Theme.ruleSoft.opacity(0.25)],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .inset(by: 1.5)
                    .strokeBorder(Theme.surface.opacity(0.35), lineWidth: 0.8)
            )
            .frame(width: width, height: pillHeight)
            .shadow(color: Theme.ink.opacity(0.06), radius: 4, x: 0, y: 1)
            .animation(springCurve, value: index)
    }

    private func pillOffset(itemWidth: CGFloat) -> CGFloat {
        let raw: CGFloat
        if isDragging {
            raw = CGFloat(dragStartIndex) * itemWidth + dragTranslation
        } else {
            raw = pillIndex * itemWidth
        }
        let minX: CGFloat = 0
        let maxX = itemWidth * CGFloat(max(titles.count - 1, 0))
        return min(max(raw, minX), maxX)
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
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    pillIndex = min(max(raw / itemWidth, 0), CGFloat(titles.count - 1))
                    isDragging = false
                }
                withAnimation(springCurve) {
                    pillIndex = CGFloat(clamped)
                    index = clamped
                }
                Haptic.tap()
            }
    }
}
