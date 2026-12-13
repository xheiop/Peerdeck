import Foundation
import L10n
import TorrentKit

// mac 和 iOS 共用：日志、格式化、本地化入口。不要在这里引入 AppKit / UIKit。

/// 文案都从 app 主 bundle 的 Localizable 里查（两个平台的 app 各自带一份同样的 catalog）
/// 按当前界面语言查（见 L10n），切换语言后用到它的 SwiftUI 视图会自己重画。
/// 结果不要长期存着：存下来的字符串不会跟着换语言，要存就存 LiveText
func L(_ value: String.LocalizationValue) -> String { L10n.string(LocalizedStringResource(value)) }

/// 别的字符串表：L(resource: LocalizedStringResource("Servers", table: "Groups"))
func L(resource: LocalizedStringResource) -> String { L10n.string(resource) }

/// 存着等显示的文案（连接错误、测试结果…）：每次显示时才生成，所以切换语言后也是新语言
struct LiveText: Equatable, Sendable {
    private let make: @Sendable () -> String
    init(_ make: @autoclosure @escaping @Sendable () -> String) { self.make = make }
    var text: String { make() }
    static func == (a: LiveText, b: LiveText) -> Bool { a.text == b.text }
}

enum Log {
    static let enabled = ProcessInfo.processInfo.environment["TC_LOG"] == "1"

    static func info(_ s: @autoclosure () -> String) {
        guard enabled else { return }
        print("[Peerdeck] \(s())")
        fflush(stdout)
    }
}

enum Fmt {
    static func bytes(_ v: Int64) -> String {
        if v == 0 { return "0" }
        // ByteCountFormatter 的语言在启动时就定了，又不能指定；只有不到 1 KB 时的「bytes / 字节」要翻译，自己写
        if v.magnitude < 1024 { return L("\(Int(v)) bytes") }
        return ByteCountFormatter.string(fromByteCount: v, countStyle: .binary)
    }

    static func speed(_ v: Int64) -> String { bytes(v) + "/s" }

    /// 大数字和单位分开排版时用：("186.4", "TB")。换算同 bytes；0 时单位为空
    static func bytesParts(_ v: Int64) -> (value: String, unit: String) {
        let s = bytes(v)
        guard let gap = s.lastIndex(where: \.isWhitespace) else { return (s, "") }
        return (String(s[..<gap]), String(s[s.index(after: gap)...]))
    }

    /// 窄地方用的速度：12.4M、850K、0（每秒，十进制单位，和 bytes 一致）
    static func compactSpeed(_ v: Int64) -> String {
        if v < 1000 { return v == 0 ? "0" : "\(v)B" }
        var x = Double(v) / 1000
        for unit in ["K", "M", "G"] {
            if x < 1000 || unit == "G" {
                return (x < 100 ? x.formatted(.number.precision(.fractionLength(1)).locale(L10n.locale)) : x.formatted(.number.precision(.fractionLength(0)).locale(L10n.locale))) + unit
            }
            x /= 1000
        }
        return ""
    }

    static func percent(_ v: Double) -> String { String(format: "%.0f%%", v * 100) }

    static func ratio(_ v: Double) -> String { String(format: "%.2f", v) }

    /// 「名字：内容」，中文用全角冒号，英文用半角
    static func labeled(_ name: String, _ value: String) -> String { L("\(name): \(value)") }

    static func count(_ n: Int) -> String { n.formatted(.number.grouping(.automatic).locale(L10n.locale)) }

    /// 「N 个种子」。英文要分单复数，数字又要带千分位，所以单独处理 1 的情况
    static func torrents(_ n: Int) -> String { n == 1 ? L("1 torrent") : L("\(count(n)) torrents") }

    static func date(_ unix: Int64) -> String {
        guard unix > 0 else { return "—" }
        return Date(timeIntervalSince1970: TimeInterval(unix)).formatted(Date.FormatStyle(date: .numeric, time: .shortened, locale: L10n.locale))
    }

    /// 某个时间点距今：「刚刚」「3 小时前」
    static func ago(_ timestamp: Int64) -> String {
        let s = Int64(Date().timeIntervalSince1970) - timestamp
        return s < 60 ? L("just now") : L("\(duration(s)) ago")
    }

    /// 「qB 5.3：800 · TR 4.1：431」。名字里常带版本号，用冒号隔开数字
    static func breakdown(_ pairs: [(String, Int)]) -> String {
        pairs.sorted { $0.1 > $1.1 }.map { labeled($0.0, count($0.1)) }.joined(separator: " · ")
    }

    static func duration(_ seconds: Int64) -> String {
        guard seconds >= 60 else { return seconds > 0 ? L("just now") : "—" }
        let d = seconds / 86400, h = (seconds % 86400) / 3600, m = (seconds % 3600) / 60
        if d >= 30 { return L("\(d / 30) mo") }
        if d > 0 { return d < 7 && h > 0 ? L("\(d) d \(h) h") : L("\(d) d") }
        if h > 0 { return L("\(h) h") }
        return L("\(m) min")
    }

    static func state(_ s: TorrentState) -> String {
        switch s {
        case .downloading: L("Downloading")
        case .seeding: L("Seeding")
        case .stalledDownloading: L("Stalled")
        case .stalledSeeding: L("Seeding")
        case .stopped: L("Stopped")
        case .queued: L("Queued")
        case .checking: L("Checking")
        case .metadata: L("Fetching metadata")
        case .moving: L("Moving")
        case .error: L("Error")
        case .unknown: L("Unknown")
        }
    }

    static func endpointKind(_ k: Endpoint.Kind) -> String {
        switch k {
        case .lan: L("LAN")
        case .overlay: L("Overlay")
        case .ddns: "DDNS"
        case .proxy: L("Proxy")
        }
    }

    static func trackerStatus(_ s: TrackerStatus) -> String {
        switch s {
        case .working: L("Working")
        case .notContacted: L("Not contacted")
        case .updating: L("Updating")
        case .notWorking: L("Not working")
        case .trackerError: L("Rejected")
        case .unreachable: L("Unreachable")
        case .disabled: L("Disabled")
        case .unknown: L("Unknown")
        }
    }
}
