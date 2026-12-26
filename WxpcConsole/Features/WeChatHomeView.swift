import SwiftUI

struct AccountCardFramesKey: PreferenceKey {
    static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}


/// 账号页：对齐前端卡片——心跳、收消息、转发、lastSync、uuid，以及刷新/转发/退出。
struct WeChatHomeView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var rows: [Row] = []
    @State private var loading = false
    @State private var error: String?
    @State private var pendingLogout: Row?
    @State private var serverOnline = false
    @State private var serverVersion = ""
    @State private var latencyMS = 0
    @State private var authFailed = false
    @State private var cardFrames: [Int: CGRect] = [:]
    @State private var viewportHeight: CGFloat = 0
    @State private var devices: [JSONValue] = []
    @State private var editingRow: Row?
    @State private var remarkText = ""
    @State private var now = Date()
    @State private var loginTarget: QuickLoginTarget?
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
        var lastAt: Date?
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
    private var failedCount: Int { rows.filter { isOffline($0) }.count }
    private var messageCount: Int { rows.reduce(0) { $0 + $1.heartbeat.total } }

    var body: some View {
        VStack(spacing: Theme.s3) {
            VStack(spacing: Theme.s3) {
                stats
                stylePicker
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)

            ScrollView {
                VStack(spacing: Theme.s3) {
                    if rows.isEmpty && !loading { emptyState }
                    if style == "list" {
                        ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                            StickyStackItem(index: index, frames: cardFrames,
                                enabled: listOverflows, coordinateSpace: "accountViewport") {
                                listRow(row)
                            }
                        }
                    } else {
                        stackedCards
                    }
                    if let error = error { ErrorBanner(message: error) }
                }
                .padding(.horizontal, Theme.s4)
                // Enough runway for the last card to reach the stack origin.
                .padding(.bottom, stackRunway)
            }
            .coordinateSpace(name: "accountViewport")
            .background(GeometryReader { geometry in
                Color.clear.onAppear { viewportHeight = geometry.size.height }
                    .onChange(of: geometry.size.height) { viewportHeight = $0 }
            })
            .onChange(of: style) { _ in cardFrames = [:] }
            .onPreferenceChange(AccountCardFramesKey.self) { cardFrames = $0 }
            .refreshable { await load() }
        }
        .background(PaperBackground())
        .navigationTitle("账号")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                if updater.hasUpdate {
                    Button {
                        Task {
                            await updater.downloadAndInstall()
                            ToastCenter.shared.show(
                                updater.errorText == nil ? "已交给 TrollStore 安装" : "安装失败",
                                error: updater.errorText != nil)
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.circle.fill")
                                .font(.system(size: 10, weight: .bold))
                            Text("新版本")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(Theme.primaryText)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.signal))
                    }
                    .buttonStyle(.plain)
                } else {
                    serverBar
                }
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                NavigationLink(destination: LoginView()) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(Theme.ink)
                }
            }
        }
        .onAppear { Task { await load() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await load() } }
        }
        .task {
            // 气泡里的时长按分钟走，30s 重算一次足够
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30 * 1_000_000_000)
                if Task.isCancelled { break }
                now = Date()
            }
        }
        .alert("退出这个账号？", isPresented: Binding(get: { pendingLogout != nil }, set: { if !$0 { pendingLogout = nil } })) {
            Button("退出", role: .destructive) {
                if let row = pendingLogout { logout(row.session) }
                pendingLogout = nil
            }
            Button("取消", role: .cancel) { pendingLogout = nil }
        } message: {
            Text("会先给服务端发 logout，再停心跳并移除会话；续传快照一并删除，再登录需要重新扫码。")
        }
        .alert("编辑备注", isPresented: Binding(get: { editingRow != nil }, set: { if !$0 { editingRow = nil } })) {
            TextField("备注（如 客服号）", text: $remarkText)
            Button("保存") { saveRemark() }
            Button("取消", role: .cancel) { editingRow = nil }
        } message: {
            Text("备注会存到服务端设备列表，/pp/ihttp/<备注> 也能用它指定账号。")
        }
        .sheet(item: $loginTarget, onDismiss: {
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000)
                await load()
            }
        }) { target in
            QuickLoginSheet(target: target) {
                Task { await load() }
            }
            .environmentObject(settings)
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
            if settings.apiToken.isEmpty {
                Text("未填 Token")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.signal)
            }
        }
        .padding(.horizontal, 2)
        .accessibilityLabel(statusText)
    }

    private var statusText: String {
        if authFailed { return "在线 · 鉴权失败（Token 不对）" }
        if !serverOnline { return "服务器连不上" }
        return "服务器在线 · v\(serverVersion) · \(latencyMS)ms"
    }

    private var stylePicker: some View {
        GlassSegmented(selection: $style, options: [
            (value: "card", label: "卡片"),
            (value: "list", label: "列表")
        ])
    }

    /// 正在扫码登录中的临时会话（还没 ready），不算失效。
    private func isPending(_ row: Row) -> Bool {
        let state = row.session.state
        return !row.session.online && ["waiting", "scanned", "confirmed", "authenticated"].contains(state)
    }

    /// 离线：会话已不在服务端内存里（掉线/被踢/快照过期），需要重新扫码。
    private func isOffline(_ row: Row) -> Bool {
        row.session.state == "offline" || (!row.session.online && !isPending(row))
    }

    /// 扫码中的临时会话没有 wxid/nickname，用设备列表把原来的微信名/头像补回来。
    private func mergedWithDevice(_ session: Session) -> Session {
        guard let device = devices.first(where: { $0["deviceId"]?.stringValue == session.deviceId }) else { return session }
        guard case .object(var object) = session.raw else { return session }
        func fill(_ key: String, _ value: String?) {
            guard let value = value, !value.isEmpty else { return }
            if (object[key]?.stringValue ?? "").isEmpty { object[key] = .string(value) }
        }
        fill("wxid", device["wxid"]?.stringValue)
        fill("nickname", device["nickname"]?.stringValue ?? device["wxname"]?.stringValue)
        fill("avatarUrl", device["avatarUrl"]?.stringValue)
        return Session(raw: .object(object))
    }

    private func listRow(_ row: Row) -> some View {
        Group {
            if isOffline(row) {
                Button {
                    Haptic.tap()
                    loginTarget = QuickLoginTarget(deviceId: row.session.deviceId, title: row.session.title)
                } label: {
                    listRowContent(row)
                }
            } else {
                NavigationLink(destination: ForwardView(wxid: row.session.wxid)) {
                    listRowContent(row)
                }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("复制 wxid") { copy(row.session.wxid, label: "wxid") }
            Button("复制 deviceId") { copy(row.session.deviceId, label: "deviceId") }
            Button("复制 uuid") { copy(row.session.uuid, label: "uuid") }
            Button("复制 API 地址") { copy(apiURL(for: row.session.wxid), label: "API 地址") }
            Button("编辑备注") {
                editingRow = row
                remarkText = remark(for: row.session.deviceId)
            }
            Divider()
            Button("退出登录", role: .destructive) { pendingLogout = row }
        }
    }

    private func listRowContent(_ row: Row) -> some View {
        let offline = isOffline(row)
        return HStack(spacing: Theme.s3) {
            OnlineAvatar(urlString: row.session.raw["avatarUrl"]?.stringValue,
                         name: row.session.title, online: row.session.online, size: 38)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(row.session.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                    if row.session.online {
                        Circle().fill(Theme.wechat).frame(width: 5, height: 5)
                    }
                }
                HStack(spacing: 6) {
                    Text(row.session.wxid.isEmpty ? row.session.deviceId : row.session.wxid)
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                        .lineLimit(1)
                    if let badge = onlineBadge(row) {
                        OnlineBadge(text: badge.text, tint: badge.tint)
                    }
                }
                if offline {
                    Text("离线 · 点这里用该设备重新扫码")
                        .font(.system(size: 10))
                        .foregroundStyle(Theme.signal)
                        .lineLimit(1)
                } else {
                    HStack(spacing: 8) {
                        Text("心跳 " + (row.heartbeat.online ? "#\(row.heartbeat.count) · \(row.heartbeat.nextInSec)s" : "—"))
                        Text("收 \(row.heartbeat.total)/\(row.heartbeat.pulls)")
                        Text(row.heartbeat.fwdEnabled ? "转发 \(row.heartbeat.fwdOk)/\(row.heartbeat.fwdPosts)" : "转发 未开启")
                    }
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
                }
            }
            Spacer()
            StatusPill(text: offline ? "需重新扫码" : SessionState.label(row.session.state),
                       color: row.session.online ? Theme.wechat : (offline ? Theme.signal : Theme.ink3))
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.ink3)
        }
        .padding(.horizontal, Theme.s3)
        .frame(height: 74)
        .background(
            GlassSurface(
                shape: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous),
                tint: Theme.surface,
                tintOpacity: 0.55,
                blur: 0.3,
                stroke: Theme.ruleSoft
            )
        )
    }

    /// One scroll owner. Measure the untransformed slot, not the moving card.
    private var stackedCards: some View {
        VStack(spacing: 12) {
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                ZStack(alignment: .top) {
                    card(row)
                        .overlay(RoundedRectangle(cornerRadius: Theme.cardRadius)
                            .fill(Color.black.opacity(stackShade(index))).allowsHitTesting(false))
                        .scaleEffect(stackScale(index), anchor: .top)
                        .offset(y: stackPinned(index))
                }
                .background(GeometryReader { geometry in
                    Color.clear.preference(key: AccountCardFramesKey.self,
                        value: [index: geometry.frame(in: .named("accountViewport"))])
                })
                .zIndex(Double(index))
            }
        }
    }

    private var listOverflows: Bool {
        StickyStackGeometry.overflows(cardFrames, viewport: viewportHeight)
    }

    private var stackRunway: CGFloat {
        if style == "list" && !listOverflows { return 24 }
        return max(400, cardFrames.values.map { $0.height }.max() ?? 400)
    }

    private func stackPinned(_ index: Int) -> CGFloat {
        guard let frame = cardFrames[index] else { return 0 }
        return max(0, CGFloat(index) * 10 - frame.minY)
    }

    // Each following card contributes continuously after covering one third.
    private func stackDepth(_ index: Int) -> CGFloat {
        guard let frame = cardFrames[index], frame.height > 0 else { return 0 }
        let top = CGFloat(index) * 10
        return cardFrames.reduce(CGFloat(0)) { depth, entry in
            guard entry.key > index else { return depth }
            let coverage = (top + frame.height - entry.value.minY) / frame.height
            return depth + min(1, max(0, (coverage - 1.0 / 3.0) / (2.0 / 3.0)))
        }
    }

    private func stackScale(_ index: Int) -> CGFloat {
        max(0.5, pow(CGFloat(0.94), stackDepth(index)))
    }

    private func stackShade(_ index: Int) -> Double {
        1 - pow(0.78, Double(stackDepth(index)))
    }

    /// 在线时长气泡：离线或拿不到心跳就不显示（状态 pill 已经写了离线）。
    private func onlineBadge(_ row: Row) -> (text: String, tint: Color)? {
        guard row.session.online, row.heartbeat.online else { return nil }
        if let seconds = OnlineTime.uptime(count: row.heartbeat.count,
                                           intervalSec: row.heartbeat.nextInSec,
                                           lastBeat: row.heartbeat.lastAt,
                                           now: now) {
            return (OnlineTime.phrase(seconds), Theme.jade)
        }
        return ("刚上线", Theme.jade)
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
        let offline = isOffline(row)
        return Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack(spacing: Theme.s3) {
                    OnlineAvatar(urlString: session.raw["avatarUrl"]?.stringValue, name: session.title, online: session.online, size: 48)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(session.title)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                                .lineLimit(1)
                                .onTapGesture { copy(apiURL(for: session.wxid), label: "API 地址") }
                            if !remark(for: session.deviceId).isEmpty {
                                Text(remark(for: session.deviceId))
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(Theme.jade)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(Theme.jade.opacity(0.14)))
                            }
                            Button {
                                editingRow = row
                                remarkText = remark(for: session.deviceId)
                            } label: {
                                Image(systemName: "square.and.pencil")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(Theme.ink3)
                                    .frame(width: 24, height: 24)
                            }
                            .buttonStyle(.plain)
                        }
                        HStack(spacing: 6) {
                            Text(session.wxid)
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(Theme.ink3)
                                .onTapGesture {
                                    copy(session.wxid, label: "wxid")
                                }
                            if let badge = onlineBadge(row) {
                                OnlineBadge(text: badge.text, tint: badge.tint)
                            }
                        }
                    }
                    Spacer()
                    StatusPill(text: offline ? "需重新扫码" : SessionState.label(session.state),
                               color: session.online ? Theme.wechat : (offline ? Theme.signal : Theme.ink3))
                }

                InkDivider()

                if offline {
                    HStack(alignment: .top, spacing: 0) {
                        meta("deviceId", session.deviceId, copyValue: session.deviceId)
                        meta("状态", "离线，需重新扫码登录")
                    }
                } else {
                    VStack(spacing: 8) {
                        HStack(alignment: .top, spacing: 0) {
                            meta("deviceId", session.deviceId, copyValue: session.deviceId)
                            meta("心跳", hb.online ? "#\(hb.count) · \(hb.nextInSec)s" : "—")
                        }
                        HStack(alignment: .top, spacing: 0) {
                            meta("收消息", "总计 \(hb.total) · 拉取 \(hb.pulls)")
                            meta("转发", hb.fwdEnabled ? "\(hb.fwdOk)/\(hb.fwdPosts)" : "未开启")
                        }
                        HStack(alignment: .top, spacing: 0) {
                            meta("lastSync", hb.lastSyncScene > 0 ? "scene=\(hb.lastSyncScene)" : "—")
                            meta("uuid", String(session.uuid.prefix(8)) + "…", copyValue: session.uuid)
                        }
                    }
                }

                HStack(spacing: Theme.s2) {
                    if offline {
                        Button {
                            Haptic.tap()
                            loginTarget = QuickLoginTarget(deviceId: session.deviceId, title: session.title)
                        } label: {
                            CompactAccountAction(title: "扫码登录", icon: "qrcode")
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task {
                                await load()
                                ToastCenter.shared.show("已刷新")
                            }
                        } label: {
                            CompactAccountAction(title: "刷新", icon: "arrow.clockwise")
                        }
                        .buttonStyle(.plain)
                    } else {
                        Button {
                            Task {
                                await load()
                                ToastCenter.shared.show("已刷新")
                            }
                        } label: {
                            CompactAccountAction(title: "刷新", icon: "arrow.clockwise")
                        }
                        .buttonStyle(.plain)

                        NavigationLink(destination: ForwardView(wxid: session.wxid)) {
                            CompactAccountAction(title: "转发", icon: "arrowshape.turn.up.right")
                        }
                        .buttonStyle(.plain)

                        Button { pendingLogout = row } label: {
                            CompactAccountAction(title: "退出登录", icon: "rectangle.portrait.and.arrow.right", destructive: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func meta(_ label: String, _ value: String, copyValue: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 10)).foregroundStyle(Theme.ink3)
            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.ink2)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if let copyValue = copyValue, !copyValue.isEmpty {
                copy(copyValue, label: label)
            }
        }
    }

    /// 该账号的完整 API 入口：http://<host>:8088/pp/ihttp/<wxid>
    private func apiURL(for wxid: String) -> String {
        var components = URLComponents(string: settings.baseURLString)
        components?.port = 8088
        components?.path = "/pp/ihttp/" + wxid
        components?.query = nil
        return components?.url?.absoluteString ?? (settings.baseURLString + "/pp/ihttp/" + wxid)
    }

    private func remark(for deviceId: String) -> String {
        devices.first(where: { $0["deviceId"]?.stringValue == deviceId })?["remark"]?.stringValue ?? ""
    }

    private func saveRemark() {
        guard let row = editingRow else { return }
        let deviceId = row.session.deviceId
        let text = remarkText.trimmingCharacters(in: .whitespacesAndNewlines)
        editingRow = nil
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Devices",
                    body: ["deviceId": deviceId, "remark": text],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("备注已保存")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func copy(_ value: String, label: String) {
        guard !value.isEmpty else { return }
        UIPasteboard.general.string = value
        ToastCenter.shared.show(label + " 已复制")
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
            if let deviceData = try? await APIClient.shared.call(
                path: "/api/Login/Devices", method: "GET",
                base: settings.baseURLString, token: settings.apiToken) {
                devices = deviceData["devices"]?.arrayValue ?? []
            }
            let sessions = Session.list(from: data)
            var result: [Row] = []
            var seen = Set<String>()
            for session in sessions {
                let merged = mergedWithDevice(session)
                let hb = await heartbeat(for: merged)
                result.append(Row(session: merged, heartbeat: hb))
                if !merged.deviceId.isEmpty { seen.insert(merged.deviceId) }
            }
            // 离线账号：设备列表里有、但当前会话列表里没有的，仍显示在首页，提示重新扫码
            for device in devices {
                let id = device["deviceId"]?.stringValue ?? ""
                guard !id.isEmpty, !seen.contains(id) else { continue }
                result.append(Row(session: Session.offline(device: device), heartbeat: Heartbeat()))
            }
            rows = result
            authFailed = false
            error = nil
        } catch {
            if !isCancelled(error) {
                if let api = error as? APIError, api.statusCode == 401 {
                    authFailed = true
                    serverOnline = true
                    // token 不对就别留着上一次的账号
                    rows = []
                    devices = []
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
        hb.lastAt = data["heartbeat"]?["lastAt"]?.stringValue.flatMap(OnlineTime.parseISO)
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