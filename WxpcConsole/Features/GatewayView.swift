import SwiftUI
import Foundation

/// 网关控制面：状态、续传、设备、转发、程序更新。
struct GatewayView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var health: JSONValue?
    @State private var sysinfo: JSONValue?
    @State private var devices: [JSONValue] = []
    @State private var error: String?
    @State private var frames: [Int: CGRect] = [:]
    @State private var viewportHeight: CGFloat = 0

    private var stackEnabled: Bool { StickyStackGeometry.overflows(frames, viewport: viewportHeight) }

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                StickyStackItem(index: 0, frames: frames, enabled: stackEnabled, coordinateSpace: "gatewayViewport") { statusCard }
                StickyStackItem(index: 1, frames: frames, enabled: stackEnabled, coordinateSpace: "gatewayViewport") { systemCard }
                StickyStackItem(index: 2, frames: frames, enabled: stackEnabled, coordinateSpace: "gatewayViewport") { devicesCard }
                if let error = error { ErrorBanner(message: error) }
                StickyStackItem(index: 3, frames: frames, enabled: stackEnabled, coordinateSpace: "gatewayViewport") {
                Card(padding: Theme.s3) {
                    VStack(spacing: 0) {
                        RowLink(icon: "arrow.triangle.2.circlepath", title: "会话续传", detail: "快照 / TTL") { ResumeView() }
                        InkDivider()
                        RowLink(icon: "qrcode", title: "扫码登录", detail: "出码 / 轮询") { LoginView() }
                        InkDivider()
                        RowLink(icon: "iphone.gen3", title: "设备管理", detail: "备注 / 忘记") { DevicesView() }
                        InkDivider()
                        RowLink(icon: "arrowshape.turn.up.right", title: "转发与通知", detail: "HTTP / Telegram") { ForwardView() }
                        InkDivider()
                        RowLink(icon: "shippingbox", title: "程序更新", detail: "tar.gz / 回滚") { ServerUpdateView() }
                    }
                }
                }
                Text("网关本身的版本、会话、设备、转发都在这里；微信账号的操作在「账号」页。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)
                    .padding(.horizontal, Theme.s1)
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, stackEnabled ? max(400, viewportHeight) : Theme.s5)
        }
        .coordinateSpace(name: "gatewayViewport")
        .background(GeometryReader { geometry in
            Color.clear.onAppear { viewportHeight = geometry.size.height }
                .onChange(of: geometry.size.height) { viewportHeight = $0 }
        })
        .onPreferenceChange(AccountCardFramesKey.self) { frames = $0 }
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
                                Text(device["deviceId"]?.stringValue ?? "—")
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(Theme.ink3)
                            }
                            Spacer()
                            NavigationLink(destination: LoginView(initialDeviceId: device["deviceId"]?.stringValue ?? "")) {
                                Text("用此设备扫码")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(Theme.primaryText)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(Theme.primaryFill))
                            }
                        }
                        InkDivider()
                    }
                }
            }
        }
    }

    private var systemCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack {
                    Text("系统")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    Text(sysinfo?["hostname"]?.stringValue ?? "")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                metricRow("CPU", value: String(format: "%.1f%%", sysinfo?["cpu_percent"]?.doubleValue ?? 0),
                          detail: "\(sysinfo?["cores"]?.intValue ?? 0) 核")
                metricRow("内存", value: bytes(sysinfo?["mem_used_kb"]?.doubleValue.map { $0 * 1024 }),
                          detail: String(format: "%.0f%%", sysinfo?["mem_percent"]?.doubleValue ?? 0))
                metricRow("磁盘", value: bytes(sysinfo?["disk_used"]?.doubleValue),
                          detail: String(format: "%.0f%%", sysinfo?["disk_percent"]?.doubleValue ?? 0))
                metricRow("负载", value: String(format: "%.2f / %.2f / %.2f",
                                               sysinfo?["load1"]?.doubleValue ?? 0,
                                               sysinfo?["load5"]?.doubleValue ?? 0,
                                               sysinfo?["load15"]?.doubleValue ?? 0),
                          detail: "1/5/15 分钟")
                metricRow("运行", value: uptime(sysinfo?["uptime_sec"]?.intValue ?? 0), detail: "")
            }
        }
    }

    private func metricRow(_ label: String, value: String, detail: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)
                .frame(width: 36, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .medium).monospacedDigit())
                .foregroundStyle(Theme.ink)
            Spacer()
            Text(detail)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(Theme.ink3)
        }
    }

    private func bytes(_ value: Double?) -> String {
        guard let value = value else { return "—" }
        let gb = value / 1_073_741_824
        if gb >= 1 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", value / 1_048_576)
    }

    private func uptime(_ seconds: Int) -> String {
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 { return "\(days) 天 \(hours) 小时" }
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        return "\(minutes) 分"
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

        if let deviceData = try? await APIClient.shared.call(
            path: "/api/Login/Devices", method: "GET",
            base: settings.baseURLString, token: settings.apiToken) {
            devices = deviceData["devices"]?.arrayValue
                ?? deviceData["list"]?.arrayValue
                ?? deviceData.arrayValue
                ?? []
        }

        // 系统指标走更新器（9099），公开只读
        var components = URLComponents(string: settings.updaterURLString.trimmedSlash + "/api/sysinfo")
        components?.queryItems = [URLQueryItem(name: "ts", value: String(Int(Date().timeIntervalSince1970)))]
        if let url = components?.url,
           let (data, _) = try? await URLSession.shared.data(from: url),
           let object = try? JSONSerialization.jsonObject(with: data) {
            sysinfo = JSONValue(any: object)
        }
    }
}