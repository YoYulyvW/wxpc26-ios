import Foundation
import SwiftUI
import UIKit

struct PendingUpdate: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let filename: String
    let size: Int64
}

/// 接收系统分享 / 用 wxpc26 打开的更新包：复制到应用自己的目录，交给确认弹窗上传。
@MainActor
final class IncomingUpdateCenter: ObservableObject {
    static let shared = IncomingUpdateCenter()
    static let appGroup = "group.com.wxpc.console"

    @Published var pending: PendingUpdate?

    private init() {}

    private var appGroupInbox: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup)?
            .appendingPathComponent("Inbox", isDirectory: true)
    }

    private var stagingDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("PendingUpdate", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 打开分享扩展放进 App Group 的包，或系统「用 wxpc26 打开」时传入的 URL。
    func handle(url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        stage(from: url)
    }

    /// 回到前台时检查 App Group 收件箱（分享扩展可能先放了文件再唤起 App）。
    func checkPending() {
        guard pending == nil else { return }
        if let inbox = appGroupInbox,
           let items = try? FileManager.default.contentsOfDirectory(at: inbox,
                                                                    includingPropertiesForKeys: [.contentModificationDateKey],
                                                                    options: [.skipsHiddenFiles]),
           let newest = items
            .filter({ isUpdatePackage($0) })
            .sorted(by: { modDate($0) > modDate($1) })
            .first {
            stage(from: newest)
            return
        }
        // 系统「用 wxpc26 打开」会把文件复制到 Documents/Inbox
        if let docs = try? FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                                    appropriateFor: nil, create: false) {
            let inbox = docs.appendingPathComponent("Inbox", isDirectory: true)
            if let items = try? FileManager.default.contentsOfDirectory(at: inbox,
                                                                         includingPropertiesForKeys: nil,
                                                                         options: [.skipsHiddenFiles]),
               let newest = items.filter({ isUpdatePackage($0) })
                .sorted(by: { modDate($0) > modDate($1) })
                .first {
                stage(from: newest)
            }
        }
    }

    private func modDate(_ url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
    }

    private func isUpdatePackage(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        return name.hasSuffix(".tar.gz") || name.hasSuffix(".tgz") || name.hasSuffix(".gz") || name.hasSuffix(".tar")
    }

    private func stage(from source: URL) {
        let name = source.lastPathComponent
        guard isUpdatePackage(source) else { return }
        let dest = stagingDir.appendingPathComponent(name)
        do {
            if FileManager.default.fileExists(atPath: dest.path) {
                try FileManager.default.removeItem(at: dest)
            }
            try FileManager.default.copyItem(at: source, to: dest)
            // 从 App Group 收件箱移走后清理原文件
            if source.path.contains("/Inbox/") {
                try? FileManager.default.removeItem(at: source)
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? NSNumber)?.int64Value ?? 0
            pending = PendingUpdate(url: dest, filename: name, size: size)
        } catch {
            ToastCenter.shared.show("读取更新包失败：" + error.localizedDescription, error: true)
        }
    }

    func finish(_ item: PendingUpdate) {
        try? FileManager.default.removeItem(at: item.url)
        if pending?.id == item.id { pending = nil }
    }
}

/// 确认弹窗：展示收到的包名和大小，确认后上传到更新器并重启网关。
struct IncomingUpdateSheet: View {
    @EnvironmentObject private var settings: AppSettings
    let item: PendingUpdate
    var onClose: () -> Void

    @State private var busy = false
    @State private var result: JSONValue?
    @State private var error: String?

    private var sizeText: String {
        let mb = Double(item.size) / 1024 / 1024
        return mb >= 1 ? String(format: "%.1f MB", mb) : "\(max(1, item.size / 1024)) KB"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("收到网关更新包")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        KeyValueRow(key: "文件", value: item.filename)
                        KeyValueRow(key: "大小", value: sizeText)
                        KeyValueRow(key: "更新器", value: settings.updaterURLString)
                        Text("确认后会把它上传到更新器：服务端备份当前版本、替换、重启并做健康检查，失败自动回滚。conf/ 和 data/ 不动。")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.ink3)
                    }
                }

                if let result = result {
                    Card {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("已更新")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Theme.wechat)
                            KeyValueRow(key: "sha256", value: String((result["sha256"]?.stringValue ?? "").prefix(16)))
                            KeyValueRow(key: "状态", value: result["state"]?.stringValue ?? "active")
                        }
                    }
                }
                if let error = error { ErrorBanner(message: error) }

                Button {
                    upload()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(Theme.primaryText) }
                        Text(busy ? "上传并重启中…" : "确认更新网关")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy || result != nil)

                Button(result == nil ? "取消" : "完成") {
                    IncomingUpdateCenter.shared.finish(item)
                    onClose()
                }
                .buttonStyle(GhostButtonStyle())
                .disabled(busy)
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s4)
            .padding(.bottom, 40)
        }
        .background(PaperBackground())
    }

    private func upload() {
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                let data = try Data(contentsOf: item.url)
                if data.count > 128 * 1024 * 1024 {
                    throw APIError(message: "包超过 128MB")
                }
                result = try await UpdaterClient.call("/update", method: "POST",
                                                      base: settings.updaterURLString,
                                                      token: settings.updaterToken,
                                                      body: data,
                                                      contentType: "application/gzip",
                                                      filename: item.filename)
                ToastCenter.shared.show("网关程序已更新")
                Haptic.success()
            } catch {
                self.error = error.localizedDescription
                Haptic.warning()
            }
        }
    }
}
