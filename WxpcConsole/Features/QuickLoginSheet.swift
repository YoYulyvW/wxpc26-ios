import SwiftUI
import UIKit

struct QuickLoginTarget: Identifiable {
    let id = UUID()
    let deviceId: String
    let title: String
}

/// 首页离线账号直接弹出的扫码面板：自动用原设备号出码，轮询到 ready 自动关闭并刷新首页。
struct QuickLoginSheet: View {
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    let target: QuickLoginTarget
    var onSuccess: () -> Void

    @State private var qr: QRLogin?
    @State private var state = ""
    @State private var error: String?
    @State private var busy = false
    @State private var pollTask: Task<Void, Never>?
    @State private var showShare = false
    @State private var succeeded = false

    private var statusText: String {
        if succeeded { return "登录成功" }
        if busy && qr == nil { return "出码中" }
        return SessionState.label(state.isEmpty ? (qr?.state ?? "") : state)
    }

    private var statusColor: Color {
        switch state {
        case "ready": return Theme.wechat
        case "failed", "timeout", "abort": return Theme.signal
        case "scanned", "confirmed", "authenticated": return Theme.jade
        default: return Theme.ink2
        }
    }

    private var hintText: String {
        switch state {
        case "scanned": return "已扫码，请在手机上确认登录"
        case "confirmed", "authenticated": return "已确认，正在登录…"
        case "ready": return "登录成功，正在刷新…"
        case "failed", "timeout", "abort": return "二维码已失效，点下方重新获取"
        default: return "请用微信扫一扫登录「" + target.title + "」"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                HStack {
                    Text("扫码登录")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.ink)
                    Spacer()
                    StatusPill(text: statusText, color: statusColor)
                }
                Text(target.title + " · " + target.deviceId)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(Theme.ink3)
                    .lineLimit(1)

                Card {
                    VStack(spacing: Theme.s3) {
                        if let image = qr?.image {
                            Image(uiImage: image)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 232, height: 232)
                                .padding(10)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                            Text(hintText)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(state == "ready" ? Theme.wechat : Theme.ink2)
                                .multilineTextAlignment(.center)

                            HStack(spacing: Theme.s2) {
                                Button {
                                    UIPasteboard.general.image = image
                                    Haptic.tap()
                                    ToastCenter.shared.show("二维码已复制")
                                } label: {
                                    Label("复制", systemImage: "doc.on.doc")
                                }
                                .buttonStyle(GhostButtonStyle())

                                Button {
                                    UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
                                    Haptic.success()
                                    ToastCenter.shared.show("已保存到相册")
                                } label: {
                                    Label("保存", systemImage: "square.and.arrow.down")
                                }
                                .buttonStyle(GhostButtonStyle())

                                Button {
                                    showShare = true
                                } label: {
                                    Label("分享", systemImage: "square.and.arrow.up")
                                }
                                .buttonStyle(GhostButtonStyle())
                            }
                        } else if busy {
                            ProgressView("正在生成二维码…")
                                .frame(maxWidth: .infinity)
                                .frame(height: 232)
                        } else {
                            VStack(spacing: Theme.s3) {
                                Image(systemName: "qrcode")
                                    .font(.system(size: 34, weight: .light))
                                    .foregroundStyle(Theme.ink3)
                                Text(error ?? "没有拿到二维码")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Theme.signal)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 232)
                        }
                    }
                }

                if let error = error, qr != nil { ErrorBanner(message: error) }

                Button {
                    requestQR()
                } label: {
                    HStack(spacing: 8) {
                        if busy { ProgressView().tint(Theme.primaryText) }
                        Text(busy ? "请求中…" : "重新获取二维码")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(busy)

                Button("关闭") {
                    closeSheet()
                }
                .buttonStyle(GhostButtonStyle())
            }
            .padding(.horizontal, Theme.s4)
            .padding(.top, Theme.s4)
            .padding(.bottom, 40)
        }
        .background(PaperBackground())
        .task { requestQR() }
        .onDisappear { cleanupPending() }
        .sheet(isPresented: $showShare) {
            if let image = qr?.image {
                ActivityView(items: [image])
            }
        }
    }

    /// 关闭前先停掉服务端的等待会话，再 dismiss，保证首页刷新时看到的是离线设备而不是等待会话。
    private func closeSheet() {
        pollTask?.cancel()
        guard !succeeded, let uuid = qr?.uuid, !uuid.isEmpty else {
            dismiss()
            return
        }
        let base = settings.baseURLString
        let token = settings.apiToken
        let deviceId = target.deviceId
        Task { @MainActor in
            _ = try? await APIClient.shared.call(
                path: "/api/Login/LogOut",
                body: ["uuid": uuid, "deviceId": deviceId],
                base: base, token: token)
            dismiss()
        }
    }

    /// 关闭面板时如果还没登录成功，把服务端留下的等待会话停掉，避免下次出码报“已有会话”。
    private func cleanupPending() {
        pollTask?.cancel()
        guard !succeeded, let uuid = qr?.uuid, !uuid.isEmpty else { return }
        let base = settings.baseURLString
        let token = settings.apiToken
        let deviceId = target.deviceId
        Task {
            _ = try? await APIClient.shared.call(
                path: "/api/Login/LogOut",
                body: ["uuid": uuid, "deviceId": deviceId],
                base: base, token: token)
        }
    }

    private func requestQR(retried: Bool = false) {
        guard !busy else { return }
        busy = true
        error = nil
        succeeded = false
        Task { @MainActor in
            defer { busy = false }
            do {
                let data = try await APIClient.shared.call(
                    path: "/api/Login/LoginGetQR",
                    body: ["deviceId": target.deviceId],
                    base: settings.baseURLString, token: settings.apiToken)
                guard let result = QRLogin(data: data) else {
                    throw APIError(message: "服务端没有返回 uuid")
                }
                qr = result
                state = result.state
                if result.image != nil {
                    startPolling(uuid: result.uuid)
                } else if let message = result.error {
                    error = "出码失败：" + message
                } else {
                    error = "服务端没有返回二维码图片"
                }
            } catch {
                let message = error.localizedDescription
                if !retried {
                    // 之前关面板留下的等待会话会让出码报“已有会话”，先清掉再试一次
                    if message.contains("已有会话") {
                        _ = try? await APIClient.shared.call(
                            path: "/api/Login/LogOut",
                            body: ["deviceId": target.deviceId],
                            base: settings.baseURLString, token: settings.apiToken)
                        self.error = nil
                        busy = false
                        requestQR(retried: true)
                        return
                    }
                    // 微信侧偶发限流/抖动，隔 2 秒自动重试一次
                    self.error = message
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    busy = false
                    requestQR(retried: true)
                    return
                }
                self.error = message
            }
        }
    }

    private func startPolling(uuid: String) {
        pollTask?.cancel()
        pollTask = Task { @MainActor in
            for _ in 0..<150 {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                if Task.isCancelled { return }
                guard let data = try? await APIClient.shared.call(
                    path: "/api/Login/LoginCheckQR", body: ["uuid": uuid],
                    base: settings.baseURLString, token: settings.apiToken),
                      let newState = data["state"]?.stringValue else { continue }
                state = newState
                if newState == "ready" {
                    succeeded = true
                    Haptic.success()
                    ToastCenter.shared.show("登录成功")
                    onSuccess()
                    try? await Task.sleep(nanoseconds: 900_000_000)
                    if !Task.isCancelled { dismiss() }
                    return
                }
                if ["failed", "timeout", "abort"].contains(newState) {
                    return
                }
            }
            state = "timeout"
        }
    }
}

/// 系统分享面板（分享二维码图片）。
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
