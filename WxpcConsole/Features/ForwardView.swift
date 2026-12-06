import SwiftUI

struct ForwardView: View {
    var wxid: String = ""

    @EnvironmentObject private var settings: AppSettings

    @State private var forwardURL = ""
    @State private var forwardToken = ""
    @State private var botToken = ""
    @State private var chatId = ""
    @State private var proxy = ""
    @State private var message: String?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("新消息 HTTP 转发")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        InkField(title: "回调地址（留空 = 关闭）", text: $forwardURL, placeholder: "https://example.com/wx/hook")
                        InkField(title: "Token", text: $forwardToken, placeholder: "可选")
                        HStack(spacing: Theme.s3) {
                            Button("读取") { readForward() }.buttonStyle(GhostButtonStyle())
                            Button("保存") { saveForward() }.buttonStyle(GhostButtonStyle())
                            Button("复制 URL") {
                                guard !forwardURL.isEmpty else {
                                    ToastCenter.shared.show("还没有转发地址", error: true)
                                    return
                                }
                                UIPasteboard.general.string = forwardURL
                                ToastCenter.shared.show("转发 URL 已复制")
                            }
                            .buttonStyle(GhostButtonStyle())
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("Telegram 掉线通知")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        InkField(title: "Bot Token", text: $botToken, placeholder: "123456:AA…")
                        InkField(title: "Chat ID", text: $chatId, placeholder: "123456789")
                        InkField(title: "代理（可选）", text: $proxy, placeholder: "socks5://127.0.0.1:1080")
                        HStack(spacing: Theme.s3) {
                            Button("读取") { readTelegram() }.buttonStyle(GhostButtonStyle())
                            Button("保存") { saveTelegram() }.buttonStyle(GhostButtonStyle())
                            Button("测试") { testTelegram() }.buttonStyle(GhostButtonStyle())
                        }
                    }
                }

                if busy { ProgressView() }
                if let message = message {
                    Text(message).font(Theme.label()).foregroundStyle(Theme.jade)
                }
                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(wxid.isEmpty ? "转发与通知（全部）" : "转发 · " + wxid)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            readForward()
            readTelegram()
        }
    }

    private func readForward() {
        Task { @MainActor in
            guard let data = try? await APIClient.shared.call(
                path: "/api/Msg/GetForward", method: "GET", query: ["wxid": wxid],
                base: settings.baseURLString, token: settings.apiToken) else { return }
            forwardURL = data["url"]?.stringValue ?? ""
            forwardToken = data["token"]?.stringValue ?? ""
            ToastCenter.shared.show("已读取转发配置")
        }
    }

    private func saveForward() {
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Msg/SetForward",
                    body: ["wxid": wxid, "url": forwardURL, "token": forwardToken, "timeoutSec": 10],
                    base: settings.baseURLString, token: settings.apiToken)
                message = forwardURL.isEmpty ? "已关闭转发" : "转发已保存"
                ToastCenter.shared.show(forwardURL.isEmpty ? "已关闭转发" : "转发已保存")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func readTelegram() {
        Task { @MainActor in
            guard let data = try? await APIClient.shared.call(
                path: "/api/Msg/GetTelegram", method: "GET",
                base: settings.baseURLString, token: settings.apiToken) else { return }
            botToken = data["botToken"]?.stringValue ?? ""
            chatId = data["chatId"]?.stringValue ?? data["userId"]?.stringValue ?? ""
            proxy = data["proxy"]?.stringValue ?? ""
            ToastCenter.shared.show("已读取 Telegram 配置")
        }
    }

    private func saveTelegram() {
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Msg/SetTelegram",
                    body: ["botToken": botToken, "chatId": chatId, "userId": chatId, "proxy": proxy],
                    base: settings.baseURLString, token: settings.apiToken)
                message = "Telegram 设置已保存"
                ToastCenter.shared.show("Telegram 设置已保存")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func testTelegram() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Msg/TestTelegram", body: [:],
                    base: settings.baseURLString, token: settings.apiToken)
                message = "测试消息已发出"
                ToastCenter.shared.show("测试消息已发出")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
