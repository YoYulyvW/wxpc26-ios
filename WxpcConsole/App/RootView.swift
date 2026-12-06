import SwiftUI

struct RootView: View {
    @EnvironmentObject private var updater: AppUpdateManager
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var toast = ToastCenter.shared

    @State private var tab: Tab = .accounts
    @State private var mounted: Set<Tab> = [.accounts]

    /// 四个页签按「账号 / 联系人 / 工具 / 设置」分区，去掉重复入口。
    enum Tab: Int, CaseIterable, Hashable {
        case accounts, gateway, settings

        var title: String {
            switch self {
            case .accounts: return "账号"
            case .gateway: return "网关"
            case .settings: return "设置"
            }
        }

        var icon: String {
            switch self {
            case .accounts: return "person.text.rectangle.fill"
            case .gateway: return "server.rack"
            case .settings: return "gearshape.fill"
            }
        }
    }

    var body: some View {
        pages
            // Overlap the transparent bar with scrolling content, without a full-width backing.
            .safeAreaInset(edge: .bottom, spacing: -72) {
                InkTabBar(
                    index: Binding(
                        get: { tab.rawValue },
                        set: { tab = Tab(rawValue: $0) ?? .accounts }
                    ),
                    titles: Tab.allCases.map { $0.title },
                    icons: Tab.allCases.map { $0.icon },
                    glassOpacity: settings.tabTransparency,
                    glassBlur: settings.tabBlur
                )
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .background(Color.clear)
            }
        .background(PaperBackground())
        .overlay(alignment: .top) {
            if let message = toast.message {
                ToastView(text: message, isError: toast.isError)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1000)
            }
        }
        .zIndex(1)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: toast.message)
        .onAppear { Task { await updater.checkSilently() } }
        .onChange(of: scenePhase) { phase in
            if phase == .active { Task { await updater.checkSilently() } }
        }
    }

    private var pages: some View {
        ZStack {
            if mounted.contains(.accounts) { page(WeChatHomeView(), .accounts) }
            if mounted.contains(.gateway) { page(GatewayView(), .gateway) }
            if mounted.contains(.settings) { page(ProfileView(), .settings) }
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