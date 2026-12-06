import SwiftUI
import Foundation

struct UpdateView: View {
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var updater: AppUpdateManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("当前版本")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(updater.currentVersion)
                                .font(Theme.number(30))
                                .foregroundStyle(Theme.ink)
                            Text("build " + String(updater.currentBuild))
                                .font(.system(size: 12).monospacedDigit())
                                .foregroundStyle(Theme.ink3)
                        }
                        InkField(title: "更新清单", text: $settings.updateManifestURL,
                                 placeholder: "https://raw.githubusercontent.com/…/app/latest.json")
                        Button {
                            Task {
                                await updater.check()
                                ToastCenter.shared.show(updater.hasUpdate ? "发现新版本" : "已是最新版本")
                            }
                        } label: {
                            HStack(spacing: 8) {
                                if updater.checking { ProgressView().tint(Theme.primaryText) }
                                Text(updater.checking ? "检查中…" : "检查更新")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(updater.checking)
                    }
                }

                if let latest = updater.latest {
                    Card {
                        VStack(alignment: .leading, spacing: Theme.s3) {
                            HStack {
                                Text("最新版本")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Theme.ink2)
                                Spacer()
                                StatusPill(text: updater.hasUpdate ? "可更新" : "已是最新",
                                           color: updater.hasUpdate ? Theme.signal : Theme.jade)
                            }
                            KeyValueRow(key: "版本", value: latest.version + " (" + String(latest.build) + ")")
                            KeyValueRow(key: "大小", value: latest.size > 0 ? String(format: "%.1f MB", Double(latest.size) / 1_048_576) : "—")
                            KeyValueRow(key: "最低系统", value: latest.minIOS.isEmpty ? "—" : latest.minIOS)
                            if !latest.notes.isEmpty {
                                Text(latest.notes)
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.ink2)
                                    .padding(.top, 2)
                            }
                            if updater.hasUpdate {
                                Button {
                                    Task {
                                        await updater.downloadAndInstall()
                                        ToastCenter.shared.show(updater.errorText == nil ? "已交给 TrollStore 安装" : "安装失败", error: updater.errorText != nil)
                                    }
                                } label: {
                                    HStack(spacing: 8) {
                                        if updater.downloading { ProgressView().tint(Theme.primaryText) }
                                        Text(updater.downloading ? "下载中…" : "下载并安装")
                                    }
                                }
                                .buttonStyle(PrimaryButtonStyle())
                                .disabled(updater.downloading)
                                Text("会下载 IPA、校验 sha256，然后交给 TrollStore 覆盖安装。")
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.ink3)
                            }
                        }
                    }
                }

                if let error = updater.errorText {
                    ErrorBanner(message: error)
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("更新链路")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        KeyValueRow(key: "清单", value: "/api/app/latest")
                        KeyValueRow(key: "安装包", value: "/app/WxpcConsole-<版本>.ipa")
                        KeyValueRow(key: "安装方式", value: "apple-magnifier://install")
                        Text("清单由 CI 在打包后推送，sha256 校验失败会直接拒绝安装。")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.ink3)
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("应用更新")
        .navigationBarTitleDisplayMode(.inline)
        .task { if updater.latest == nil { await updater.check() } }
    }
}
