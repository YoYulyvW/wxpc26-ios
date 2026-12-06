import SwiftUI
import UIKit

/// Native backdrop sampling, clipped by the tab capsule (never a full-width layer).
struct GlassBackdrop: UIViewRepresentable {
    let dark: Bool
    /// 0...1，映射到系统材质档位；系统不开放任意模糊半径。
    var blur: Double = 0.35

    func makeUIView(context: Context) -> UIVisualEffectView {
        let view = UIVisualEffectView(effect: effect)
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIVisualEffectView, context: Context) {
        view.effect = effect
    }

    private var effect: UIBlurEffect {
        UIBlurEffect(style: style)
    }

    private var style: UIBlurEffect.Style {
        switch blur {
        case ..<0.2: return dark ? .systemUltraThinMaterialDark : .systemUltraThinMaterialLight
        case ..<0.45: return dark ? .systemThinMaterialDark : .systemThinMaterialLight
        case ..<0.7: return dark ? .systemMaterialDark : .systemMaterialLight
        default: return dark ? .systemThickMaterialDark : .systemThickMaterialLight
        }
    }
}
