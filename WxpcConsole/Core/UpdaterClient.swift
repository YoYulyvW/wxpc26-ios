import Foundation

/// 网关侧更新器（wxpc26-updater，:9099）的客户端：版本、上传更新包、回滚、历史。
enum UpdaterClient {
    static func call(_ path: String,
                     method: String = "GET",
                     base: String,
                     token: String,
                     body: Data? = nil,
                     contentType: String = "application/octet-stream",
                     filename: String? = nil,
                     query: [String: String] = [:]) async throws -> JSONValue {
        let root = base.trimmedSlash
        guard !root.isEmpty, var components = URLComponents(string: root + path) else {
            throw APIError(message: "更新器地址不合法：\(base)")
        }
        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else {
            throw APIError(message: "更新器地址不合法：\(base)")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 180
        request.setValue(token, forHTTPHeaderField: "X-Update-Token")
        if let filename = filename {
            request.setValue(filename, forHTTPHeaderField: "X-Filename")
        }
        if let body = body {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
            request.setValue(String(body.count), forHTTPHeaderField: "Content-Length")
            request.httpBody = body
        }
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError(message: "更新器连不上：\(error.localizedDescription)")
        }
        guard let http = response as? HTTPURLResponse else {
            throw APIError(message: "没有收到 HTTP 响应")
        }
        guard let object = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) else {
            throw APIError(message: "HTTP \(http.statusCode)：响应不是 JSON")
        }
        let value = JSONValue(any: object)
        if let code = value["Code"]?.intValue, code != 0 {
            throw APIError(message: value["Message"]?.stringValue ?? "更新器返回 \(code)")
        }
        return value["Data"] ?? value
    }
}
