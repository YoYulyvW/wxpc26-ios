import SwiftUI

/// 会话续传：有效期、立即续传、快照列表（对齐前端的“会话续传”卡片）。
struct ResumeView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var ttl = "30m"
    @State private var snapshots: [JSONValue] = []
    @State private var loading = false
    @State private var error: String?
    @State private var pending: String?

    private let ttlOptions = ["30m", "1h", "3h", "6h", "12h", "24h"]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("有效期")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        Picker("有效期", selection: $ttl) {
                            ForEach(ttlOptions, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        HStack(spacing: Theme.s3) {
                            Button("保存") { saveTTL() }
                                .buttonStyle(GhostButtonStyle())
                            Button("全部续传") { resumeAll() }
                                .buttonStyle(PrimaryButtonStyle())
                        }
                        Text("服务启动时会自动续传未过期快照；快照过期或被踢只能重新扫码。")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.ink3)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        HStack {
                            Text("快照")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.ink2)
                            Spacer()
                            Text("\(snapshots.count) 份")
                                .font(Theme.label())
                                .foregroundStyle(Theme.ink3)
                        }
                        if loading && snapshots.isEmpty { EmptyHint(text: "读取中…") }
                        if snapshots.isEmpty && !loading { EmptyHint(text: "还没有快照，登录成功后生成") }
                        ForEach(Array(snapshots.enumerated()), id: \.offset) { _, item in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(item["deviceId"]?.stringValue ?? "—")
                                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                                        .foregroundStyle(Theme.ink)
                                    Spacer()
                                    StatusPill(text: expired(item) ? "已过期" : "有效",
                                               color: expired(item) ? Theme.ink3 : Theme.wechat)
                                }
                                HStack(spacing: 6) {
                                    Text(account(item))
                                        .font(.system(size: 11))
                                        .foregroundStyle(Theme.ink2)
                                    Spacer()
                                    Text(expiry(item))
                                        .font(.system(size: 10).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                }
                                HStack(spacing: Theme.s2) {
                                    Button("立即续传") { resume(item) }
                                        .buttonStyle(GhostButtonStyle())
                                        .disabled(expired(item))
                                    Button("删除") { forget(item) }
                                        .buttonStyle(SecondaryButtonStyle())
                                }
                            }
                            InkDivider()
                        }
                    }
                }

                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s2)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("会话续传")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private func account(_ item: JSONValue) -> String {
        let nick = item["nickname"]?.stringValue ?? item["nickName"]?.stringValue ?? ""
        let wxid = item["wxid"]?.stringValue ?? ""
        if !nick.isEmpty && !wxid.isEmpty { return nick + " · " + wxid }
        return nick.isEmpty ? (wxid.isEmpty ? "未知账号" : wxid) : nick
    }

    private func expiry(_ item: JSONValue) -> String {
        if let ts = item["expiresAt"]?.doubleValue, ts > 0 {
            let formatter = DateFormatter()
            formatter.dateFormat = "MM-dd HH:mm"
            return "到期 " + formatter.string(from: Date(timeIntervalSince1970: ts))
        }
        return item["expiresAt"]?.stringValue ?? ""
    }

    private func expired(_ item: JSONValue) -> Bool {
        if let value = item["expired"]?.boolValue { return value }
        return false
    }

    @MainActor
    private func load() async {
        loading = true
        do {
            let data = try await APIClient.shared.call(
                path: "/api/Login/Resume/List", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            snapshots = data["devices"]?.arrayValue
                ?? data["snapshots"]?.arrayValue
                ?? data.arrayValue
                ?? []
            if let current = data["ttl"]?.stringValue, !current.isEmpty { ttl = current }
            error = nil
        } catch {
            if !isCancelled(error) { self.error = error.localizedDescription }
        }
        loading = false
    }

    private func saveTTL() {
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Resume/TTL", body: ["ttl": ttl],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("有效期已保存：\(ttl)")
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func resumeAll() {
        Task { @MainActor in
            var ok = 0
            for item in snapshots where !expired(item) {
                if let id = item["deviceId"]?.stringValue,
                   (try? await APIClient.shared.call(
                       path: "/api/Login/Resume/Start", body: ["deviceId": id],
                       base: settings.baseURLString, token: settings.apiToken)) != nil {
                    ok += 1
                }
            }
            ToastCenter.shared.show(ok > 0 ? "已发起 \(ok) 个续传" : "没有可续传的快照")
            await load()
        }
    }

    private func resume(_ item: JSONValue) {
        guard let id = item["deviceId"]?.stringValue else { return }
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Resume/Start", body: ["deviceId": id],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("已发起续传")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func forget(_ item: JSONValue) {
        guard let id = item["deviceId"]?.stringValue else { return }
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Resume/Forget", body: ["deviceId": id],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("快照已删除")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }
}
