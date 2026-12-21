import SwiftUI
import UIKit

/// 设计基调：微信网关的「值班台」——纸色底、墨线、等宽数字、朱红戳记。
/// 所有颜色都是动态色：亮色/暗色各一组，跟随系统切换，不写死深色。
enum Theme {
    static let paper = dyn(0xF3F0E7, 0x111314)
    static let surface = dyn(0xFBF9F4, 0x1B1E1F)
    static let surfaceSunken = dyn(0xEDE9DE, 0x161819)
    static let ink = dyn(0x17191A, 0xE9E7E0)
    static let ink2 = dyn(0x4A4F50, 0xA7ADAB)
    static let ink3 = dyn(0x7B807D, 0x808786)
    static let rule = dyn(0xC9C2AF, 0x3B403F)
    static let ruleSoft = dyn(0xDCD5C2, 0x2B3030)
    static let signal = dyn(0xBF3A28, 0xE25843)
    static let jade = dyn(0x1D5C4E, 0x63B79B)
    static let wechat = dyn(0x07C160, 0x3DDC84)
    static let ice = dyn(0x8FAEB6, 0x8FB6BE)
    static let primaryFill = dyn(0x17191A, 0x2A3031)
    static let primaryText = dyn(0xFAF7EF, 0xEDEAE2)

    static let radius: CGFloat = 10
    static let cardRadius: CGFloat = 14
    static let pillRadius: CGFloat = 18

    static let s1: CGFloat = 4
    static let s2: CGFloat = 8
    static let s3: CGFloat = 12
    static let s4: CGFloat = 16
    static let s5: CGFloat = 24
    static let s6: CGFloat = 32

    static func number(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }

    static func title(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold)
    }

    static func label() -> Font { .system(size: 12, weight: .medium) }

    private static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { traits in
            UIColor(hexValue: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hexValue: UInt32) {
        self.init(
            red: CGFloat((hexValue >> 16) & 0xFF) / 255,
            green: CGFloat((hexValue >> 8) & 0xFF) / 255,
            blue: CGFloat(hexValue & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

/// 纸色底 + 极淡横纹，接近值班表/回单纸。
struct PaperBackground: View {
    var body: some View {
        ZStack {
            Theme.paper
            GeometryReader { proxy in
                Path { path in
                    var y: CGFloat = 0
                    while y < proxy.size.height {
                        path.move(to: CGPoint(x: 0, y: y))
                        path.addLine(to: CGPoint(x: proxy.size.width, y: y))
                        y += 4
                    }
                }
                .stroke(Theme.ink.opacity(0.02), lineWidth: 0.5)
            }
        }
        .ignoresSafeArea()
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = Theme.s4
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous),
                    tint: Theme.surface,
                    tintOpacity: 0.55,
                    blur: 0.3,
                    stroke: Theme.ruleSoft
                )
            )
    }
}

struct Tag: View {
    let text: String
    var color: Color = Theme.jade

    var body: some View {
        Text(text)
            .font(Theme.label())
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(color.opacity(0.55), lineWidth: 1)
            )
    }
}

struct InkDivider: View {
    var body: some View {
        Rectangle()
            .fill(Theme.ruleSoft)
            .frame(height: 1)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Theme.primaryText)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous),
                    tint: Theme.primaryFill,
                    tintOpacity: 0.86,
                    blur: 0.25
                )
            )
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(Theme.signal)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous),
                    tint: Theme.surface,
                    tintOpacity: 0.5,
                    blur: 0.3,
                    stroke: Theme.signal
                )
            )
            .opacity(configuration.isPressed ? 0.78 : 1)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous),
                    tint: Theme.surfaceSunken,
                    tintOpacity: 0.45,
                    blur: 0.3,
                    stroke: Theme.ruleSoft
                )
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.72), value: configuration.isPressed)
    }
}

/// 列表行按压反馈：浅底 + 轻微收缩，点击后由导航接管。
struct RowPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 4)
            .background(
                Group {
                    if configuration.isPressed {
                        GlassSurface(
                            shape: RoundedRectangle(cornerRadius: 8, style: .continuous),
                            tint: Theme.surfaceSunken,
                            tintOpacity: 0.5,
                            blur: 0.2
                        )
                    }
                }
            )
            .opacity(configuration.isPressed ? 0.88 : 1)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

/// 小号文字按钮（显示/隐藏/编辑/完成）的按压反馈。
struct PressableTextStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 6)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .background(
                Capsule().fill(configuration.isPressed ? Theme.surface.opacity(0.7) : Color.clear)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(response: 0.24, dampingFraction: 0.75), value: configuration.isPressed)
    }
}

enum Haptic {
    static func tap() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
}
