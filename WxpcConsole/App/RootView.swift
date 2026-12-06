import SwiftUI

struct RootView: View {
    @EnvironmentObject private var updater: AppUpdateManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: Tab = .wechat
    @State private var mounted: Set<Tab> = [.wechat]

    enum Tab: Int, CaseIterable, Hashable {
        case wechat, contacts, groups, tools, profile

        var title: String {
            switch self {
            case .wechat: return "微信"
            case .contacts: return "通讯录"
            case .groups: return "群聊"
            case .tools: return "工具"
            case .profile: return "我"
            }
        }

        var icon: String {
            switch self {
            case .wechat: return "bubble.left.and.bubble.right.fill"
            case .contacts: return "person.2.fill"
            case .groups: return "person.3.fill"
            case .tools: return "square.grid.2x2.fill"
            case .profile: return "person.crop.circle.fill"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            pages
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
        .onAppear { Task { await updater.checkSilently() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await updater.checkSilently() } }
        }
    }

    private var pages: some View {
        ZStack {
            if mounted.contains(.wechat) { page(WeChatHomeView(), .wechat) }
            if mounted.contains(.contacts) { page(ContactsView(), .contacts) }
            if mounted.contains(.groups) { page(GroupsView(), .groups) }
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear.frame(height: 76)
        }
        .opacity(tab == tag ? 1 : 0)
        .allowsHitTesting(tab == tag)
        .accessibilityHidden(tab != tag)
    }
}
