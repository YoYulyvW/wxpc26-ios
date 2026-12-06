import SwiftUI

struct APIConsoleView: View {
    @State private var query = ""

    private var filtered: [Endpoint] {
        guard !query.isEmpty else { return Endpoints.all }
        return Endpoints.all.filter {
            $0.path.localizedCaseInsensitiveContains(query) || $0.summary.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s2) {
                ForEach(filtered) { endpoint in
                    NavigationLink(destination: EndpointRunnerView(endpoint: endpoint)) {
                        HStack(alignment: .center, spacing: Theme.s3) {
                            Text(endpoint.method)
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(endpoint.method == "GET" ? Theme.ice : Theme.jade)
                                .frame(width: 34, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(endpoint.path)
                                    .font(.system(size: 13, weight: .medium).monospaced())
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text(endpoint.summary)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Theme.ink3)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.ink3)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, Theme.s3)
                        .background(Theme.surface)
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                .stroke(Theme.ruleSoft, lineWidth: 1)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .searchable(text: $query, prompt: "接口路径或说明")
        .navigationTitle("API 调试")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct EndpointRunnerView: View {
    let endpoint: Endpoint

    @EnvironmentObject private var settings: AppSettings

    @State private var bodyText = ""
    @State private var response: JSONValue?
    @State private var error: String?
    @State private var busy = false
    @State private var accounts: [Session] = []
    @State private var wxid = ""
    @AppStorage("wxpc.selectedWxid") private var savedWxid = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(endpoint.method + " " + endpoint.path)
                            .font(.system(size: 12, weight: .semibold).monospaced())
                            .foregroundStyle(Theme.ink)
                        Text(endpoint.summary)
                            .font(.system(size: 12))
                            .foregroundStyle(Theme.ink3)
                    }
                }

                if endpoint.method != "GET" {
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("请求体")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.ink2)
                            AccountPicker(wxid: $wxid, accounts: accounts)
                            if !wxid.isEmpty {
                                Button("把当前账号 wxid 填入请求体") { fillWxid() }
                                    .font(Theme.label())
                                    .foregroundStyle(Theme.jade)
                                    .buttonStyle(.plain)
                            }
                            TextEditor(text: $bodyText)
                                .font(.system(size: 12, design: .monospaced))
                                .scrollContentBackground(.hidden)
                                .frame(height: 220)
                                .padding(8)
                                .background(Theme.surfaceSunken)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                        .stroke(Theme.ruleSoft, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        }
                    }
                }

                Button {
                    send()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(Theme.primaryText) }
                        Text(busy ? "请求中…" : "发送")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)

                if let error = error { ErrorBanner(message: error) }
                if let response = response {
                    Card {
                        VStack(alignment: .leading, spacing: Theme.s3) {
                            Text("响应")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.ink2)
                            JSONTextView(value: response)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(endpoint.path.split(separator: "/").last.map(String.init) ?? "接口")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if bodyText.isEmpty { bodyText = endpoint.defaultBody }
        }
        .task {
            accounts = await loadAccounts(base: settings.baseURLString, token: settings.apiToken)
            if wxid.isEmpty {
                wxid = accounts.contains(where: { $0.wxid == savedWxid }) ? savedWxid : (accounts.first?.wxid ?? "")
            }
            autofillWxid()
        }
        .onChange(of: wxid) { value in
            savedWxid = value
            autofillWxid()
        }
    }

    /// 请求体里已经有 wxid 字段时，跟着选中账号自动改。
    private func autofillWxid() {
        guard !wxid.isEmpty, var object = JSONValue.parse(bodyText)?.objectValue else { return }
        guard object.keys.contains("wxid") else { return }
        object["wxid"] = .string(wxid)
        bodyText = JSONValue.object(object).prettyJSON
    }

    private func fillWxid() {
        guard !wxid.isEmpty else { return }
        if var object = JSONValue.parse(bodyText)?.objectValue {
            object["wxid"] = .string(wxid)
            bodyText = JSONValue.object(object).prettyJSON
            ToastCenter.shared.show("已填入 wxid")
        } else {
            bodyText = "{\n  \"wxid\": \"" + wxid + "\"\n}"
            ToastCenter.shared.show("已重建请求体")
        }
    }

    private func send() {
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            var body: [String: Any]?
            if endpoint.method != "GET" {
                guard let parsed = JSONValue.parse(bodyText), let object = parsed.objectValue else {
                    error = "请求体不是合法 JSON 对象"
                    return
                }
                body = object.mapValues { $0.anyValue }
            }
            do {
                let value = try await APIClient.shared.rawCall(
                    path: endpoint.path, method: endpoint.method, body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                response = value
                Haptic.tap()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
