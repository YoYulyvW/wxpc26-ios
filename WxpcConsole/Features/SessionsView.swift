import SwiftUI

struct SessionsView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var sessions: [Session] = []
    @State private var error: String?
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                if let error = error { ErrorBanner(message: error) }
                if sessions.isEmpty && !loading {
                    EmptyHint(text: "没有会话。去「登录」出一张码。")
                }
                ForEach(sessions) { session in
                    NavigationLink(destination: SessionDetailView(session: session)) {
                        Card {
                            HStack(alignment: .center, spacing: Theme.s3) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(session.title)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(Theme.ink)
                                    Text(session.subtitle)
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                        .lineLimit(1)
                                }
                                Spacer()
                                StatusPill(text: SessionState.label(session.state),
                                           color: session.online ? Theme.jade : Theme.ink3)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("会话")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        do {
            let data = try await APIClient.shared.call(
                path: "/api/Login/List", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            sessions = Session.list(from: data)
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        loading = false
    }
}

struct SessionDetailView: View {
    let session: Session
    @EnvironmentObject private var settings: AppSettings

    @State private var message: String?
    @State private var error: String?
    @State private var showLogoutConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(spacing: Theme.s3) {
                        KeyValueRow(key: "昵称", value: session.nickname.isEmpty ? "—" : session.nickname)
                        KeyValueRow(key: "wxid", value: session.wxid.isEmpty ? "—" : session.wxid)
                        KeyValueRow(key: "设备", value: session.deviceId)
                        KeyValueRow(key: "状态", value: SessionState.label(session.state))
                        KeyValueRow(key: "在线", value: session.online ? "是" : "否")
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("操作").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        NavigationLink(destination: ChatView(session: session)) {
                            Text("发送消息")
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
