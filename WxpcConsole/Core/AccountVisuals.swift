import SwiftUI

struct CompactAccountAction: View {
    let title: String
    let icon: String
    var destructive = false

    var body: some View {
        Label(title, systemImage: icon)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(destructive ? Theme.signal : Theme.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 32)
            .background(
                GlassSurface(
                    shape: RoundedRectangle(cornerRadius: 9, style: .continuous),
                    tint: destructive ? Theme.signal.opacity(0.10) : Theme.surface,
                    tintOpacity: 0.45,
                    blur: 0.25,
                    stroke: destructive ? Theme.signal.opacity(0.4) : Theme.ruleSoft
                )
            )
            .frame(height: 44)
            .contentShape(Rectangle())
    }
}

struct OnlineAvatar: View {
    let urlString: String?
    let name: String
    let online: Bool
    var size: CGFloat = 48
    @State private var avatarColor: Color = Theme.ice
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        AvatarView(urlString: urlString, name: name, size: size)
            .onPreferenceChange(AvatarColorKey.self) { color in
                avatarColor = color.map { Color($0) } ?? Theme.ice
            }
            .background {
                if online {
                    if reduceMotion || scenePhase != .active {
                        RoundedRectangle(cornerRadius: size * 0.22)
                            .stroke(Theme.wechat.opacity(0.5), lineWidth: 1.5)
                            .padding(-3)
                            .overlay(RoundedRectangle(cornerRadius: size * 0.22)
                                .stroke(avatarColor.opacity(0.5), lineWidth: 1.5).padding(-6))
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                            let phase = timeline.date.timeIntervalSinceReferenceDate
                                .truncatingRemainder(dividingBy: 2.6) / 2.6
                            ZStack {
                                wave(phase, color: Theme.wechat)
                                wave((phase + 0.5).truncatingRemainder(dividingBy: 1), color: avatarColor)
                            }
                        }
                    }
                }
            }
            .allowsHitTesting(false)
    }

    private func wave(_ phase: Double, color: Color) -> some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .stroke(color.opacity(0.45 * (1 - phase)), lineWidth: 1.5)
            .scaleEffect(1.04 + 0.28 * phase)
            .shadow(color: color.opacity(0.15 * (1 - phase)), radius: 3)
    }
}