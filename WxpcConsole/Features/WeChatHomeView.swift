import SwiftUI

/// 微信页：每个已登录微信号一张卡片，卡片上直接放工作台里的常用动作。
struct WeChatHomeView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var sessions: [Session] = []
    @State private var loading = false
    @State private var error: String?
    @State private var pendingLogout: Session?

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                if sessions.isEmpty && !loading {
                    emptyState
                }
                ForEach(sessions) { session in
                    card(session)
                }
                if let error = error {
                    ErrorBanner(message: error)
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("微信")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .alert("退出这个账号？", isPresented: Binding(get: { pendingLogout != nil }, set: { if !$0 { pendingLogout = nil } })) {
            Button("退出", role: .destructive) {
                if let session = pendingLogout { logout(session) }
                pendingLogout = nil
            }
            Button("取消", role: .cancel) { pendingLogout = nil }
        } message: {
            Text("会通知服务端注销并删除续传快照。")
        }
    }

    private func card(_ session: Session) -> some View {
        Card {
            VStack(spacing: Theme.s3) {
                HStack(spacing: Theme.s3) {
                    AvatarView(urlString: session.raw["avatarUrl"]?.stringValue, name: session.title, size: 54)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Text(session.title)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                            if session.online {
                                Circle().fill(Theme.wechat).frame(width: 6, height: 6)
                            }
                        }
                        Text(session.wxid.isEmpty ? "未取到 wxid" : session.wxid)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(1)
                    }
                    Spacer()
                    Menu {
                        Button("开启自动心跳") { heartbeat(session, on: true) }
                        Button("关闭自动心跳") { heartbeat(session, on: false) }
                        Button("续传会话") { resume(session) }
                        Button("复制 deviceId") {
                            UIPasteboard.general.string = session.deviceId
                            ToastCenter.shared.show("deviceId 已复制")
                        }
                        Divider()
                        Button("退出登录", role: .destructive) { pendingLogout = session }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(Theme.ink3)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                }

                InkDivider()

                HStack(spacing: 0) {
                    metric("状态", SessionState.label(session.state),
                           tint: session.online ? Theme.wechat : Theme.ink2)
                    metric("设备", String(session.deviceId.suffix(8)), tint: Theme.ink2)
                    metric("会话", session.uuid.isEmpty ? "—" : String(session.uuid.prefix(6)), tint: Theme.ink2)
                }

                HStack(spacing: Theme.s2) {
                    NavigationLink(destination: ChatView(session: session)) {
                        actionLabel("发消息", icon: "paperplane")
                    }
                    .buttonStyle(.plain)

                    NavigationLink(destination: ContactsView()) {
                        actionLabel("通讯录", icon: "person.2")
                    }
                    .buttonStyle(.plain)

                    NavigationLink(destination: GroupsView(wxid: session.wxid)) {
                        actionLabel("群聊", icon: "person.3")
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func metric(_ label: String, _ value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 10))
                .foregroundStyle(Theme.ink3)
            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(tint)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 12, weight: .medium))
            Text(title).font(.system(size: 13, weight: .medium))
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity)
        .frame(height: 40)
        .background(Theme.surfaceSunken)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .stroke(Theme.ruleSoft, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
    }

    private var emptyState: some View {
        VStack(spacing: Theme.s3) {
            Image(systemName: "qrcode")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.ink3)
            Text("还没有登录的微信号")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Theme.ink2)
            NavigationLink(destination: LoginView()) {
                Text("扫码登录")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.primaryText)
                    .frame(width: 180, height: 46)
                    .background(Theme.primaryFill)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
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
            if !isCancelled(error) { self.error = error.localizedDescription }
        }
        loading = false
    }

    private func heartbeat(_ session: Session, on: Bool) {
        Task { @MainActor in
            do {
                let path = on ? "/api/Login/AutoHeartBeat" : "/api/Login/CloseAutoHeartBeat"
                _ = try await APIClient.shared.call(
                    path: path, body: ["uuid": session.uuid, "intervalSec": 30],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show(on ? "已开启自动心跳" : "已关闭自动心跳")
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func resume(_ session: Session) {
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Resume/Start", body: ["deviceId": session.deviceId],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("已发起续传")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func logout(_ session: Session) {
        Task { @MainActor in
            do {
                var body: [String: Any] = ["uuid": session.uuid, "deviceId": session.deviceId]
                if !session.wxid.isEmpty { body["wxid"] = session.wxid }
                _ = try await APIClient.shared.call(
                    path: "/api/Login/LogOut", body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("已退出登录")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }
}
