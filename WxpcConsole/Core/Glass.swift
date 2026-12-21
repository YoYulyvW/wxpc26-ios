import SwiftUI
import UIKit

/// 液态玻璃底：系统材质模糊 + 主题色薄染 + 纯色细描边（不用渐变）。
/// 依据 qyin-liquid-glass：只折射可靠背景，减少透明度时退回实色，保持原布局与命中区。
struct GlassSurface<S: InsettableShape>: View {
    let shape: S
    var tint: Color = Theme.surface
    var tintOpacity: Double = 0.45
    var blur: Double = 0.3
    var stroke: Color? = nil

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(Theme.surface)
            } else {
                GlassBackdrop(dark: colorScheme == .dark, blur: blur)
                shape.fill(tint.opacity(tintOpacity))
            }
        }
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                stroke ?? (colorScheme == .dark ? Color.white.opacity(0.30) : Color.black.opacity(0.14)),
                lineWidth: 0.8
            )
        )
        .overlay(
            shape.inset(by: 1)
                .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.5), lineWidth: 0.7)
        )
    }
}

/// 玻璃分段切换：滑动镜片 + 轻触反馈，替代系统 segmented picker。
struct GlassSegmented<T: Hashable>: View {
    @Binding var selection: T
    let options: [(value: T, label: String)]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options.indices, id: \.self) { i in
                let option = options[i]
                let selected = selection == option.value
                Button {
                    guard selection != option.value else { return }
                    if reduceMotion {
                        selection = option.value
                    } else {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) {
                            selection = option.value
                        }
                    }
                    Haptic.tap()
                } label: {
                    Text(option.label)
                        .font(.system(size: 13, weight: selected ? .semibold : .medium))
                        .foregroundStyle(selected ? Theme.ink : Theme.ink2)
                        .frame(maxWidth: .infinity)
                        .frame(height: 34)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(Theme.surface.opacity(0.85))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .strokeBorder(Theme.ruleSoft, lineWidth: 1)
                                    )
                                    .matchedGeometryEffect(id: "glassSeg", in: ns)
                                    .shadow(color: Theme.ink.opacity(0.08), radius: 3, x: 0, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(option.label)
                .accessibilityAddTraits(selected ? AccessibilityTraits.isSelected : AccessibilityTraits())
            }
        }
        .padding(3)
        .background(
            GlassSurface(
                shape: RoundedRectangle(cornerRadius: 12, style: .continuous),
                tint: Theme.surfaceSunken,
                tintOpacity: 0.35,
                blur: 0.25
            )
        )
    }
}

/// 玻璃胶囊小按钮（如「显示 / 编辑」「扫码登录」），带按压回弹。
struct GlassChip: View {
    let title: String
    var icon: String? = nil
    var tint: Color = Theme.ink
    var filled: Bool = false
    let action: () -> Void

    var body: some View {
        Button {
            Haptic.tap()
            action()
        } label: {
            HStack(spacing: 4) {
                if let icon = icon {
                    Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                }
                Text(title).font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(filled ? Theme.primaryText : tint)
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background(
                Group {
                    if filled {
                        Capsule().fill(Theme.primaryFill)
                    } else {
                        GlassSurface(shape: Capsule(), tint: Theme.surface, tintOpacity: 0.45, blur: 0.25)
                    }
                }
            )
            .contentShape(Capsule())
        }
        .buttonStyle(GlassPressStyle())
    }
}

/// 通用按压回弹：缩放 + 透明度，遵循减少动态效果。
struct GlassPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        return configuration.label
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.72),
                       value: configuration.isPressed)
    }
}
