import SwiftUI

/// 首页：登录中的微信号 + 最近消息入口，按微信的「聊天列表」排布。
struct WeChatHomeView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var sessions: [Session] = []
    @State private var loading = false
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if sessions.isEmpty && !loading {
                    emptyState
                } else {
                    ForEach(sessions) { session in
                        NavigationLink(destination: SessionDetailView(session: session)) {
                            row(session)
                        }
                        .buttonStyle(.plain)
                        InkDivider().padding(.leading, 72)
                    }
                }
                if let error = error {
                    ErrorBanner(message: error).padding(.horizontal, Theme.s4).padding(.top, Theme.s3)
                }
            }
            .padding(.top, Theme.s2)
        }
        .background(PaperBackground())
        .navigationTitle("微信")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .onAppear { Task { await load() } }
    }

    private func row(_ session: Session) -> some View {
        HStack(spacing: Theme.s3) {
            AvatarView(urlString: session.raw["avatarUrl"]?.stringValue, name: session.title, size: 48)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(session.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    if session.online {
                        Circle().fill(Theme.wechat).frame(width: 6, height: 6)
                    }
                }
                Text(session.wxid.isEmpty ? session.deviceId : session.wxid)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 5) {
                Text(SessionState.label(session.state))
                    .font(Theme.label())
                    .foregroundStyle(session.online ? Theme.wechat : Theme.ink3)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
        }
        .padding(.horizontal, Theme.s4)
        .frame(height: 72)
        .contentShape(Rectangle())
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
        .padding(.top, 90)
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
}

/// 头像：有 URL 就异步加载，没有就用昵称首字。
struct AvatarView: View {
    let urlString: String?
    let name: String
    var size: CGFloat = 44

    private var initial: String {
        String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased()
    }

    var body: some View {
        Group {
            if let urlString = urlString, let url = URL(string: urlString), !urlString.isEmpty {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        fallback
                    }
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
