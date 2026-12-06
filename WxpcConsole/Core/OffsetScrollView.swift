import SwiftUI
import UIKit

/// 直接监听 UIScrollView.contentOffset 的滚动容器。
/// SwiftUI 的 GeometryReader/PreferenceKey 在 ScrollView 滚动时不一定重算，
/// 这里用 UIScrollView 代理拿真实偏移，保证堆叠计算一定拿到滚动量。
struct OffsetScrollView<Content: View>: UIViewRepresentable {
    @Binding var offset: CGFloat
    var showsIndicators: Bool = false
    @ViewBuilder var content: Content

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = UIScrollView()
        scroll.delegate = context.coordinator
        scroll.showsVerticalScrollIndicator = showsIndicators
        scroll.alwaysBounceVertical = true
        scroll.backgroundColor = .clear

        let host = UIHostingController(rootView: content)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        scroll.addSubview(host.view)

        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            host.view.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])

        context.coordinator.host = host
        return scroll
    }

    func updateUIView(_ uiView: UIScrollView, context: Context) {
        context.coordinator.host?.rootView = content
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(offset: $offset)
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var offset: Binding<CGFloat>
        var host: UIHostingController<Content>?

        init(offset: Binding<CGFloat>) {
            self.offset = offset
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            let value = scrollView.contentOffset.y
            if abs(offset.wrappedValue - value) > 0.5 {
                offset.wrappedValue = value
            }
        }
    }
}
