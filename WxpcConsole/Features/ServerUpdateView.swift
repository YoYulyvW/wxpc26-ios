import SwiftUI
import UniformTypeIdentifiers

/// 网关程序（wxpc26）自身的更新：上传 tar.gz → 服务端备份、替换、重启、健康检查，失败自动回滚。
struct ServerUpdateView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var version: JSONValue?
    @State private var history: JSONValue?
    @State private var result: JSONValue?
    @State private var error: String?
    @State private var busy = false
    @State private var showPicker = false
    @State private var pickedFile: URL?
    @State private var showRollbackConfirm = false
    @State private var status: String?
    @State private var updaterExpanded = false
    @State private var updaterStatus = "未配置"
    @State private var updaterStatusColor: Color = Theme.ink3

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                versionCard
                connectionCard
                uploadCard
                historyCard
                if let error = error { ErrorBanner(message: error) }
                if let result = result { Card { JSONTextView(value: result) } }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, 96)
        }
        .background(PaperBackground())
        .navigationTitle("网关程序更新")
        .navigationBarTitleDisplayMode(.inline)
        .task { await refresh() }
        .fileImporter(isPresented: $showPicker,
                      allowedContentTypes: [UTType.gzip, UTType.archive, UTType.data],
                      allowsMultipleSelection: false) { outcome in
            if case let .success(urls) = outcome, let url = urls.first {
                pickedFile = url
                status = "已选择 " + url.lastPathComponent
            }
        }
        .alert("回滚到上一个版本？", isPresented: $showRollbackConfirm) {
            Button("回滚", role: .destructive) { rollback() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("会用 previous.bin 覆盖当前二进制并重启，健康检查不通过会再次回滚。")
        }
    }

    private var versionCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                HStack {
                    Text("当前程序")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.ink2)
                    Spacer()
                    StatusPill(text: version == nil ? "未连接" : (version?["healthy"]?.boolValue == true ? "运行中" : "异常"),
                               color: version?["healthy"]?.boolValue == true ? Theme.wechat : Theme.ink3)
                }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(version?["version"]?.stringValue ?? "—")
                        .font(Theme.number(30))
                        .foregroundStyle(Theme.ink)
                    Text((version?["buildTime"]?.stringValue ?? ""))
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(Theme.ink3)
                }
                if let sha = version?["sha256"]?.stringValue {
                    KeyValueRow(key: "sha256", value: String(sha.prefix(16)))
                }
                if let service = version?["service"]?.stringValue {
                    KeyValueRow(key: "服务状态", value: service)
                }
                Button("刷新状态") {
                    Task {
                        await refresh()
                        ToastCenter.shared.show("状态已刷新")
                    }
                }
                    .buttonStyle(GhostButtonStyle())
            }
        }
    }

    private var connectionCard: some View {
        CollapsibleCard(title: "更新器",
                        statusText: updaterStatus,
                        statusColor: updaterStatusColor,
                        expanded: $updaterExpanded) {
            VStack(alignment: .leading, spacing: Theme.s3) {
                InkField(title: "地址", text: $settings.updaterURLString, placeholder: "http://192.168.1.30:9099")
                MaskedTokenField(title: "X-Update-Token", text: $settings.updaterToken, placeholder: "/etc/wxpc26-updater/token")
                Text("只有带 token 才能上传、回滚；清单与安装包是公开只读的。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)
            }
        }
    }

    private var uploadCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Text("上传新版本")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                Text("包内需含 wxpc26 可执行文件（ELF）。服务端会备份当前版本、替换、重启并做健康检查，失败自动回滚；conf/ 与 data/ 不动。")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.ink3)

                HStack(spacing: Theme.s3) {
                    Button(pickedFile == nil ? "选择 tar.gz" : "重新选择") { showPicker = true }
                        .buttonStyle(GhostButtonStyle())
                    if let file = pickedFile {
                        Text(file.lastPathComponent)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(Theme.ink3)
                            .lineLimit(1)
                    }
                }

                Button {
                    upload()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(Theme.primaryText) }
                        Text(busy ? "上传并重启中…" : "上传并更新")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || pickedFile == nil)

                if let status = status {
                    Text(status).font(Theme.label()).foregroundStyle(Theme.ink2)
                }
            }
        }
    }

    private var historyCard: some View {
        Card {
            VStack(alignment: .leading, spacing: Theme.s3) {
                Text("历史与回滚")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.ink2)
                if let releases = history?["releases"]?.arrayValue, !releases.isEmpty {
                    ForEach(Array(releases.prefix(5).enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item["release"]?.stringValue ?? "—")
                                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                                    .foregroundStyle(Theme.ink)
                                Text((item["sha256"]?.stringValue ?? "").prefix(12))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(Theme.ink3)
                            }
                            Spacer()
                            Text(item["state"]?.stringValue ?? "")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.ink3)
                        }
                        InkDivider()
                    }
                } else {
                    EmptyHint(text: "还没有发布记录")
                }
                Button("回滚到上一版") { showRollbackConfirm = true }
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(busy)
            }
        }
    }

    private func refresh() async {
        if settings.updaterURLString.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            updaterStatus = "未配置"
            updaterStatusColor = Theme.ink3
            version = nil
            history = nil
            return
        }
        do {
            version = try await UpdaterClient.call("/version",
                                                  base: settings.updaterURLString,
                                                  token: settings.updaterToken)
            history = try await UpdaterClient.call("/history",
                                                   base: settings.updaterURLString,
                                                   token: settings.updaterToken)
            error = nil
            updaterStatus = "已连接"
            updaterStatusColor = Theme.wechat
        } catch {
            version = nil
            history = nil
            self.error = error.localizedDescription
            updaterStatus = "连接失败"
            updaterStatusColor = Theme.signal
        }
    }

    private func upload() {
        guard let file = pickedFile else { return }
        busy = true
        error = nil
        let accessed = file.startAccessingSecurityScopedResource()
        Task { @MainActor in
            defer {
                busy = false
                if accessed { file.stopAccessingSecurityScopedResource() }
            }
            do {
                let data = try Data(contentsOf: file)
                if data.count > 128 * 1024 * 1024 {
                    throw APIError(message: "包超过 128MB")
                }
                result = try await UpdaterClient.call("/update", method: "POST",
                                                      base: settings.updaterURLString,
                                                      token: settings.updaterToken,
                                                      body: data,
                                                      contentType: "application/gzip",
                                                      filename: file.lastPathComponent)
                let sha = result?["sha256"]?.stringValue ?? ""
                status = "更新完成：" + String(sha.prefix(12))
                ToastCenter.shared.show("网关程序已更新")
                await refresh()
            } catch {
                self.error = error.localizedDescription
                Haptic.warning()
            }
        }
    }

    private func rollback() {
        busy = true
        Task { @MainActor in
            defer { busy = false }
            do {
                result = try await UpdaterClient.call("/rollback", method: "POST",
                                                      base: settings.updaterURLString,
                                                      token: settings.updaterToken)
                status = "已回滚"
                ToastCenter.shared.show("已回滚到上一版")
                await refresh()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
