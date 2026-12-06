import Foundation

/// 在线时长：网关没有 loginAt，用「心跳次数 × 心跳间隔 + 距上次心跳的秒数」倒推本次登录时刻。
/// 进程重启 / 快照续传后 count 从 0 重新计，所以算出来的天然就是「这次登录到现在」。
enum OnlineTime {
    /// 服务端 nextInSec 缺席时的兜底间隔（实测心跳间隔 149s）
    static let fallbackInterval: TimeInterval = 150

    /// 返回已在线秒数；刚登录（count=0）或没有心跳时间时返回 nil。
    static func uptime(count: Int,
                       intervalSec: Int,
                       lastBeat: Date?,
                       now: Date = Date()) -> TimeInterval? {
        guard count > 0, let lastBeat = lastBeat else { return nil }
        let interval = intervalSec > 0 ? TimeInterval(intervalSec) : fallbackInterval
        // 手机时钟和服务端有偏差时别算出离谱值：夹在 0 ~ 3 个间隔之间
        let sinceLast = min(max(0, now.timeIntervalSince(lastBeat)), interval * 3)
        return TimeInterval(count) * interval + sinceLast
    }

    /// 大白话：刚上线 / 在线 12 分钟 / 在线 6 小时 7 分 / 在线 2 天 3 小时
    static func phrase(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded())
        if total < 60 { return "刚上线" }
        let minutes = total / 60
        if minutes < 60 { return "在线 \(minutes) 分钟" }
        let hours = minutes / 60
        if hours < 24 {
            let rest = minutes % 60
            return rest == 0 ? "在线 \(hours) 小时" : "在线 \(hours) 小时 \(rest) 分"
        }
        let days = hours / 24
        let restHours = hours % 24
        return restHours == 0 ? "在线 \(days) 天" : "在线 \(days) 天 \(restHours) 小时"
    }

    /// "2026-12-06T17:08:18.738317854Z" —— 纳秒小数位 ISO8601DateFormatter 不认，手工截断。
    static func parseISO(_ text: String) -> Date? {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }
        if value.hasSuffix("Z") { value.removeLast() }
        if let plus = value.lastIndex(of: "+") { value = String(value[..<plus]) }
        var fraction: Double = 0
        if let dot = value.firstIndex(of: ".") {
            let digits = value[value.index(after: dot)...].filter(\.isNumber)
            if !digits.isEmpty { fraction = Double("0." + digits) ?? 0 }
            value = String(value[..<dot])
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        guard let base = formatter.date(from: value) else { return nil }
        return base.addingTimeInterval(fraction)
    }
}
