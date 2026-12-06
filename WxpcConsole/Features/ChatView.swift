import SwiftUI
import PhotosUI

struct ChatView: View {
    let session: Session

    @EnvironmentObject private var settings: AppSettings

    @State private var toWxid = ""
    @State private var content = ""
    @State private var sending = false
    @State private var result: String?
    @State private var error: String?
    @State private var pickerItem: PhotosPickerItem?
    @State private var imageBase64: String?
    @State private var imagePreview: UIImage?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("发送文本")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        InkField(title: "接收方 wxid", text: $toWxid, placeholder: "filehelper 可自测")
                        VStack(alignment: .leading, spacing: 6) {
                            Text("内容")
                                .font(Theme.label())
                                .foregroundStyle(Theme.ink3)
                            TextEditor(text: $content)
                                .font(.system(size: 15))
                                .scrollContentBackground(.hidden)
                                .padding(8)
                                .frame(height: 110)
                                .background(Theme.surfaceSunken)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                        .stroke(Theme.ruleSoft, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        }
                        Button {
                            sendText()
                        } label: {
                            HStack(spacing: 8) {
                                if sending { ProgressView().tint(Theme.primaryText) }
                                Text(sending ? "发送中…" : "发送")
                            }
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .disabled(sending || toWxid.isEmpty || content.isEmpty)
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("发送图片")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Text("选择图片")
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(Theme.surfaceSunken)
                                .overlay(
                                    RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                                        .stroke(Theme.ruleSoft, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                                .foregroundStyle(Theme.ink)
                        }
                        if let image = imagePreview {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFit()
                                .frame(maxHeight: 180)
                                .clipShape(RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
                        }
                        if imageBase64 != nil {
                            Button("发送这张图片") { sendImage() }
                                .buttonStyle(GhostButtonStyle())
                        }
                    }
                }

                if let result = result {
                    Text(result)
                        .font(Theme.label())
                        .foregroundStyle(Theme.jade)
                }
                if let error = error { ErrorBanner(message: error) }

                Card {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("会话")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        KeyValueRow(key: "发送账号", value: session.wxid.isEmpty ? session.deviceId : session.wxid)
                        KeyValueRow(key: "状态", value: SessionState.label(session.state))
                    }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("发消息")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: pickerItem) { item in
            guard let item = item else { return }
            Task { @MainActor in
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { return }
                let scaled = image.scaled(maxSide: 1280)
                imagePreview = scaled
                imageBase64 = scaled.jpegData(compressionQuality: 0.72)?.base64EncodedString()
            }
        }
    }

    private func sendText() {
        sending = true
        error = nil
        Task { @MainActor in
            defer { sending = false }
            do {
                let data = try await APIClient.shared.call(
                    path: "/api/Msg/SendTxt",
                    body: ["wxid": session.wxid, "toWxid": toWxid, "content": content],
                    base: settings.baseURLString, token: settings.apiToken)
                result = "已发送（msgId " + (data["msgId"]?.stringValue ?? data["newMsgId"]?.stringValue ?? "—") + "）"
                content = ""
                ToastCenter.shared.show("消息已发送")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    private func sendImage() {
        guard let base64 = imageBase64 else { return }
        sending = true
        Task { @MainActor in
            defer { sending = false }
            do {
                _ = try await APIClient.shared.call(
                    path: "/api/Msg/SendImg",
                    body: ["wxid": session.wxid, "toWxid": toWxid, "base64": base64],
                    base: settings.baseURLString, token: settings.apiToken)
                result = "图片已发送"
                imagePreview = nil
                imageBase64 = nil
                ToastCenter.shared.show("图片已发送")
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}

extension UIImage {
    func scaled(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let ratio = maxSide / longest
        let target = CGSize(width: size.width * ratio, height: size.height * ratio)
        let renderer = UIGraphicsImageRenderer(size: target)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
    }
}
