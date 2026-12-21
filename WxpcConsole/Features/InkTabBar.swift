import SwiftUI

/// 悬浮玻璃标签栏：整条高 62、左右各留 20、每项最宽 82×52。
/// 镜片位置由 index 推导，拖动时连续跟手（带端点阻力和速度拉伸），松手吸附最近项。
struct InkTabBar: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    private var dark: Bool { colorScheme == .dark }
    @Binding var index: Int
    let titles: [String]
    let icons: [String]
    /// 由上层显式传入，保证设置变更能立刻刷新真实标签栏。
    var glassOpacity: Double = 1.0
    var glassBlur: Double = 0.0

    private let barHeight: CGFloat = 62
    private let itemHeight: CGFloat = 52
    private let maxItemWidth: CGFloat = 82
    private let pillInset: CGFloat = 4
    private var pillHeight: CGFloat { itemHeight - 4 }

    @State private var dragStartIndex: Int = 0
    @State private var dragOffset: CGFloat = 0
    @State private var dragStretch: CGFloat = 0
    @State private var isDragging = false
    @State private var pressIndex: Int? = nil

    private var followSpring: Animation {
        reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.42, dampingFraction: 0.78)
    }
    private var releaseSpring: Animation {
        reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.5, dampingFraction: 0.8)
    }

    var body: some View {
        GeometryReader { geo in
            let count = max(titles.count, 1)
            let itemWidth = min(maxItemWidth, geo.size.width / CGFloat(count))
            let contentWidth = itemWidth * CGFloat(count)
            let pillWidth = itemWidth - pillInset * 2
            let lensCenter = lensCenterX(itemWidth: itemWidth, contentWidth: contentWidth)

            ZStack(alignment: .leading) {
                glassPill(width: pillWidth, pressed: pressIndex != nil)
                    .scaleEffect(x: 1 + (isDragging ? dragStretch : 0),
                                 y: pressIndex != nil ? 1.05 : 1,
                                 anchor: .center)
                    .offset(x: lensCenter - pillWidth / 2, y: 0)
                    .animation(isDragging ? nil : releaseSpring, value: index)

                HStack(spacing: 0) {
                    ForEach(titles.indices, id: \.self) { i in
                        tabItem(i, lensCenter: lensCenter, itemWidth: itemWidth)
                            .frame(width: itemWidth, height: itemHeight)
                            .contentShape(Rectangle())
                    }
                }
            }
            .frame(width: contentWidth, height: barHeight)
            .background {
                if reduceTransparency {
                    RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Theme.surface)
                } else {
                    GlassBackdrop(dark: dark, blur: glassBlur)
                        .overlay(Theme.surface.opacity((1 - glassOpacity) * 0.55))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(dark ? Color.white.opacity(0.28) : Color.black.opacity(0.20), lineWidth: 0.8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .inset(by: 1)
                    .strokeBorder(Color.white.opacity(dark ? 0.14 : 0.55), lineWidth: 0.7)
            )
            .shadow(color: Color.black.opacity(dark ? 0.28 : 0.13), radius: 14, x: 0, y: 7)
            .shadow(color: Color.black.opacity(dark ? 0.16 : 0.06), radius: 2, x: 0, y: 1)
            .contentShape(Rectangle())
            .gesture(dragGesture(itemWidth: itemWidth, count: count))
            .frame(maxWidth: .infinity)
        }
        .frame(height: barHeight)
    }

    private func tabItem(_ i: Int, lensCenter: CGFloat, itemWidth: CGFloat) -> some View {
        let selected = index == i
        let center = (CGFloat(i) + 0.5) * itemWidth
        let proximity = max(0, 1 - abs(lensCenter - center) / itemWidth)
        let iconScale = reduceMotion ? 1.0 : (selected ? 1.18 : 0.94 + 0.10 * proximity)
        let textScale = reduceMotion ? 1.0 : (1.0 + 0.08 * proximity)
        return HStack(spacing: 5) {
            Image(systemName: icons[i])
                .font(.system(size: 20, weight: .medium))
                .scaleEffect(iconScale)
            if selected {
                Text(titles[i])
                    .font(.system(size: 12, weight: .semibold))
                    .scaleEffect(textScale)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
        }
        .foregroundStyle(selected ? Theme.ink : Theme.ink3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(reduceMotion ? nil : followSpring, value: index)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(titles[i])
        .accessibilityAddTraits(selected ? AccessibilityTraits.isButton.union(.isSelected) : AccessibilityTraits.isButton)
        .accessibilityAction {
            if index != i {
                index = i
                Haptic.tap()
            }
        }
    }

    private func glassPill(width: CGFloat, pressed: Bool) -> some View {
        RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
            .fill(Theme.surface.opacity(reduceTransparency ? 1 : 0.55))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .strokeBorder(dark ? Color.white.opacity(0.45) : Color.black.opacity(0.10), lineWidth: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.pillRadius, style: .continuous)
                    .inset(by: 1.5)
                    .strokeBorder(Color.white.opacity(dark ? 0.10 : 0.5), lineWidth: 0.8)
            )
            .frame(width: width, height: pillHeight)
            .shadow(color: Theme.ink.opacity(pressed ? 0.10 : 0.06), radius: pressed ? 6 : 4, x: 0, y: 1)
    }

    /// 镜片中心：拖动时 = 起点中心 + 位移（越界带阻力），否则 = 当前选中项中心。
    private func lensCenterX(itemWidth: CGFloat, contentWidth: CGFloat) -> CGFloat {
        let minC = itemWidth / 2
        let maxC = contentWidth - itemWidth / 2
        guard isDragging else {
            return min(max((CGFloat(index) + 0.5) * itemWidth, minC), maxC)
        }
        var c = (CGFloat(dragStartIndex) + 0.5) * itemWidth + dragOffset
        if c < minC { c = minC - (minC - c) * 0.35 }
        if c > maxC { c = maxC + (c - maxC) * 0.35 }
        return min(max(c, minC), maxC)
    }

    private func indexAt(_ x: CGFloat, itemWidth: CGFloat, count: Int) -> Int {
        min(max(Int(x / itemWidth), 0), count - 1)
    }

    private func dragGesture(itemWidth: CGFloat, count: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if !isDragging {
                    if abs(value.translation.width) > 8 {
                        isDragging = true
                        dragStartIndex = index
                        pressIndex = nil
                        Haptic.tap()
                    } else {
                        pressIndex = indexAt(value.location.x, itemWidth: itemWidth, count: count)
                    }
                }
                if isDragging {
                    dragOffset = value.translation.width
                    let velocity = value.predictedEndTranslation.width - value.translation.width
                    dragStretch = reduceMotion ? 0 : min(0.16, abs(velocity) / (itemWidth * 5))
                }
            }
            .onEnded { value in
                pressIndex = nil
                if isDragging {
                    let raw = (CGFloat(dragStartIndex) + 0.5) * itemWidth + value.translation.width
                    let target = min(max(Int(raw / itemWidth), 0), count - 1)
                    dragStretch = 0
                    withAnimation(releaseSpring) {
                        isDragging = false
                        dragOffset = 0
                    }
                    if target != index {
                        index = target
                        Haptic.tap()
                    }
                } else {
                    let target = indexAt(value.location.x, itemWidth: itemWidth, count: count)
                    if target != index {
                        index = target
                        Haptic.tap()
                    }
                }
            }
    }
}
