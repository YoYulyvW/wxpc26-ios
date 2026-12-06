import SwiftUI

/// 单个微信号的详情：发消息、退出登录、看原始字段。
struct SessionDetailView: View {
    let session: Session
    @EnvironmentObject private var settings: AppSettings

    @State private var message: String?
    @State private var error: String?
    @State private var showLogoutConfirm = false
    @State private var onlineText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(spacing: Theme.s3) {
                        HStack(spacing: Theme.s3) {
                            AvatarView(urlString: session.raw["avatarUrl"]?.stringValue, name: session.title, size: 56)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(session.title)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Theme.ink)
                                HStack(spacing: 6) {
                                    Text(session.wxid.isEmpty ? session.deviceId : session.wxid)
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                    if let onlineText = onlineText {
                                        OnlineBadge(text: onlineText)
                                    }
                                }
                            }
                            Spacer()
                        }
                        InkDivider()
                        KeyValueRow(key: "状态", value: SessionState.label(session.state))
                        KeyValueRow(key: "设备", value: session.deviceId)
                        KeyValueRow(key: "在线", value: session.online ? "是" : "否")
                        KeyValueRow(key: "已在线", value: onlineText ?? (session.online ? "刚上线" : "—"))
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("操作").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        NavigationLink(destination: ChatView(session: session)) {
                            Text("发消息")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Theme.ink)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Theme.surfaceSunken)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                        .stroke(Theme.ruleSoft, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        Button("退出登录") { showLogoutConfirm = true }
                            .buttonStyle(SecondaryButtonStyle())
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("原始数据").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        JSONTextView(value: session.raw)
                    }
                }

                if let message = message {
                    Text(message).font(Theme.label()).foregroundStyle(Theme.jade)
                }
                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert("退出这个账号？", isPresented: $showLogoutConfirm) {
            Button("退出", role: .destructive) { logout() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会先通知服务端注销，再停止本地会话。")
        }
        .task {
            await refreshOnline()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)
                if Task.isCancelled { break }
                await refreshOnline()
            }
        }
    }

    /// 心跳次数 × 间隔 + 距上次心跳 = 这次登录到现在；服务重启/续传后 count 归零，自动重新算。
    private func refreshOnline() async {
        guard session.online else { onlineText = nil; return }
        guard let data = try? await APIClient.shared.call(
            path: "/api/Login/HeartBeat", method: "GET",
            query: ["wxid": session.uuid],
            base: settings.baseURLString, token: settings.apiToken) else { return }
        let count = data["heartbeat"]?["count"]?.intValue ?? 0
        let interval = data["heartbeat"]?["nextInSec"]?.intValue ?? 0
        let last = data["heartbeat"]?["lastAt"]?.stringValue.flatMap(OnlineTime.parseISO)
        if let seconds = OnlineTime.uptime(count: count, intervalSec: interval, lastBeat: last) {
            onlineText = OnlineTime.phrase(seconds)
        } else {
            onlineText = count == 0 ? "刚上线" : nil
        }
    }

    private func logout() {
        Task { @MainActor in
            do {
                var body: [String: Any] = ["uuid": session.uuid, "deviceId": session.deviceId]
                if !session.wxid.isEmpty { body["wxid"] = session.wxid }
                _ = try await APIClient.shared.call(
                    path: "/api/Login/LogOut", body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                message = "已退出"
                Haptic.success()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
