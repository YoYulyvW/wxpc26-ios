import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager

    @State private var testing = false
    @State private var testResult: String?
    @State private var testOK = false
    @State private var serverExpanded = false
    @State private var serverStatus = "未配置"
    @State private var serverStatusColor: Color = Theme.ink3
    @State private var probeTask: Task<Void, Never>?

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return version + " (" + build + ")"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card(padding: Theme.s3) {
                    VStack(spacing: 0) {
                        RowLink(icon: "arrow.down.circle", title: "应用更新",
                                detail: updater.hasUpdate ? "有新版本" : updater.currentVersion) { UpdateView() }
                        InkDivider()
                        InkDivider()
                        RowLink(icon: "megaphone", title: "公众号", detail: "a8key") { OfficialAccountsView() }
                        InkDivider()
                        RowLink(icon: "square.stack.3d.up", title: "小程序", detail: "JSLogin") { MiniProgramView() }
                        InkDivider()
                        RowLink(icon: "hammer", title: "API 调试", detail: "88 个接口") { APIConsoleView() }
                    }
                }

                CollapsibleCard(title: "服务器",
                                statusText: serverStatus,
                                statusColor: serverStatusColor,
                                expanded: $serverExpanded) {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        InkField(title: "地址", text: $settings.baseURLString, placeholder: "http://192.168.1.30:8088")
                        MaskedTokenField(title: "API Token", text: $settings.apiToken, placeholder: "conf/app.conf 的 apitoken")
                        Button {
                            test()
                        } label: {
                            HStack(spacing: 8) {
                                if testing { ProgressView().tint(Theme.primaryText) }
                                Text(testing ? "测试中…" : "测试连接")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(testing)
                        if let testResult = testResult {
                            Text(testResult)
                                .font(Theme.label())
                                .foregroundStyle(testOK ? Theme.jade : Theme.signal)
                        }
                    }
                }

                if settings.isInsecure { InsecureWarning() }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("关于").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        KeyValueRow(key: "版本", value: appVersion)
                        KeyValueRow(key: "系统", value: UIDevice.current.systemVersion)
                        KeyValueRow(key: "设备", value: UIDevice.current.model)
                        Text("令牌存 Keychain，不随备份迁移；请求不走缓存、不存 Cookie。")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.ink3)
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, 96)
        }
        .background(PaperBackground())
        .navigationTitle("我")
        .navigationBarTitleDisplayMode(.inline)
        .task { await probe() }
        // 改 token 后别每个字符都探一次，停手 0.7s 再验
        .onChange(of: settings.apiToken) { _ in
            probeTask?.cancel()
            probeTask = Task {
                try? await Task.sleep(nanoseconds: 700_000_000)
                if Task.isCancelled { return }
                await probe()
            }
        }
        .onDisappear { probeTask?.cancel() }
    }

    /// 收起态只给结论：已连接 / 连接失败 / 未配置
    private func probe() async {
        let base = settings.baseURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else {
            serverStatus = "未配置"
            serverStatusColor = Theme.ink3
            return
        }
        do {
            // healthz 不校验 token，必须再打一个要鉴权的接口才能判断 token 对不对
            _ = try await APIClient.shared.call(
                path: "/api/Login/List", method: "GET",
                base: base, token: settings.apiToken)
            serverStatus = "已连接"
            serverStatusColor = Theme.wechat
        } catch {
            if isCancelled(error) { return }
            serverStatus = "连接失败"
            serverStatusColor = Theme.signal
        }
    }

    private func test() {
        testing = true
        testResult = nil
        Task { @MainActor in
            defer { testing = false }
            do {
                let data = try await APIClient.shared.call(
                    path: "/healthz", method: "GET",
                    base: settings.baseURLString, token: settings.apiToken)
                // healthz 是免鉴权的，能通只说明服务器活着；再验一次 token
                _ = try await APIClient.shared.call(
                    path: "/api/Login/List", method: "GET",
                    base: settings.baseURLString, token: settings.apiToken)
                testResult = "连通，服务版本 " + (data["version"]?.stringValue ?? "?")
                testOK = true
                serverStatus = "已连接"
                serverStatusColor = Theme.wechat
                ToastCenter.shared.show("连接正常")
            } catch {
                testResult = error.localizedDescription
                testOK = false
                serverStatus = "连接失败"
                serverStatusColor = Theme.signal
            }
        }
    }
}