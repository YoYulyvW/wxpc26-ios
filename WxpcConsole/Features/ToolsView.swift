import SwiftUI

struct ToolsView: View {
    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                Card(padding: Theme.s3) {
                    VStack(spacing: 0) {
                        RowLink(icon: "arrowshape.turn.up.right", title: "消息转发", detail: "HTTP / Telegram") { ForwardView() }
                        InkDivider()
                        RowLink(icon: "megaphone", title: "公众号", detail: "a8key / OAuth") { OfficialAccountsView() }
                        InkDivider()
                        RowLink(icon: "square.stack.3d.up", title: "小程序", detail: "登录 / 授权") { MiniProgramView() }
                        InkDivider()
                        RowLink(icon: "hammer", title: "API 调试", detail: "88 个接口") { APIConsoleView() }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("说明")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        Text("公众号、小程序走网关的 a8key 与 JSLogin 链路；应用更新在「我」里。")
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.ink3)
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("工具")
        .navigationBarTitleDisplayMode(.inline)
    }
}


struct OfficialAccountsView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var accounts: [Session] = []
    @State private var wxid = ""
    @AppStorage("wxpc.selectedWxid") private var savedWxid = ""
    @State private var url = ""
    @State private var result: JSONValue?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        AccountPicker(wxid: $wxid, accounts: accounts)
                        InkField(title: "公众号文章链接", text: $url, placeholder: "https://mp.weixin.qq.com/s/...")
                        Button { fetch() } label: {
                            HStack(spacing: 8) {
                                if busy { ProgressView().tint(Theme.primaryText) }
                                Text(busy ? "请求中…" : "取 a8key")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(busy || url.isEmpty)
                    }
                }
                if let error = error { ErrorBanner(message: error) }
                if let result = result { Card { JSONTextView(value: result) } }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("公众号")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            accounts = await loadAccounts(base: settings.baseURLString, token: settings.apiToken)
            if wxid.isEmpty {
                wxid = accounts.contains(where: { $0.wxid == savedWxid }) ? savedWxid : (accounts.first?.wxid ?? "")
            }
        }
        .onChange(of: wxid) { value in savedWxid = value }
    }

    private func fetch() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                result = try await APIClient.shared.call(
                    path: "/api/OfficialAccounts/GetA8Key",
                    body: ["url": url, "wxid": wxid, "scene": 0],
                    base: settings.baseURLString, token: settings.apiToken)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

struct MiniProgramView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var accounts: [Session] = []
    @State private var wxid = ""
    @AppStorage("wxpc.selectedWxid") private var savedWxid = ""
    @State private var appid = ""
    @State private var result: JSONValue?
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        AccountPicker(wxid: $wxid, accounts: accounts)
                        InkField(title: "小程序 appid", text: $appid, placeholder: "wx1234567890abcdef")
                        Button("取 session") { login() }
                            .buttonStyle(PrimaryButtonStyle())
                            .disabled(appid.isEmpty)
                    }
                }
                if let error = error { ErrorBanner(message: error) }
                if let result = result { Card { JSONTextView(value: result) } }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("小程序")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            accounts = await loadAccounts(base: settings.baseURLString, token: settings.apiToken)
            if wxid.isEmpty {
                wxid = accounts.contains(where: { $0.wxid == savedWxid }) ? savedWxid : (accounts.first?.wxid ?? "")
            }
        }
        .onChange(of: wxid) { value in savedWxid = value }
    }

    private func login() {
        Task { @MainActor in
            do {
                result = try await APIClient.shared.call(
                    path: "/api/Wxapp/JSLogin",
                    body: ["appId": appid, "wxid": wxid],
                    base: settings.baseURLString, token: settings.apiToken)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

