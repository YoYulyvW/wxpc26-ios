import SwiftUI

/// 网关控制面：状态、续传、设备、转发、程序更新。
struct GatewayView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var health: JSONValue?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                statusCard
                if let error = error { ErrorBanner(message: error) }
                Card(padding: Theme.s3) {
                    VStack(spacing: 0) {
                        RowLink(icon: "qrcode", title: "会话与续传", detail: "出码 / 快照 / TTL") { LoginView() }
                        InkDivider()
                        RowLink(icon: "iphone.gen3", title: "设备管理", detail: "备注 / 忘记") { DevicesView() }
                        InkDivider()
                        RowLink(icon: "arrowshape.turn.up.right", title: "转发与通知", detail: "HTTP / Telegram") { ForwardView() }
                        InkDivider()
                        RowLink(icon: "shippingbox", title: "程序更新", detail: "tar.gz / 回滚") { ServerUpdateView() }
                    }
                }
                Text("网关本身的版本、会话、设备、转发都在这里；微信账号的操作在「账号」页。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)
                    .padding(.horizontal, Theme.s1)
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("网关")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private var statusCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack {
                    Text("服务")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    StatusPill(text: health == nil ? "离线" : "在线",
                               color: health == nil ? Theme.ink3 : Theme.wechat)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(health?["version"]?.stringValue ?? "—")
                        .font(Theme.number(30))
                        .foregroundStyle(Theme.ink)
                    Text(health?["buildTime"]?.stringValue ?? "")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                HStack(spacing: 0) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("会话").font(.system(size: 10)).foregroundStyle(Theme.ink3)
                        Text(String(health?["sessions"]?.intValue ?? 0))
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(Theme.ink2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("地址").font(.system(size: 10)).foregroundStyle(Theme.ink3)
                        Text(settings.baseURLString)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.ink2)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Button("刷新状态") { Task { await load() } }
                    .buttonStyle(GhostButtonStyle())
            }
        }
    }

    @MainActor
    private func load() async {
        do {
            health = try await APIClient.shared.call(
                path: "/healthz", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            error = nil
        } catch {
            if !isCancelled(error) {
                health = nil
                self.error = error.localizedDescription
            }
        }
    }
}
