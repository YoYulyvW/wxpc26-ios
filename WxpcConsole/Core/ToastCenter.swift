import SwiftUI

/// 全局轻提示：每个动作都要有回声，避免“点了没反应”。
@MainActor
final class ToastCenter: ObservableObject {
    static let shared = ToastCenter()

    @Published var message: String?
    @Published var isError = false

    private var dismissTask: Task<Void, Never>?

    private init() {}

    func show(_ text: String, error: Bool = false) {
        message = text
        isError = error
        Haptic.tap()
        dismissTask?.cancel()
        dismissTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if !Task.isCancelled { message = nil }
        }
    }
}

struct ToastView: View {
    let text: String
    let isError: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                .font(.system(size: 13, weight: .semibold))
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(2)
        }
        .foregroundStyle(isError ? Theme.signal : Theme.ink)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.regularMaterial)
        .overlay(
            Capsule().stroke(isError ? Theme.signal.opacity(0.4) : Theme.ruleSoft, lineWidth: 1)
        )
        .clipShape(Capsule())
        .shadow(color: Theme.ink.opacity(0.08), radius: 10, x: 0, y: 4)
        .padding(.top, 8)
    }
}
