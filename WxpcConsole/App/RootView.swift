import SwiftUI

struct RootView: View {
    @EnvironmentObject private var updater: AppUpdateManager
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var toast = ToastCenter.shared

    @State private var tab: Tab = .wechat
    @State private var mounted: Set<Tab> = [.wechat]

    /// 四个页签按「账号 / 联系人 / 工具 / 设置」分区，去掉重复入口。
    enum Tab: Int, CaseIterable, Hashable {
        case wechat, contacts, tools, profile

        var title: String {
            switch self {
            case .wechat: return "微信"
            case .contacts: return "通讯录"
            case .tools: return "工具"
            case .profile: return "我"
            }
        }

        var icon: String {
            switch self {
            case .wechat: return "bubble.left.and.bubble.right.fill"
            case .contacts: return "person.2.fill"
            case .tools: return "square.grid.2x2.fill"
            case .profile: return "person.crop.circle.fill"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            pages.padding(.bottom, 76)
            InkTabBar(
                index: Binding(
                    get: { tab.rawValue },
                    set: { tab = Tab(rawValue: $0) ?? .wechat }
                ),
                titles: Tab.allCases.map { $0.title },
                icons: Tab.allCases.map { $0.icon }
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 1)
        }
        .background(PaperBackground())
        .overlay(alignment: .top) {
            if let message = toast.message {
                ToastView(text: message, isError: toast.isError)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: toast.message)
        .onAppear { Task { await updater.checkSilently() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await updater.checkSilently() } }
        }
    }

    private var pages: some View {
        ZStack {
            if mounted.contains(.wechat) { page(WeChatHomeView(), .wechat) }
            if mounted.contains(.contacts) { page(ContactsView(), .contacts) }
            if mounted.contains(.tools) { page(ToolsView(), .tools) }
            if mounted.contains(.profile) { page(ProfileView(), .profile) }
        }
        .onChange(of: tab) { value in
            mounted.insert(value)
        }
    }

    @ViewBuilder
    private func page<V: View>(_ content: V, _ tag: Tab) -> some View {
        NavigationStack {
            content
        }
        .opacity(tab == tag ? 1 : 0)
        .allowsHitTesting(tab == tag)
        .accessibilityHidden(tab != tag)
    }
}
