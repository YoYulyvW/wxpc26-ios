import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager

    @State private var testing = false
    @State private var testResult: String?
    @State private var testOK = false
    @State private var previewTab = 0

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

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("服务器").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        InkField(title: "地址", text: $settings.baseURLString, placeholder: "http://192.168.1.30:8088")
                        InkField(title: "API Token", text: $settings.apiToken, placeholder: "conf/app.conf 的 apitoken")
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

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        HStack {
                            Text("标签栏玻璃")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.ink2)
                            Spacer()
                            Button("重置") {
                                settings.tabTransparency = 0.55
                                settings.tabBlur = 0.35
                                ToastCenter.shared.show("已恢复默认")
                            }
                            .font(Theme.label())
                            .foregroundStyle(Theme.jade)
                            .buttonStyle(.plain)
                        }
                        glassSlider("透明度", value: $settings.tabTransparency, hint: "越高越透")
                        glassSlider("模糊度", value: $settings.tabBlur, hint: "越高越糊")
                        glassPreview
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
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("我")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func glassSlider(_ title: String, value: Binding<Double>, hint: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(title).font(Theme.label()).foregroundStyle(Theme.ink3)
                Text(hint).font(.system(size: 10)).foregroundStyle(Theme.ink3.opacity(0.75))
                Spacer()
                Text("\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Theme.ink2)
            }
            Slider(value: value, in: 0...1)
                .tint(Theme.jade)
        }
    }

    private var glassPreview: some View {
        ZStack {
            HStack(spacing: 10) {
                ForEach(0..<3, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(index == 0 ? Theme.jade.opacity(0.30) : Theme.signal.opacity(0.18))
                        .frame(height: 60)
                }
            }
            .padding(.horizontal, Theme.s3)

            InkTabBar(index: $previewTab,
                      titles: ["账号", "网关", "设置"],
                      icons: ["person.text.rectangle.fill", "server.rack", "gearshape.fill"],
                      glassOpacity: settings.tabTransparency,
                      glassBlur: settings.tabBlur)
        }
        .frame(height: 70)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(Theme.ruleSoft, lineWidth: 1))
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
                testResult = "连通，服务版本 " + (data["version"]?.stringValue ?? "?")
                testOK = true
                ToastCenter.shared.show("连接正常")
            } catch {
                testResult = error.localizedDescription
                testOK = false
            }
        }
    }
}