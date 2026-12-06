import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager

    @State private var health: JSONValue?
    @State private var sessions: [Session] = []
    @State private var error: String?
    @State private var loading = false

    private var onlineCount: Int { sessions.filter { $0.online }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                header
                statusCard
                if updater.hasUpdate { updateCard }
                entries
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("控制台")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("wxpc26 值班台")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.ink3)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(health == nil ? "离线" : "在线")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(health == nil ? Theme.ink3 : Theme.jade)
                if loading {
                    ProgressView().scaleEffect(0.7)
                }
            }
            if let build = health?["buildTime"]?.stringValue {
                Text("构建 " + build)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Theme.ink3)
            }
        }
        .padding(.top, Theme.s2)
    }

    private var statusCard: some View {
        Card {
            VStack(spacing: Theme.s3) {
                HStack(spacing: Theme.s4) {
                    StatTile(label: "会话", value: String(sessions.count))
                    StatTile(label: "在线", value: String(onlineCount), tint: onlineCount > 0 ? Theme.jade : Theme.ink3)
                    StatTile(label: "版本", value: health?["version"]?.stringValue ?? "—")
                }
                InkDivider()
                KeyValueRow(key: "服务地址", value: settings.baseURLString)
                KeyValueRow(key: "响应", value: health == nil ? "连不上" : "正常")
                if let error = error {
                    ErrorBanner(message: error)
                }
            }
        }
    }

    private var updateCard: some View {
        NavigationLink(destination: UpdateView()) {
            Card {
                HStack(alignment: .center, spacing: Theme.s3) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("有新版本")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.signal)
                        Text(updater.latest.map { "\($0.version) (\($0.build))" } ?? "")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(Theme.ink2)
                    }
                    Spacer()
                    Text("去更新")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.signal)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var entries: some View {
        Card(padding: Theme.s3) {
            VStack(spacing: 0) {
                RowLink(icon: "qrcode.viewfinder", title: "扫码登录", detail: "出码 / 续传") { LoginView() }
                InkDivider()
                RowLink(icon: "person.2", title: "通讯录", detail: "缓存 / 全量") { ContactsView() }
                InkDivider()
                RowLink(icon: "person.3", title: "群操作", detail: "群名 / 公告") { GroupsView() }
                InkDivider()
                RowLink(icon: "arrowshape.turn.up.right", title: "转发与通知", detail: "HTTP / Telegram") { ForwardView() }
                InkDivider()
                RowLink(icon: "hammer", title: "API 调试", detail: "88 个接口") { APIConsoleView() }
                InkDivider()
                RowLink(icon: "arrow.down.circle", title: "应用更新", detail: updater.currentVersion) { UpdateView() }
            }
        }
    }

    @MainActor
    private func load() async {
        loading = true
        error = nil
        do {
            let healthData = try await APIClient.shared.call(
                path: "/healthz", method: "GET",
                base: settings.baseURLString, token: "")
            health = healthData
            let list = try await APIClient.shared.call(
                path: "/api/Login/List", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            sessions = Session.list(from: list)
        } catch {
            health = nil
            sessions = []
            self.error = error.localizedDescription
        }
        loading = false
    }
}
