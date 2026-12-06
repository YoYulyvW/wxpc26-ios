import SwiftUI

/// 群聊：从通讯录里筛出 xxx@chatroom，点进去改群名/公告。
struct GroupsView: View {
    var wxid: String = ""

    @EnvironmentObject private var settings: AppSettings

    @State private var groups: [JSONValue] = []
    @State private var query = ""
    @State private var loading = false
    @State private var error: String?

    private var filtered: [JSONValue] {
        guard !query.isEmpty else { return groups }
        return groups.filter { name($0).localizedCaseInsensitiveContains(query) || qid($0).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if loading && groups.isEmpty {
                    EmptyHint(text: "读取群列表…")
                } else if groups.isEmpty {
                    EmptyHint(text: "没有群。先登录，并让服务端拉一次通讯录。")
                }
                ForEach(Array(filtered.enumerated()), id: \.offset) { _, item in
                    NavigationLink(destination: GroupDetailView(qid: qid(item), name: name(item))) {
                        HStack(spacing: Theme.s3) {
                            AvatarView(urlString: item["headImgUrl"]?.stringValue, name: name(item), size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name(item))
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Theme.ink)
                                    .lineLimit(1)
                                Text(qid(item))
                                    .font(.system(size: 11).monospacedDigit())
                                    .foregroundStyle(Theme.ink3)
                                    .lineLimit(1)
                            }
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
                    InkDivider().padding(.leading, 72)
                }
                if let error = error {
                    ErrorBanner(message: error).padding(Theme.s4)
                }
            }
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .searchable(text: $query, prompt: "搜索群名")
        .navigationTitle("群聊")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { if groups.isEmpty { await load() } }
    }

    private func name(_ item: JSONValue) -> String {
        item["nickName"]?.stringValue ?? item["nickname"]?.stringValue ?? item["remark"]?.stringValue ?? qid(item)
    }

    private func qid(_ item: JSONValue) -> String {
        item["wxid"]?.stringValue ?? item["userName"]?.stringValue ?? ""
    }

    @MainActor
    private func load() async {
        loading = true
        do {
            var wxidValue = wxid
            if wxidValue.isEmpty {
                let list = try await APIClient.shared.call(
                    path: "/api/Login/List", method: "GET",
                    base: settings.baseURLString, token: settings.apiToken)
                let sessions = Session.list(from: list)
                wxidValue = sessions.first(where: { $0.online && !$0.wxid.isEmpty })?.wxid
                    ?? sessions.first(where: { !$0.wxid.isEmpty })?.wxid
                    ?? ""
            }
            guard !wxidValue.isEmpty else {
                throw APIError(message: "还没有已登录的微信号")
            }
            let data = try await APIClient.shared.call(
                path: "/api/Friend/GetContractList",
                body: ["wxid": wxidValue, "type": 0],
                base: settings.baseURLString, token: settings.apiToken)
            let all = data.arrayValue ?? data["list"]?.arrayValue ?? []
            groups = all.filter { qid($0).contains("@chatroom") }
            error = nil
        } catch {
            if !isCancelled(error) { self.error = error.localizedDescription }
        }
        loading = false
    }
}

struct GroupDetailView: View {
    let qid: String
    let name: String

    @EnvironmentObject private var settings: AppSettings
    @State private var content = ""
    @State private var result: JSONValue?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Theme.ink)
                        Text(qid).font(.system(size: 11).monospacedDigit()).foregroundStyle(Theme.ink3)
                    }
                }
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        InkField(title: "群名 / 公告内容", text: $content, placeholder: "")
                        Button("查群信息") { call("/api/Group/GetInfoDetail", body: ["qid": qid]) }
                            .buttonStyle(GhostButtonStyle())
                        HStack(spacing: Theme.s3) {
                            Button("改群名") { call("/api/Group/SetName", body: ["qid": qid, "content": content]) }
                                .buttonStyle(GhostButtonStyle())
                            Button("改公告") { call("/api/Group/SetAnnouncement", body: ["qid": qid, "content": content]) }
                                .buttonStyle(GhostButtonStyle())
                        }
                        if busy { ProgressView() }
                    }
                }
                if let error = error { ErrorBanner(message: error) }
                if let result = result { Card { JSONTextView(value: result) } }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func call(_ path: String, body: [String: Any]) {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                result = try await APIClient.shared.call(
                    path: path, body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("已完成")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
