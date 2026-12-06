import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager

    @State private var testing = false
    @State private var testResult: String?
    @State private var testOK = false

    private var appVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return version + " (" + build + ")"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("服务器").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        InkField(title: "地址", text: $settings.baseURLString, placeholder: "http://192.168.1.30:8088")
                        InkField(title: "API Token", text: $settings.apiToken, placeholder: "conf/app.conf 的 apitoken", secure: true)
                        Button {
                            testConnection()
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
                        Text("应用更新").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        InkField(title: "更新清单地址", text: $settings.updateManifestURL,
                                 placeholder: "http://192.168.1.30:9099/api/app/latest")
                        NavigationLink(destination: UpdateView()) {
                            HStack {
                                Text("检查更新")
                                    .font(.system(size: 15, weight: .medium))
                                Spacer()
                                Text(updater.hasUpdate ? "有新版本" : updater.currentVersion)
                                    .font(Theme.label())
                                    .foregroundStyle(updater.hasUpdate ? Theme.signal : Theme.ink3)
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Theme.ink3)
                            }
                            .frame(height: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if settings.isInsecure {
                    InsecureWarning()
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("关于").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink2)
                        KeyValueRow(key: "应用版本", value: appVersion)
                        KeyValueRow(key: "系统", value: UIDevice.current.systemVersion)
                        KeyValueRow(key: "设备", value: UIDevice.current.model)
                        Text("令牌保存在 Keychain，不随备份迁移；接口请求不走缓存、不存 Cookie。")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.ink3)
                            .padding(.top, 2)
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func testConnection() {
        testing = true
        testResult = nil
        Task { @MainActor in
            defer { testing = false }
            do {
                let data = try await APIClient.shared.call(
                    path: "/healthz", method: "GET",
                    base: settings.baseURLString, token: "")
                let version = data["version"]?.stringValue ?? "?"
                testResult = "连通，服务版本 " + version
                testOK = true
                Haptic.success()
            } catch {
                testResult = error.localizedDescription
                testOK = false
            }
        }
    }
}
