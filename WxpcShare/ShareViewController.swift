import UIKit
import UniformTypeIdentifiers

/// 系统分享面板里的「更新到 wxpc26」：把收到的 tar.gz 放进 App Group 收件箱，
/// 然后唤起 wxpc26 主程序，由主程序弹出确认框再上传到更新器。
final class ShareViewController: UIViewController {
    private let appGroup = "group.com.wxpc.console"

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        handleInput()
    }

    private func handleInput() {
        guard let items = extensionContext?.inputItems as? [NSExtensionItem] else {
            finish()
            return
        }
        let providers = items.compactMap { $0.attachments }.flatMap { $0 }
        guard let provider = providers.first else {
            finish()
            return
        }
        let candidates = [
            UTType.gzip.identifier,
            "org.gnu.gnu-zip-tar-archive",
            UTType.archive.identifier,
            UTType.data.identifier,
            "public.data"
        ]
        let type = candidates.first { provider.hasItemConformingToTypeIdentifier($0) } ?? UTType.data.identifier
        provider.loadFileRepresentation(forTypeIdentifier: type) { [weak self] url, _ in
            guard let self = self else { return }
            guard let url = url else {
                DispatchQueue.main.async { self.finish() }
                return
            }
            let name = url.lastPathComponent
            let fm = FileManager.default
            guard let container = fm.containerURL(forSecurityApplicationGroupIdentifier: self.appGroup) else {
                DispatchQueue.main.async { self.showFailure("没有 App Group 权限，无法转交更新包") }
                return
            }
            let inbox = container.appendingPathComponent("Inbox", isDirectory: true)
            try? fm.createDirectory(at: inbox, withIntermediateDirectories: true)
            let dest = inbox.appendingPathComponent(name)
            try? fm.removeItem(at: dest)
            do {
                try fm.copyItem(at: url, to: dest)
            } catch {
                DispatchQueue.main.async { self.showFailure("保存更新包失败：" + error.localizedDescription) }
                return
            }
            DispatchQueue.main.async { self.openHost() }
        }
    }

    private func openHost() {
        guard let url = URL(string: "wxpc26://update") else {
            finish()
            return
        }
        // 分享扩展里 extensionContext.open 经常静默失败，先走 responder 链上的 openURL:，
        // 再退回标准 API；两者都失败时文件已经在 App Group 收件箱，手动打开 App 仍会弹出确认框。
        if openViaResponder(url) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                self?.finish()
            }
            return
        }
        extensionContext?.open(url) { [weak self] _ in
            self?.finish()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.finish()
        }
    }

    private func openViaResponder(_ url: URL) -> Bool {
        let selector = NSSelectorFromString("openURL:")
        var responder: UIResponder? = self
        while let current = responder {
            if current.responds(to: selector) {
                current.perform(selector, with: url)
                return true
            }
            responder = current.next
        }
        return false
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }

    private func showFailure(_ message: String) {
        let alert = UIAlertController(title: "wxpc26", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "好", style: .default) { [weak self] _ in self?.finish() })
        present(alert, animated: true)
    }
}
