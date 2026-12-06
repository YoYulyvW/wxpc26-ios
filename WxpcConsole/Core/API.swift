import Foundation

struct APIError: LocalizedError, Identifiable {
    let id = UUID()
    let message: String
    var cancelled: Bool = false
    var statusCode: Int? = nil
    var errorDescription: String? { message }
}

/// 下拉刷新被打断时 URLSession 会抛 -999，不该当成错误提示。
func isCancelled(_ error: Error) -> Bool {
    if let api = error as? APIError { return api.cancelled }
    if let urlError = error as? URLError, urlError.code == .cancelled { return true }
    return false
}

extension String {
    var trimmedSlash: String {
        var value = trimmingCharacters(in: .whitespacesAndNewlines)
        while value.hasSuffix("/") { value.removeLast() }
        return value
    }
}

/// 极简 HTTP 客户端：无 Cookie、无缓存、显式超时，token 只放请求头。
final class APIClient {
    static let shared = APIClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 25
        configuration.timeoutIntervalForResource = 180
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpShouldSetCookies = false
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration)
    }

    func call(path: String,
              method: String = "POST",
              body: [String: Any]? = nil,
              query: [String: String] = [:],
              base: String,
              token: String) async throws -> JSONValue {
        let root = base.trimmedSlash
        guard !root.isEmpty, var components = URLComponents(string: root + path) else {
            throw APIError(message: "服务器地址不合法：\(base)")
        }
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else {
            throw APIError(message: "服务器地址不合法：\(base)")
        }

        let authToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !authToken.isEmpty {
            request.setValue(authToken, forHTTPHeaderField: "X-Auth-Token")
        }
        if let body = body {
            guard JSONSerialization.isValidJSONObject(body) else {
                throw APIError(message: "请求体不是合法 JSON 对象")
            }
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            if isCancelled(error) { throw APIError(message: "已取消", cancelled: true) }
            throw APIError(message: "网络错误：\(error.localizedDescription)")
        }

        guard let http = response as? HTTPURLResponse else {
            throw APIError(message: "没有收到 HTTP 响应")
        }
        if http.statusCode == 401 {
            throw APIError(message: "鉴权失败：Token 不对（8090 需要正确的 X-Auth-Token）", statusCode: 401)
        }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw APIError(message: "HTTP \(http.statusCode)：\(text.prefix(200))")
        }

        let object: Any
        do {
            object = try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        } catch {
            throw APIError(message: "响应不是 JSON：\(String(data: data, encoding: .utf8)?.prefix(200) ?? "")")
        }

        let value = JSONValue(any: object)
        if let code = value["Code"]?.intValue, code != 0 {
            throw APIError(message: value["Message"]?.stringValue ?? "接口返回 Code=\(code)")
        }
        return value["Data"] ?? value
    }

    /// 原样返回整个信封（调试台需要看 Code/Success/Message）。
    func rawCall(path: String,
                 method: String = "POST",
                 body: [String: Any]? = nil,
                 base: String,
                 token: String) async throws -> JSONValue {
        let root = base.trimmedSlash
        guard !root.isEmpty, let url = URL(string: root + path) else {
            throw APIError(message: "服务器地址不合法：\(base)")
        }
        let authToken = token.trimmingCharacters(in: .whitespacesAndNewlines)
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if !authToken.isEmpty {
            request.setValue(authToken, forHTTPHeaderField: "X-Auth-Token")
        }
        if let body = body {
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError(message: "没有收到 HTTP 响应")
        }
        if http.statusCode == 401 {
            throw APIError(message: "鉴权失败：检查 API Token")
        }
        guard let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            throw APIError(message: "HTTP \(http.statusCode)：响应不是 JSON")
        }
        return JSONValue(any: object)
    }
}
