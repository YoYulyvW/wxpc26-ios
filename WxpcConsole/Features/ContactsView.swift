import SwiftUI

struct ContactsView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var items: [JSONValue] = []
    @State private var query = ""
    @State private var loading = false
    @State private var error: String?
    @State private var rawResponse: JSONValue?

    private var filtered: [JSONValue] {
        guard !query.isEmpty else { return items }
        return items.filter { $0.prettyJSON.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Card {
                    HStack(spacing: Theme.s3) {
                        Button("读缓存") { load(type: 0) }
                            .buttonStyle(GhostButtonStyle())
                        Button("全量刷新") { load(type: 1) }
                            .buttonStyle(GhostButtonStyle())
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(Theme.ink3)
                    TextField("搜索昵称 / wxid", text: $query)
                        .font(.system(size: 14))
                        .textInputAutocapitalization(.never)
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .background(Theme.surfaceSunken)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                        .stroke(Theme.ruleSoft, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))

                if loading {
                    EmptyHint(text: "读取中…")
                } else if items.isEmpty {
                    EmptyHint(text: "还没有通讯录。先登录，再点「读缓存」。")
                } else {
                    Text("\(filtered.count) 位联系人")
                        .font(Theme.label())
                        .foregroundStyle(Theme.ink3)
                    ForEach(Array(filtered.enumerated()), id: \.offset) { _, item in
                        ContactRow(value: item)
                    }
                }

                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("通讯录")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func load(type: Int) {
        loading = true
        error = nil
        Task { @MainActor in
            defer { loading = false }
            do {
                let wxid = try await resolveWxid()
                let data = try await APIClient.shared.call(
                    path: "/api/Friend/GetContractList",
                    body: ["wxid": wxid, "type": type],
                    base: settings.baseURLString, token: settings.apiToken)
                rawResponse = data
                if let list = data.arrayValue {
                    items = list
                } else if let list = data["list"]?.arrayValue ?? data["friends"]?.arrayValue ?? data["contactList"]?.arrayValue {
                    items = list
                } else {
                    items = data.objectValue.map { [JSONValue.object($0)] } ?? []
                }
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    /// 通讯录接口要求带一个已登录账号，直接从会话列表取第一个在线 wxid。
    private func resolveWxid() async throws -> String {
        let data = try await APIClient.shared.call(
            path: "/api/Login/List", method: "GET",
            base: settings.baseURLString, token: settings.apiToken)
        let sessions = Session.list(from: data)
        if let wxid = sessions.first(where: { !$0.wxid.isEmpty && $0.online })?.wxid {
            return wxid
        }
        if let wxid = sessions.first(where: { !$0.wxid.isEmpty })?.wxid {
            return wxid
        }
        throw APIError(message: "还没有已登录会话，先去「登录」扫码")
    }
}

struct ContactRow: View {
    let value: JSONValue

    private var name: String {
        value["nickName"]?.stringValue
            ?? value["nickname"]?.stringValue
            ?? value["NickName"]?.stringValue
            ?? value["userName"]?.stringValue
            ?? value["wxid"]?.stringValue
            ?? "未命名"
    }

    private var sub: String {
        value["wxid"]?.stringValue
            ?? value["userName"]?.stringValue
            ?? value["alias"]?.stringValue
            ?? ""
    }

    var body: some View {
        NavigationLink(destination: RawJSONView(title: name, value: value)) {
            HStack(spacing: Theme.s3) {
                Text(String(name.prefix(1)))
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                    .frame(width: 34, height: 34)
                    .background(Theme.surfaceSunken)
                    .clipShape(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(name)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.ink)
                    if !sub.isEmpty {
                        Text(sub)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.ink3)
            }
            .frame(height: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct RawJSONView: View {
    let title: String
    let value: JSONValue

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Card { JSONTextView(value: value) }
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(value.flattened(), id: \.0) { pair in
                            KeyValueRow(key: pair.0, value: pair.1)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
