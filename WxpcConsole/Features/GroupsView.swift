import SwiftUI

struct GroupsView: View {
    @EnvironmentObject private var settings: AppSettings

    @State private var qid = ""
    @State private var content = ""
    @State private var result: JSONValue?
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.s4) {
                Card {
                    VStack(alignment: .leading, spacing: Theme.s3) {
                        Text("群")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Theme.ink2)
                        InkField(title: "群 id（xxx@chatroom）", text: $qid, placeholder: "12345678@chatroom")
                        InkField(title: "内容（群名 / 公告）", text: $content, placeholder: "")
                        HStack(spacing: Theme.s3) {
                            Button("查群信息") { call("/api/Group/GetInfoDetail", body: ["qid": qid]) }
                                .buttonStyle(GhostButtonStyle())
                            Button("改群名") { call("/api/Group/SetName", body: ["qid": qid, "content": content]) }
                                .buttonStyle(GhostButtonStyle())
                        }
                        Button("改群公告") { call("/api/Group/SetAnnouncement", body: ["qid": qid, "content": content]) }
                            .buttonStyle(GhostButtonStyle())
                        if busy { ProgressView() }
                    }
                }

                if let error = error { ErrorBanner(message: error) }
                if let result = result {
                    Card { JSONTextView(value: result) }
                }
            }
            .padding(.horizontal, Theme.s4)
            .padding(.bottom, Theme.s5)
        }
        .background(PaperBackground())
        .navigationTitle("群操作")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func call(_ path: String, body: [String: Any]) {
        busy = true
        error = nil
        Task { @MainActor in
            defer { busy = false }
            do {
                result = try await APIClient.shared.call(
                    path: path, body: body,
                    base: settings.baseURLString, token: settings.apiToken)
                Haptic.tap()
            } catch {
                self.error = error.localizedDescription
            }
        }
    }
}
