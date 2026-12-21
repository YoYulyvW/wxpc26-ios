import SwiftUI
import UIKit

struct StatTile: View {
    let label: String
    let value: String
    var tint: Color = Theme.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)
            Text(value)
                .font(Theme.number(28))
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StatusPill: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .overlay(
                Capsule().stroke(color.opacity(0.55), lineWidth: 1)
            )
    }
}

/// 在线时长气泡：紧跟在 wxid 右侧，浅底细边，不用红色也不用渐变。
struct OnlineBadge: View {
    let text: String
    var tint: Color = Theme.jade

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .medium).monospacedDigit())
            .foregroundStyle(tint)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.12)))
            .overlay(Capsule().stroke(tint.opacity(0.35), lineWidth: 0.8))
    }
}

struct KeyValueRow: View {
    let key: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(key)
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
    }
}

struct RowLink<Destination: View>: View {
    let icon: String
    let title: String
    var detail: String = ""
    @ViewBuilder var destination: () -> Destination

    var body: some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: Theme.s3) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 24)
                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.ink)
                Spacer()
                if !detail.isEmpty {
                    Text(detail)
                        .font(Theme.label())
                        .foregroundStyle(Theme.ink3)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowPressStyle())
    }
}

struct InkField: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""
    var secure: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)
            Group {
                if secure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .font(.system(size: 15, weight: .medium))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled(true)
            .padding(.horizontal, 12)
            .frame(height: 44)
            .background(Theme.surfaceSunken)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.ruleSoft, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
    }
}

/// 可折叠卡片：默认收起，标题右侧显示摘要，点一下展开。
struct CollapsibleCard<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    /// 收起时右侧显示的状态：已连接 / 连接失败 / 未配置
    var statusText: String = ""
    var statusColor: Color = Theme.ink3
    @Binding var expanded: Bool
    @ViewBuilder var content: Content

    private var expandSpring: Animation {
        reduceMotion ? .easeOut(duration: 0.14) : .spring(response: 0.34, dampingFraction: 0.86)
    }

    var body: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Button {
                    withAnimation(expandSpring) { expanded.toggle() }
                    Haptic.tap()
                } label: {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        Spacer(minLength: 8)
                        if !statusText.isEmpty && !expanded {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(statusColor)
                                    .frame(width: 5, height: 5)
                                Text(statusText)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(statusColor)
                                    .lineLimit(1)
                            }
                        }
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.ink3)
                            .rotationEffect(.degrees(expanded ? 90 : 0))
                    }
                    .frame(height: 30)
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowPressStyle())

                if expanded {
                    content
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                }
            }
            .animation(expandSpring, value: expanded)
        }
    }
}

/// Token 输入：平时脱敏只读，点「显示」看全量，点「编辑」才进普通键盘（不用密码键盘）。
struct MaskedTokenField: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""

    @State private var editing = false
    @State private var revealed = false

    private var masked: String {
        guard !text.isEmpty else { return "未设置" }
        if text.count <= 10 { return String(repeating: "•", count: max(6, text.count)) }
        return text.prefix(4) + String(repeating: "•", count: 8) + text.suffix(4)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)

            if editing {
                HStack(spacing: 8) {
                    TextField(placeholder, text: $text)
                        .font(.system(size: 14, weight: .medium).monospacedDigit())
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .padding(.horizontal, 12)
                        .frame(height: 44)
                        .background(Theme.surfaceSunken)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                .stroke(Theme.ruleSoft, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    Button("完成") {
                        editing = false
                        Haptic.tap()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.jade)
                    .buttonStyle(PressableTextStyle())
                }
            } else {
                HStack(spacing: 8) {
                    Text(revealed ? text : masked)
                        .font(.system(size: 13, weight: .medium).monospacedDigit())
                        .foregroundStyle(text.isEmpty ? Theme.ink3 : Theme.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    if !text.isEmpty {
                        Button(revealed ? "隐藏" : "显示") {
                            revealed.toggle()
                            Haptic.tap()
                        }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.ink3)
                        .buttonStyle(PressableTextStyle())
                    }
                    Button("编辑") {
                        editing = true
                        revealed = false
                        Haptic.tap()
                    }
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.jade)
                    .buttonStyle(PressableTextStyle())
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(Theme.surfaceSunken)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                        .stroke(Theme.ruleSoft, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            }
        }
    }
}

struct JSONTextView: View {
    let value: JSONValue
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView([.horizontal, .vertical]) {
                Text(value.prettyJSON)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.ink2)
                    .textSelection(.enabled)
                    .padding(10)
            }
            .frame(maxHeight: 300)
            .background(Theme.surfaceSunken)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.ruleSoft, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))

            Button {
                UIPasteboard.general.string = value.prettyJSON
                copied = true
                Haptic.tap()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { copied = false }
            } label: {
                Text(copied ? "已复制" : "复制 JSON")
                    .font(Theme.label())
                    .foregroundStyle(Theme.jade)
            }
            .buttonStyle(.plain)
        }
    }
}

struct EmptyHint: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(Theme.ink3)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 20)
    }
}

struct InsecureWarning: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 13, weight: .semibold))
            Text("当前走明文 HTTP，建议只在内网或可信 Wi-Fi 下使用")
                .font(.system(size: 12))
        }
        .foregroundStyle(Theme.signal)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.signal.opacity(0.45), lineWidth: 1)
        )
    }
}

struct ErrorBanner: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.system(size: 12))
            .foregroundStyle(Theme.signal)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.signal.opacity(0.45), lineWidth: 1)
            )
    }
}

struct RawJSONView: View {
    let title: String
    let value: JSONValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Card { JSONTextView(value: value) }
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(value.flattened(), id: \.0) { pair in
                            KeyValueRow(key: pair.0, value: pair.1)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// 头像：有 URL 异步加载，没有就用昵称首字。
struct AvatarView: View {
    let urlString: String?
    let name: String
    var size: CGFloat = 44

    private var initial: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }

    var body: some View {
        Group {
            if let urlString = urlString, !urlString.isEmpty {
                let secure = urlString.replacingOccurrences(of: "http://", with: "https://")
                if let url = URL(string: secure) {
                    RemoteImage(url: url)
                } else {
                    fallback
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.22, style: .continuous))
    }

    private var fallback: some View {
        ZStack {
            Theme.surfaceSunken
            Text(initial.isEmpty ? "微" : initial)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(Theme.ink2)
        }
    }
}

/// 多账号选择：公众号 / 小程序 / 调试台都要指定用哪个微信去请求。
struct AccountPicker: View {
    @Binding var wxid: String
    let accounts: [Session]

    var body: some View {
        HStack(spacing: Theme.s2) {
            Text("账号")
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)
            Spacer()
            if accounts.isEmpty {
                Text("无在线账号")
                    .font(Theme.label())
                    .foregroundStyle(Theme.signal)
            } else {
                Picker("", selection: $wxid) {
                    ForEach(accounts) { account in
                        Text(account.title + " · " + account.wxid).tag(account.wxid)
                    }
                }
                .pickerStyle(.menu)
                .tint(Theme.ink)
            }
        }
        .frame(height: 36)
    }
}

@MainActor
func loadAccounts(base: String, token: String) async -> [Session] {
    guard let data = try? await APIClient.shared.call(
        path: "/api/Login/List", method: "GET", base: base, token: token) else { return [] }
    return Session.list(from: data).filter { !$0.wxid.isEmpty }
}
