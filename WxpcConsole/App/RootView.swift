import SwiftUI

struct RootView: View {
    @EnvironmentObject private var updater: AppUpdateManager
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: Tab = .dashboard
    @State private var mounted: Set<Tab> = [.dashboard]

    enum Tab: Int, CaseIterable, Hashable {
        case dashboard, login, sessions, contacts, settings

        var title: String {
            switch self {
            case .dashboard: return "控制台"
            case .login: return "登录"
            case .sessions: return "会话"
            case .contacts: return "通讯录"
            case .settings: return "设置"
            }
        }

        var icon: String {
            switch self {
            case .dashboard: return "rectangle.3.group"
            case .login: return "qrcode"
            case .sessions: return "bubble.left.and.bubble.right"
            case .contacts: return "person.2"
            case .settings: return "gearshape"
            }
        }
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            pages
            InkTabBar(
                index: Binding(
                    get: { tab.rawValue },
                    set: { tab = Tab(rawValue: $0) ?? .dashboard }
                ),
                titles: Tab.allCases.map { $0.title },
                icons: Tab.allCases.map { $0.icon }
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 1)
        }
        .background(PaperBackground())
        .onAppear {
            Task { await updater.checkSilently() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await updater.checkSilently() }
            }
        }
    }

    /// 页面首次进入才挂载，之后常驻：切 tab 不丢输入与滚动位置。
    private var pages: some View {
        ZStack {
            if mounted.contains(.dashboard) { page(DashboardView(), .dashboard) }
            if mounted.contains(.login) { page(LoginView(), .login) }
            if mounted.contains(.sessions) { page(SessionsView(), .sessions) }
            if mounted.contains(.contacts) { page(ContactsView(), .contacts) }
            if mounted.contains(.settings) { page(SettingsView(), .settings) }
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
