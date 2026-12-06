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
        .buttonStyle(.plain)
    }
}

struct InkField: View {
    let title: String
    @Binding var text: String
    var placeholder: String = ""
    var secure: Bool = false
    /// 长按菜单在某些自签环境下会被系统剪贴板授权挡住，这里给一个系统级粘贴控件兜底。
    var pasteEnabled: Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.label())
                .foregroundStyle(Theme.ink3)
            HStack(spacing: 8) {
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

                if pasteEnabled {
                    PasteButton(payloadType: String.self) { strings in
                        if let value = strings.first {
                            text = value.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                    .labelStyle(.iconOnly)
                    .tint(Theme.ink)
                    .frame(width: 44, height: 44)
                    .background(Theme.surfaceSunken)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                }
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
