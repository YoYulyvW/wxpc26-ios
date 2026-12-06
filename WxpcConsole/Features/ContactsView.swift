import SwiftUI

/// 通讯录：按首字母分组，头像 + 备注 + wxid，点击看原始字段。
struct ContactsView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var items: [JSONValue] = []
    @State private var query = ""
    @State private var loading = false
    @State private var error: String?
    @State private var account = ""

    private var filtered: [JSONValue] {
        let friends = items.filter { !wxid($0).contains("@chatroom") }
        guard !query.isEmpty else { return friends }
        return friends.filter {
            displayName($0).localizedCaseInsensitiveContains(query) || wxid($0).localizedCaseInsensitiveContains(query)
        }
    }

    private var sections: [(String, [JSONValue])] {
        var buckets: [String: [JSONValue]] = [:]
        for item in filtered {
            buckets[initial(item), default: []].append(item)
        }
        return buckets.keys.sorted().map { key in
            (key, (buckets[key] ?? []).sorted { displayName($0) < displayName($1) })
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                NavigationLink(destination: GroupsView(wxid: account)) {
                    HStack(spacing: Theme.s3) {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.wechat)
                            .frame(width: 42, height: 42)
                            .background(Theme.surfaceSunken)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        Text("群聊")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Theme.ink)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.ink3)
                    }
                    .padding(.horizontal, Theme.s4)
                    .frame(height: 64)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                InkDivider().padding(.leading, 70)

                if loading && items.isEmpty {
                    EmptyHint(text: "读取通讯录…")
                }
                if items.isEmpty && !loading {
                    EmptyHint(text: "还没有通讯录。先登录微信号，再下拉刷新。")
                }
                ForEach(sections, id: \.0) { section in
                    Text(section.0)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.ink3)
                        .padding(.horizontal, Theme.s4)
                        .padding(.top, Theme.s3)
                        .padding(.bottom, 4)
                    ForEach(Array(section.1.enumerated()), id: \.offset) { _, item in
                        NavigationLink(destination: RawJSONView(title: displayName(item), value: item)) {
                            HStack(spacing: Theme.s3) {
                                AvatarView(urlString: avatar(item), name: displayName(item), size: 42)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(displayName(item))
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(wxid(item))
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            .padding(.horizontal, Theme.s4)
                            .frame(height: 60)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        InkDivider().padding(.leading, 70)
                    }
                }
                if let error = error {
                    ErrorBanner(message: error).padding(Theme.s4)
                }
            }
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .searchable(text: $query, prompt: "搜索昵称 / wxid")
        .navigationTitle("通讯录")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load(type: 1) }
        .task { if items.isEmpty { await load(type: 0) } }
    }

    private func displayName(_ item: JSONValue) -> String {
        item["nickName"]?.stringValue
            ?? item["nickname"]?.stringValue
            ?? item["NickName"]?.stringValue
            ?? item["remark"]?.stringValue
            ?? item["userName"]?.stringValue
            ?? wxid(item)
    }

    private func wxid(_ item: JSONValue) -> String {
        item["wxid"]?.stringValue
            ?? item["userName"]?.stringValue
            ?? item["username"]?.stringValue
            ?? ""
    }

    private func avatar(_ item: JSONValue) -> String? {
        item["headImgUrl"]?.stringValue
            ?? item["smallHeadImgUrl"]?.stringValue
            ?? item["bigHeadImgUrl"]?.stringValue
            ?? item["avatarUrl"]?.stringValue
    }

    private func initial(_ item: JSONValue) -> String {
        let name = displayName(item)
        let latin = name.applyingTransform(.toLatin, reverse: false)?
            .applyingTransform(.stripDiacritics, reverse: false) ?? name
        let first = String(latin.prefix(1)).uppercased()
        if first.range(of: "^[A-Z]$", options: .regularExpression) != nil { return first }
        return "#"
    }

    @MainActor
    private func load(type: Int) async {
        loading = true
        do {
            let wxidValue = try await resolveWxid()
            account = wxidValue
            let data = try await APIClient.shared.call(
                path: "/api/Friend/GetContractList",
                body: ["wxid": wxidValue, "type": type],
                base: settings.baseURLString, token: settings.apiToken)
            if let list = data.arrayValue {
                items = list
            } else if let list = data["list"]?.arrayValue ?? data["friends"]?.arrayValue ?? data["contactList"]?.arrayValue {
                items = list
            } else {
                items = data.objectValue.map { [JSONValue.object($0)] } ?? []
            }
            error = nil
        } catch {
            if !isCancelled(error) { self.error = error.localizedDescription }
        }
        loading = false
    }

    private func resolveWxid() async throws -> String {
        let data = try await APIClient.shared.call(
            path: "/api/Login/List", method: "GET",
            base: settings.baseURLString, token: settings.apiToken)
        let sessions = Session.list(from: data)
        if let value = sessions.first(where: { $0.online && !$0.wxid.isEmpty })?.wxid { return value }
        if let value = sessions.first(where: { !$0.wxid.isEmpty })?.wxid { return value }
        throw APIError(message: "还没有已登录的微信号，先去「微信」页扫码")
    }
}
