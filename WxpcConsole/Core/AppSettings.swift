import Foundation
import Combine

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    @Published var baseURLString: String { didSet { defaults.set(baseURLString, forKey: Keys.baseURL) } }
    @Published var updaterURLString: String { didSet { defaults.set(updaterURLString, forKey: Keys.updaterURL) } }
    @Published var updateManifestURL: String { didSet { defaults.set(updateManifestURL, forKey: Keys.updateManifest) } }
    @Published var apiToken: String {
        didSet {
            let cleaned = apiToken.trimmingCharacters(in: .whitespacesAndNewlines)
            if cleaned != apiToken {
                apiToken = cleaned
                return
            }
            Keychain.set(cleaned, account: Keys.apiToken)
        }
    }
    @Published var updaterToken: String { didSet { Keychain.set(updaterToken, account: Keys.updaterToken) } }

    private enum Keys {
        static let baseURL = "wxpc.baseURL"
        static let updaterURL = "wxpc.updaterURL"
        static let updateManifest = "wxpc.updateManifest"
        static let apiToken = "apiToken"
        static let updaterToken = "updaterToken"
    }

    private init() {
        baseURLString = defaults.string(forKey: Keys.baseURL) ?? "http://192.168.1.30:8090"
        updaterURLString = defaults.string(forKey: Keys.updaterURL) ?? "http://192.168.1.30:9099"
        updateManifestURL = defaults.string(forKey: Keys.updateManifest)
            ?? "https://raw.githubusercontent.com/YoYulyvW/wxpc26-ios/main/app/latest.json"
        apiToken = (Keychain.get(Keys.apiToken) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        updaterToken = Keychain.get(Keys.updaterToken) ?? ""
    }

    var isInsecure: Bool {
        baseURLString.lowercased().hasPrefix("http://")
    }
}
