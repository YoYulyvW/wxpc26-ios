import SwiftUI

struct LoginView: View {
    var initialDeviceId: String = ""
    /// 从首页离线账号点进来时，直接带设备号出码，不用再点一次。
    var autoRequest: Bool = false

    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var deviceId = ""
    @State private var remark = ""
    @State private var qr: QRLogin?
    @State private var state = ""
    @State private var error: String?
    @State private var busy = false
    @State private var pollTask: Task<Void, Never>?

    @State private var ttl = "30m"
    @State private var snapshots: [JSONValue] = []
    @State private var devices: [JSONValue] = []
    @State private var resumeMessage: String?
    @State private var frames: [Int: CGRect] = [:]
    @State private var viewportHeight: CGFloat = 0
    private var stackEnabled: Bool { StickyStackGeometry.overflows(frames, viewport: viewportHeight) }
    private let ttlOptions = [("30m", "30 分钟"), ("1h", "1 小时"), ("3h", "3 小时"),
                              ("6h", "6 小时"), ("12h", "12 小时"), ("24h", "24 小时")]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                StickyStackItem(index: 0, frames: frames, enabled: stackEnabled, coordinateSpace: "loginViewport") { codeCard }
                if !devices.isEmpty {
                    StickyStackItem(index: 1, frames: frames, enabled: stackEnabled, coordinateSpace: "loginViewport") { devicesCard }
                }
                if let qr = qr {
                    StickyStackItem(index: 2, frames: frames, enabled: stackEnabled, coordinateSpace: "loginViewport") { qrCard(qr) }
                }
                StickyStackItem(index: 3, frames: frames, enabled: stackEnabled, coordinateSpace: "loginViewport") { resumeCard }
                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, stackEnabled ? max(400, viewportHeight) : 120)
        }
        .coordinateSpace(name: "loginViewport")
        .background(GeometryReader { geometry in
            Color.clear.onAppear { viewportHeight = geometry.size.height }
                .onChange(of: geometry.size.height) { viewportHeight = $0 }
        })
        .onPreferenceChange(AccountCardFramesKey.self) { frames = $0 }
        .background(PaperBackground())
        .navigationTitle("登录")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if deviceId.isEmpty, !initialDeviceId.isEmpty { deviceId = initialDeviceId }
            await loadResume()
            if autoRequest && qr == nil && !busy && !deviceId.isEmpty {
                requestQR()
            }
        }
        .onDisappear { pollTask?.cancel() }
    }

    private var codeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Text("出码")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                InkField(title: "设备号（留空自动生成）", text: $deviceId, placeholder: "W 开头 16 位")
                InkField(title: "备注", text: $remark, placeholder: "例如 客服号")
                Button {
                    requestQR()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(Theme.primaryText) }
                        Text(busy ? "请求中…" : "获取二维码")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)
            }
        }
    }

    private var devicesCard: some View {
        Group {
            if !devices.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("最近使用的设备")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        ForEach(Array(devices.prefix(3).enumerated()), id: \.offset) { _, device in
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device["nickname"]?.stringValue ?? device["wxid"]?.stringValue ?? "未知")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(device["deviceId"]?.stringValue ?? "—")
                                        .font(.system(size: 10).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                }
                                Spacer()
                                Button {
                                    deviceId = device["deviceId"]?.stringValue ?? ""
                                    ToastCenter.shared.show("已选中该设备")
                                } label: {
                                    Text("用此设备扫码")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(Theme.primaryText)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Capsule().fill(Theme.primaryFill))
                                }
                                .buttonStyle(.plain)
                            }
                            InkDivider()
                        }
                    }
                }
            }
        }
    }

    private func qrCard(_ qr: QRLogin) -> some View {
        Card {
            VStack(spacing: Theme.s3) {
                HStack {
                    Text("扫码登录")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    StatusPill(text: SessionState.label(state.isEmpty ? qr.state : state),
                               color: pillColor)
                }

                if let image = qr.image {
                    Image(uiImage: image)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 232, height: 232)
                        .padding(10)
                        .background(Color.white)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                        .onLongPressGesture {
                            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                            Haptic.success()
                        }
                } else {
                    EmptyHint(text: qr.error ?? "服务端没有返回二维码图片")
                }

                if !state.isEmpty && state != "waiting" {
                    Text(state == "ready" ? "登录成功，正在返回…"
                         : (state == "scanned" ? "已扫码，请在手机上确认登录"
                            : (state == "confirmed" || state == "authenticated" ? "已确认，正在登录…"
                               : (state == "failed" || state == "timeout" || state == "abort" ? "二维码已失效，请重新获取" : ""))))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(state == "ready" ? Theme.wechat : (state == "scanned" || state == "confirmed" || state == "authenticated" ? Theme.jade : Theme.signal))
                }

                KeyValueRow(key: "设备", value: qr.deviceId)
                KeyValueRow(key: "UUID", value: String(qr.uuid.prefix(12)))

                HStack(spacing: Theme.s3) {
                    Button("复制二维码") {
                        UIPasteboard.general.image = qr.image
                        ToastCenter.shared.show("二维码已复制到剪贴板")
                    }
                    .buttonStyle(GhostButtonStyle())
                    Button("停止轮询") {
                        pollTask?.cancel()
                        pollTask = nil
                        state = "stopped"
                        ToastCenter.shared.show("已停止轮询")
                    }
                    .buttonStyle(GhostButtonStyle())
                }
            }
        }
    }

    private var resumeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack {
                    Text("会话续传")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    Text("\(snapshots.count) 份快照")
                        .font(Theme.label())
                        .foregroundStyle(Theme.ink3)
                }
                Text("有效期").font(Theme.label()).foregroundStyle(Theme.ink3)
                HStack(spacing: Theme.s3) {
                    Menu {
                        ForEach(ttlOptions, id: \.0) { option in
                            Button(option.1) { ttl = option.0 }
                        }
                    } label: {
                        HStack {
                            Text(ttlOptions.first(where: { $0.0 == ttl })?.1 ?? ttl)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").font(.caption)
                        }
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 12)
                        .frame(height: 46)
                        .background(Theme.surfaceSunken)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                    }
                    .buttonStyle(.plain)
                    Button("保存") { saveTTL() }
                        .buttonStyle(GhostButtonStyle())
                        .frame(width: 88)
                }
                if snapshots.isEmpty {
                    EmptyHint(text: "还没有可用快照，登录成功后会生成")
                } else {
                    ForEach(Array(snapshots.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(snapshotName(item))
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.ink)
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(item["deviceId"]?.stringValue ?? "未知设备")
                                    .font(.system(size: 12, weight: .medium).monospaced())
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                                Spacer(minLength: 4)
                                Text(snapshotExpiry(item))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(Theme.ink3)
                                    .multilineTextAlignment(.trailing)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        InkDivider()
                    }
                }
                if let resumeMessage = resumeMessage {
                    Text(resumeMessage)
                        .font(Theme.label())
                        .foregroundStyle(Theme.jade)
                }
                Button("刷新快照") {
                    Task {
                        await loadResume()
                        ToastCenter.shared.show("快照已刷新")
                    }
                }
                    .buttonStyle(GhostButtonStyle())
            }
        }
    }

    private func snapshotName(_ item: JSONValue) -> String {
        let id = item["deviceId"]?.stringValue ?? ""
        let cached = devices.first { $0["deviceId"]?.stringValue == id }
        for value in [item["nickname"]?.stringValue, item["nickName"]?.stringValue,
                      cached?["nickname"]?.stringValue, item["wxid"]?.stringValue] {
            if let value = value, !value.isEmpty { return value }
        }
        return "未知微信账号"
    }

    private func snapshotExpiry(_ item: JSONValue) -> String {
        let prefix = item["expired"]?.boolValue == true ? "已过期 · " : "到期 · "
        guard let timestamp = item["expiresAt"]?.doubleValue, timestamp > 0 else { return "到期时间未知" }
        let date = Date(timeIntervalSince1970: timestamp > 10_000_000_000 ? timestamp / 1000 : timestamp)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return prefix + formatter.string(from: date)
    }

    private var pillColor: Color {
        switch state {
        case "ready", "authenticated": return Theme.jade
        case "failed", "timeout", "abort": return Theme.signal
        default: return Theme.ink2
        }
    }

    private func requestQR() {
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            var body: [String: Any] = [:]
            if !deviceId.isEmpty { body["deviceId"] = deviceId }
            if !remark.isEmpty { body["remark"] = remark }
            do {
                let data = try await APIClient.shared.call(
                    path: "/api/Login/LoginGetQR", body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                guard let result = QRLogin(data: data) else {
                    throw APIError(message: "服务端没有返回 uuid")
                }
                qr = result
                state = result.state
                ToastCenter.shared.show(result.image != nil ? "二维码已生成" : "出码失败", error: result.image == nil)
                if result.image != nil {
                    startPolling(uuid: result.uuid)
                } else if let message = result.error {
                    error = "出码失败：\(message)"
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func startPolling(uuid: String) {
        pollTask?.cancel()
        pollTask = Task { @MainActor in
            for _ in 0..<150 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                if let data = try? await APIClient.shared.call(
                    path: "/api/Login/LoginCheckQR", body: ["uuid": uuid],
                    base: settings.baseURLString, token: settings.apiToken),
                   let newState = data["state"]?.stringValue {
                    state = newState
                    if newState == "ready" {
                        Haptic.success()
                        ToastCenter.shared.show("登录成功")
                        try? await Task.sleep(nanoseconds: 800_000_000)
                        if !Task.isCancelled { dismiss() }
                        return
                    }
                    if ["failed", "timeout", "abort"].contains(newState) {
                        return
                    }
                }
            }
            state = "timeout"
        }
    }

    private func loadResume() async {
        guard let data = try? await APIClient.shared.call(
            path: "/api/Login/Resume/List", method: "GET",
            base: settings.baseURLString, token: settings.apiToken) else { return }
        snapshots = data["devices"]?.arrayValue
            ?? data["snapshots"]?.arrayValue
            ?? data.arrayValue
            ?? []
        if let deviceData = try? await APIClient.shared.call(
            path: "/api/Login/Devices", method: "GET",
            base: settings.baseURLString, token: settings.apiToken) {
            devices = deviceData["devices"]?.arrayValue ?? []
        }
        if let current = data["ttl"]?.stringValue, !current.isEmpty {
            ttl = current
        }
    }

    private func saveTTL() {
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Resume/TTL", body: ["ttl": ttl],
                    base: settings.baseURLString, token: settings.apiToken)
                resumeMessage = "已保存：\(ttl)"
                ToastCenter.shared.show("有效期已保存：\(ttl)")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}