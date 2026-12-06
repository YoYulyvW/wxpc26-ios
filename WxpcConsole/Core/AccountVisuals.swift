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
            .background(destructive ? Theme.signal.opacity(0.06) : Theme.surfaceSunken)
            .overlay(RoundedRectangle(cornerRadius: 9)
                .stroke(destructive ? Theme.signal.opacity(0.4) : Theme.ruleSoft, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .frame(height: 44)
            .contentShape(Rectangle())
    }
}

struct OnlineAvatar: View {
    let urlString: String?
    let name: String
    let online: Bool
    var size: CGFloat = 48
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        AvatarView(urlString: urlString, name: name, size: size)
            .background {
                if online {
                    if reduceMotion || scenePhase != .active {
                        RoundedRectangle(cornerRadius: size * 0.22)
                            .stroke(Theme.wechat.opacity(0.5), lineWidth: 1.5)
                            .padding(-3)
                    } else {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
                            let phase = timeline.date.timeIntervalSinceReferenceDate
                                .truncatingRemainder(dividingBy: 2.6) / 2.6
                            ZStack {
                                wave(phase)
                                wave((phase + 0.5).truncatingRemainder(dividingBy: 1))
                            }
                        }
                    }
                }
            }
            .allowsHitTesting(false)
    }

    private func wave(_ phase: Double) -> some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .stroke(Theme.wechat.opacity(0.45 * (1 - phase)), lineWidth: 1.5)
            .scaleEffect(1.04 + 0.28 * phase)
            .shadow(color: Theme.wechat.opacity(0.15 * (1 - phase)), radius: 3)
    }
}
