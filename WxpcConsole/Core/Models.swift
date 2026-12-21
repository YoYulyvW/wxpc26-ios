import Foundation
import UIKit

/// 会话（/api/Login/List 的元素）。字段随服务端版本可能增减，全部可选解析。
struct Session: Identifiable {
    let raw: JSONValue

    var id: String {
        if !uuid.isEmpty { return uuid }
        return deviceId.isEmpty ? "unknown" : deviceId
    }
    var uuid: String { raw["uuid"]?.stringValue ?? "" }
    var deviceId: String { raw["deviceId"]?.stringValue ?? "" }
    var state: String { raw["state"]?.stringValue ?? "unknown" }
    var online: Bool { raw["online"]?.boolValue ?? (state == "ready") }
    var wxid: String { raw["wxid"]?.stringValue ?? raw["Wxid"]?.stringValue ?? "" }
    var nickname: String {
        raw["nickName"]?.stringValue ?? raw["nickname"]?.stringValue ?? raw["NickName"]?.stringValue ?? ""
    }
    var title: String {
        if !nickname.isEmpty { return nickname }
        if !wxid.isEmpty { return wxid }
        return deviceId
    }
    var subtitle: String {
        var parts: [String] = []
        if !wxid.isEmpty { parts.append(wxid) }
        if !deviceId.isEmpty { parts.append(deviceId) }
        if !uuid.isEmpty { parts.append(String(uuid.prefix(8))) }
        return parts.joined(separator: " · ")
    }

    init(raw: JSONValue) {
        self.raw = raw
    }

    static func list(from data: JSONValue) -> [Session] {
        (data.arrayValue ?? []).map { Session(raw: $0) }
    }

    /// 离线设备（来自 /api/Login/Devices）：会话已不在内存里，首页仍保留展示，提示重新扫码。
    static func offline(device: JSONValue) -> Session {
        var object: [String: JSONValue] = [:]
        object["deviceId"] = .string(device["deviceId"]?.stringValue ?? "")
        object["wxid"] = .string(device["wxid"]?.stringValue ?? "")
        let nick = device["nickname"]?.stringValue ?? device["wxname"]?.stringValue ?? ""
        object["nickname"] = .string(nick)
        object["avatarUrl"] = .string(device["avatarUrl"]?.stringValue ?? "")
        object["state"] = .string("offline")
        object["online"] = .bool(false)
        return Session(raw: .object(object))
    }
}

/// 出码结果
struct QRLogin {
    let uuid: String
    let deviceId: String
    let state: String
    let image: UIImage?
    let error: String?

    init?(data: JSONValue) {
        uuid = data["uuid"]?.stringValue ?? ""
        guard !uuid.isEmpty else { return nil }
        deviceId = data["deviceId"]?.stringValue ?? ""
        state = data["state"]?.stringValue ?? "unknown"
        var image: UIImage?
        if let dataURL = data["qrCode"]?.stringValue, let comma = dataURL.firstIndex(of: ",") {
            let base64 = String(dataURL[dataURL.index(after: comma)...])
            if let decoded = Data(base64Encoded: base64) {
                image = UIImage(data: decoded)
            }
        }
        self.image = image
        if let stage = data["error"]?["stage"]?.stringValue {
            error = "\(stage) \(data["error"]?["class"]?.stringValue ?? "")"
        } else {
            error = data["error"]?.stringValue
        }
    }
}

enum SessionState {
    static func label(_ state: String) -> String {
        switch state {
        case "waiting": return "等待扫码"
        case "scanned": return "已扫码"
        case "confirmed": return "已确认"
        case "authenticated": return "已认证"
        case "ready": return "在线"
        case "failed": return "已失效"
        case "offline": return "需重新扫码"
        case "abort", "aborted": return "已中止"
        case "timeout": return "超时"
        default: return state
        }
    }
}
