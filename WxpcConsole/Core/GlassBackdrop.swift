import SwiftUI
import UIKit

/// Native backdrop sampling, clipped by the tab capsule (never a full-width layer).
struct GlassBackdrop: UIViewRepresentable {
    let dark: Bool

    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: effect)
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIVisualEffectView, context: Context) {
        view.effect = effect
    }

    private var effect: UIBlurEffect {
        UIBlurEffect(style: dark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight)
    }
}
