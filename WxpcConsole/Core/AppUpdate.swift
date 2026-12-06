import Foundation
import UIKit
import CryptoKit

/// 应用自更新清单（由服务器 /api/app/latest 提供）
struct UpdateInfo: Codable, Equatable {
    var version: String
    var build: Int
    var notes: String
    var ipaURL: String
    var minIOS: String
    var size: Int64
    var sha256: String

    enum CodingKeys: String, CodingKey {
        case version, build, notes, size, sha256
        case ipaURL = "ipa_url"
        case minIOS = "min_ios"
    }
}

@MainActor
final class AppUpdateManager: ObservableObject {
    static let shared = AppUpdateManager()

    @Published var checking = false
    @Published var downloading = false
    @Published var progress: Double = 0
    @Published var latest: UpdateInfo?
    @Published var errorText: String?
    @Published var lastChecked: Date?

    private let settings = AppSettings.shared

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }

    var currentBuild: Int {
        Int(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1") ?? 1
    }

    var manifestURL: URL? {
        let raw = settings.updateManifestURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, let url = URL(string: raw) else { return nil }
        return url
    }

    /// raw.githubusercontent 有 CDN 缓存，带时间戳才能拿到最新清单。
    private func request(for url: URL) -> URLRequest {
        var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        var items = components?.queryItems ?? []
        items.append(URLQueryItem(name: "ts", value: String(Int(Date().timeIntervalSince1970))))
        components?.queryItems = items
        var request = URLRequest(url: components?.url ?? url)
        request.timeoutInterval = 12
        request.cachePolicy = .reloadIgnoringLocalCacheData
        return request
    }

    var hasUpdate: Bool {
        guard let latest = latest else { return false }
        if latest.build != currentBuild { return latest.build > currentBuild }
        return latest.version.compare(currentVersion, options: .numeric) == .orderedDescending
    }

    func check() async {
        guard let url = manifestURL else {
            errorText = "还没填更新地址"
            return
        }
        checking = true
        errorText = nil
        defer {
            checking = false
            lastChecked = Date()
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: request(for: url))
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                throw APIError(message: "更新服务返回异常")
            }
            let info = try Self.decodeManifest(data)
            latest = info
        } catch {
            errorText = "检查更新失败：\(error.localizedDescription)"
        }
    }

    /// 回到前台静默检查：失败不打扰，成功才更新状态。
    func checkSilently() async {
        guard !checking, !downloading, manifestURL != nil else { return }
        guard let (data, response) = try? await URLSession.shared.data(for: request(for: manifestURL!)),
              let http = response as? HTTPURLResponse, http.statusCode == 200,
              let info = try? Self.decodeManifest(data) else { return }
        latest = info
        lastChecked = Date()
    }

    /// 两种清单都认：本站 latest.json，或 GitHub Releases API 的 latest。
    nonisolated static func decodeManifest(_ data: Data) throws -> UpdateInfo {
        if let info = try? JSONDecoder().decode(UpdateInfo.self, from: data) {
            return info
        }
        struct Asset: Decodable {
            let name: String
            let browser_download_url: String
            let size: Int64
        }
        struct Release: Decodable {
            let tag_name: String
            let body: String?
            let assets: [Asset]
        }
        let release = try JSONDecoder().decode(Release.self, from: data)
        guard let asset = release.assets.first(where: { $0.name.lowercased().hasSuffix(".ipa") }) else {
            throw APIError(message: "这个 Release 里没有 IPA")
        }
        var version = release.tag_name
        var build = 0
        if let range = version.range(of: "-b") {
            build = Int(version[range.upperBound...]) ?? 0
            version = String(version[..<range.lowerBound])
        }
        version = version.replacingOccurrences(of: "v", with: "")
        var sha = ""
        if let body = release.body,
           let match = body.range(of: "sha256: ([0-9a-fA-F]{64})", options: .regularExpression) {
            sha = String(body[match]).replacingOccurrences(of: "sha256: ", with: "")
        }
        return UpdateInfo(version: version, build: build,
                          notes: release.body ?? "",
                          ipaURL: asset.browser_download_url,
                          minIOS: "16.4",
                          size: asset.size,
                          sha256: sha)
    }

    func download(_ info: UpdateInfo) async throws -> URL {
        guard let url = URL(string: info.ipaURL) else {
            throw APIError(message: "下载地址不合法")
        }
        downloading = true
        progress = 0
        defer { downloading = false }

        var request = URLRequest(url: url)
        request.timeoutInterval = 180
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (temp, response) = try await URLSession.shared.download(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError(message: "下载失败：HTTP 非 200")
        }
        let name = "WxpcConsole-\(info.version)-b\(info.build).ipa"
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: temp, to: dest)

        if info.size > 0 {
            let attrs = try? FileManager.default.attributesOfItem(atPath: dest.path)
            let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            if size != info.size {
                throw APIError(message: "安装包大小不符（\(size) ≠ \(info.size)）")
            }
        }
        if !info.sha256.isEmpty {
            let digest = try FileDigest.sha256(dest)
            if digest.lowercased() != info.sha256.lowercased() {
                throw APIError(message: "安装包校验失败（sha256 不符）")
            }
        }
        progress = 1
        return dest
    }

    /// 下载 → 校验 → 交给 TrollStore（apple-magnifier://install?url=...）
    func downloadAndInstall() async {
        guard let info = latest else { return }
        do {
            let file = try await download(info)
            try await install(info, localFile: file)
        } catch {
            errorText = error.localizedDescription
            Haptic.warning()
        }
    }

    func install(_ info: UpdateInfo, localFile: URL?) async throws {
        let remote = URL(string: info.ipaURL)
        let candidates: [URL] = [
            remote.flatMap { trollURL(for: $0) },
            localFile.flatMap { trollURL(for: $0) }
        ].compactMap { $0 }

        for url in candidates where UIApplication.shared.canOpenURL(url) {
            let opened = await UIApplication.shared.open(url)
            if opened { return }
        }
        if let remote = remote {
            await UIApplication.shared.open(remote)
            return
        }
        throw APIError(message: "没有找到 TrollStore，可手动下载 IPA 安装")
    }

    private func trollURL(for url: URL) -> URL? {
        var components = URLComponents()
        components.scheme = "apple-magnifier"
        components.host = "install"
        components.queryItems = [URLQueryItem(name: "url", value: url.absoluteString)]
        return components.url
    }
}

enum FileDigest {
    static func sha256(_ url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 1 << 20)
            guard let data = chunk, !data.isEmpty else { break }
            hasher.update(data: data)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
