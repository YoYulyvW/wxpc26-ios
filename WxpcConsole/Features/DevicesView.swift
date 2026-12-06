import SwiftUI

/// 设备管理：工作台里的「最近使用的设备」——改备注、忘记设备。
struct DevicesView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var devices: [JSONValue] = []
    @State private var loading = false
    @State private var error: String?
    @State private var editing: JSONValue?
    @State private var remarkText = ""
    @State private var pendingForget: JSONValue?

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.s3) {
                if loading && devices.isEmpty { EmptyHint(text: "读取设备…") }
                if devices.isEmpty && !loading { EmptyHint(text: "还没有登录过的设备") }

                ForEach(Array(devices.enumerated()), id: \.offset) { _, device in
                    Card {
                        VStack(alignment: .leading, spacing: Theme.s3) {
                            HStack(spacing: Theme.s3) {
                                AvatarView(urlString: device["avatarUrl"]?.stringValue,
                                           name: nickname(device), size: 44)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(nickname(device))
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(Theme.ink)
                                    Text(deviceId(device))
                                        .font(.system(size: 11).monospacedDigit())
                                        .foregroundStyle(Theme.ink3)
                                }
                                Spacer()
                            }
                            if !remark(device).isEmpty {
                                Text("备注：" + remark(device))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.ink2)
                            }
                            HStack(spacing: Theme.s2) {
                                Button("改备注") {
                                    editing = device
                                    remarkText = remark(device)
                                }
                                .buttonStyle(GhostButtonStyle())
                                Button("忘记设备") { pendingForget = device }
                                    .buttonStyle(SecondaryButtonStyle())
                            }
                        }
                    }
                }
                if let error = error { ErrorBanner(message: error) }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("设备管理")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .alert("修改备注", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("备注", text: $remarkText)
            Button("保存") { saveRemark() }
            Button("取消", role: .cancel) { editing = nil }
        }
        .alert("忘记这台设备？", isPresented: Binding(get: { pendingForget != nil }, set: { if !$0 { pendingForget = nil } })) {
            Button("忘记", role: .destructive) { forget() }
            Button("取消", role: .cancel) { pendingForget = nil }
        } message: {
            Text("只是从最近设备列表里删掉，不会退出已登录的会话。")
        }
    }

    private func nickname(_ device: JSONValue) -> String {
        device["nickName"]?.stringValue ?? device["nickname"]?.stringValue ?? device["wxid"]?.stringValue ?? "未知账号"
    }

    private func deviceId(_ device: JSONValue) -> String {
        device["deviceId"]?.stringValue ?? "—"
    }

    private func remark(_ device: JSONValue) -> String {
        device["remark"]?.stringValue ?? ""
    }

    @MainActor
    private func load() async {
        loading = true
        do {
            let data = try await APIClient.shared.call(
                path: "/api/Login/Devices", method: "GET",
                base: settings.baseURLString, token: settings.apiToken)
            if let list = data.arrayValue {
                devices = list
            } else if let list = data["list"]?.arrayValue ?? data["devices"]?.arrayValue {
                devices = list
            } else {
                devices = []
            }
            error = nil
        } catch {
            if !isCancelled(error) { self.error = error.localizedDescription }
        }
        loading = false
    }

    private func saveRemark() {
        guard let device = editing else { return }
        let id = deviceId(device)
        let text = remarkText
        editing = nil
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Devices", body: ["deviceId": id, "remark": text],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("备注已保存")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }

    private func forget() {
        guard let device = pendingForget else { return }
        let id = deviceId(device)
        pendingForget = nil
        Task { @MainActor in
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Login/Devices/Forget", body: ["deviceId": id],
                    base: settings.baseURLString, token: settings.apiToken)
                ToastCenter.shared.show("已从设备列表移除")
                await load()
            } catch {
                ToastCenter.shared.show(error.localizedDescription, error: true)
            }
        }
    }
}
