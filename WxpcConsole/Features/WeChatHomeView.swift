import SwiftUI

/// 账号页：对齐前端卡片——心跳、收消息、转发、lastSync、uuid，以及刷新/转发/退出。
struct WeChatHomeView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var rows: [Row] = []
    @State private var loading = false
    @State private var error: String?
    @State private var pendingLogout: Row?
    @State private var serverOnline = false
    @State private var serverVersion = ""
    @State private var latencyMS = 0
    @State private var authFailed = false
    @State private var devices: [JSONValue] = []
    @AppStorage("accounts.style") private var style = "card"

    struct Row: Identifiable {
        let session: Session
        var heartbeat: Heartbeat

        var id: String { session.id }
    }

    struct Heartbeat {
        var online = false
        var count = 0
        var nextInSec = 0
        var total = 0
        var pulls = 0
        var failures = 0
        var lastSyncScene = 0
        var fwdEnabled = false
        var fwdURL = ""
        var fwdPosts = 0
        var fwdOk = 0
    }

    private var onlineCount: Int { rows.filter { $0.session.online }.count }
    private var failedCount: Int { rows.filter { ["failed", "expired", "stopped"].contains($0.session.state) }.count }
    private var messageCount: Int { rows.reduce(0) { $0 + $1.heartbeat.total } }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                serverBar
                stats
                stylePicker
                if rows.isEmpty && !loading { emptyState }
                ForEach(rows) { row in
                    if style == "list" { listRow(row) } else { card(row) }
                }
                devicesCard
                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("账号")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: LoginView()) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .refreshable { await load() }
        .task { await load() }
        .alert("退出这个账号？", isPresented: Binding(get: { pendingLogout != nil }, set: { if !$0 { pendingLogout = nil } })) {
            Button("退出", role: .destructive) {
                if let row = pendingLogout { logout(row.session) }
                pendingLogout = nil
            }
            Button("取消", role: .cancel) { pendingLogout = nil }
        } message: {
            Text("会先给服务端发 logout，再停心跳并移除会话；续传快照一并删除，再登录需要重新扫码。")
        }
    }

    private var serverBar: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(authFailed || !serverOnline ? Theme.signal : Theme.wechat)
                .frame(width: 6, height: 6)
            Text(statusText)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(authFailed || !serverOnline ? Theme.signal : Theme.ink2)
            Spacer()
            if settings.apiToken.isEmpty {
                Text("未填 Token")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.signal)
            }
        }
        .padding(.horizontal, 2)
    }

    private var statusText: String {
        if authFailed { return "在线 · 鉴权失败（Token 不对）" }
        if !serverOnline { return "服务器连不上" }
        return "服务器在线 · v\(serverVersion) · \(latencyMS)ms"
    }

    private var stylePicker: some View {
        Picker("显示", selection: $style) {
            Text("卡片").tag("card")
            Text("列表").tag("list")
        }
        .pickerStyle(.segmented)
    }

    private func listRow(_ row: Row) -> some View {
        NavigationLink(destination: ForwardView(wxid: row.session.wxid)) {
            HStack(spacing: Theme.s3) {
                AvatarView(urlString: row.session.raw["avatarUrl"]?.stringValue,
                           name: row.session.title, size: 38)
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.session.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    Text(row.session.wxid)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                Spacer()
                StatusPill(text: SessionState.label(row.session.state),
                           color: row.session.online ? Theme.wechat : Theme.ink3)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .padding(.horizontal, Theme.s3)
            .frame(height: 56)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                    .stroke(Theme.ruleSoft, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var devicesCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack {
                    Text("最近使用的设备")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    NavigationLink(destination: DevicesView()) {
                        Text("管理").font(.system(size: 12)).foregroundStyle(Theme.jade)
                    }
                }
                if devices.isEmpty {
                    Text("还没有缓存设备")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.ink3)
                } else {
                    ForEach(Array(devices.prefix(3).enumerated()), id: \.offset) { _, device in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(device["nickname"]?.stringValue ?? device["wxid"]?.stringValue ?? "未知")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                HStack(spacing: 6) {
                                    Text(device["deviceId"]?.stringValue ?? "—")
                                        .font(.system(size: 10).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                    if let saved = device["savedAt"]?.intValue {
                                        Text(relative(saved))
                                            .font(.system(size: 10))
                                            .foregroundStyle(Theme.ink3)
                                    }
                                }
                            }
                            Spacer()
                            NavigationLink(destination: LoginView(initialDeviceId: device["deviceId"]?.stringValue ?? "")) {
                                Text("用这个设备扫码")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Theme.jade)
                            }
                        }
                        InkDivider()
                    }
                }
            }
        }
    }

    private func relative(_ timestamp: Int) -> String {
        let seconds = Int(Date().timeIntervalSince1970) - timestamp
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(seconds / 60) 分钟前" }
        if seconds < 86400 { return "\(seconds / 3600) 小时前" }
        return "\(seconds / 86400) 天前"
    }

    private var stats: some View {
        Card {
            HStack(spacing: 0) {
                statTile("会话", "\(rows.count)", Theme.ink)
                statTile("在线", "\(onlineCount)", Theme.wechat)
                statTile("失效", "\(failedCount)", failedCount > 0 ? Theme.signal : Theme.ink3)
                statTile("累计消息", "\(messageCount)", Theme.ink2)
            }
        }
    }

    private func statTile(_ label: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.ink3)
            Text(value)
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                .foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func card(_ row: Row) -> some View {
        let session = row.session
        let hb = row.heartbeat
        return Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack(spacing: Theme.s3) {
                    AvatarView(urlString: session.raw["avatarUrl"]?.stringValue, name: session.title, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(session.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                            .lineLimit(1)
                        Text(session.wxid)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                    }
                    Spacer()
                    StatusPill(text: SessionState.label(session.state),
                               color: session.online ? Theme.wechat : Theme.ink3)
                }

                InkDivider()

                VStack(spacing: 8) {
                    HStack(alignment: .top, spacing: 0) {
                        meta("deviceId", session.deviceId)
                        meta("心跳", hb.online ? "#\(hb.count) · \(hb.nextInSec)s" : "—")
                    }
                    HStack(alignment: .top, spacing: 0) {
                        meta("收消息", "总计 \(hb.total) · 拉取 \(hb.pulls)")
                        meta("转发", hb.fwdEnabled ? "\(hb.fwdOk)/\(hb.fwdPosts)" : "未开启")
                    }
                    HStack(alignment: .top, spacing: 0) {
                        meta("lastSync", hb.lastSyncScene > 0 ? "scene=\(hb.lastSyncScene)" : "—")
                        meta("uuid", String(session.uuid.prefix(8)) + "…")
                    }
                }

                HStack(spacing: Theme.s2) {
                    Button("刷新") {
                        Task {
                            await load()
                            ToastCenter.shared.show("已刷新")
                        }
                    }
                    .buttonStyle(GhostButtonStyle())

                    NavigationLink(destination: ForwardView(wxid: session.wxid)) {
                        Text("转发")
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

                    Button("退出登录") { pendingLogout = row }
                        .buttonStyle(SecondaryButtonStyle())
                }
            }
        }
    }

    private func meta(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.ink3)
            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        .padding(.top, 70)
    }

    @MainActor
    private func load() async {
        loading = true
        let start = Date()
        do {
            let health = try await APIClient.shared.call(
                path: "/healthz", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            serverOnline = true
            serverVersion = health["version"]?.stringValue ?? ""
            latencyMS = Int(Date().timeIntervalSince(start) * 1000)
        } catch {
            // 下拉刷新会把上一个请求取消，-999 不能当成“连不上”
            if !isCancelled(error) { serverOnline = false }
        }
        do {
            let data = try await APIClient.shared.call(
                path: "/api/Login/List", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            let sessions = Session.list(from: data)
            var result: [Row] = []
            for session in sessions {
                let hb = await heartbeat(for: session)
                result.append(Row(session: session, heartbeat: hb))
            }
            rows = result
            if let deviceData = try? await APIClient.shared.call(
                path: "/api/Login/Devices", method: "GET",
                base: settings.baseURLString, token: settings.apiToken) {
                devices = deviceData["devices"]?.arrayValue
                    ?? deviceData["list"]?.arrayValue
                    ?? deviceData.arrayValue
                    ?? []
            }
            error = nil
        } catch {
            if !isCancelled(error) {
                if let api = error as? APIError, api.statusCode == 401 {
                    authFailed = true
                    serverOnline = true
                }
                self.error = error.localizedDescription
            }
        }
        loading = false
    }

    private func heartbeat(for session: Session) async -> Heartbeat {
        guard let data = try? await APIClient.shared.call(
            path: "/api/Login/HeartBeat", method: "GET",
            query: ["wxid": session.uuid],
            base: settings.baseURLString, token: settings.apiToken) else {
            return Heartbeat()
        }
        var hb = Heartbeat()
        hb.online = data["heartbeat"]?["online"]?.boolValue ?? false
        hb.count = data["heartbeat"]?["count"]?.intValue ?? 0
        hb.nextInSec = data["heartbeat"]?["nextInSec"]?.intValue ?? 0
        hb.total = data["receive"]?["total"]?.intValue ?? 0
        hb.pulls = data["receive"]?["pulls"]?.intValue ?? 0
        hb.failures = data["receive"]?["failures"]?.intValue ?? 0
        hb.lastSyncScene = data["receive"]?["lastSyncScene"]?.intValue ?? 0
        hb.fwdEnabled = data["forward"]?["enabled"]?.boolValue ?? false
        hb.fwdURL = data["forward"]?["url"]?.stringValue ?? ""
        hb.fwdPosts = data["forward"]?["posts"]?.intValue ?? 0
        hb.fwdOk = data["forward"]?["ok"]?.intValue ?? 0
        return hb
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
