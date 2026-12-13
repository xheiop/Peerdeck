import Foundation

/// 种子注释的显示：注释常常就是站点的详情页地址，把里面的网址变成可以点的链接
public enum TorrentComment {
    /// 注释来自种子文件，内容不可信：只认写明 http(s):// 或 www. 开头的网址，
    /// 别的协议（自定义 scheme、file、mailto）和「readme.md」这种碰巧像域名的词都留作普通文字
    public static func linked(_ text: String) -> AttributedString {
        var out = AttributedString(text)
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return out }
        for m in detector.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let url = m.url, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
                  let range = Range(m.range, in: text), let target = Range(range, in: out) else { continue }
            let raw = text[range].lowercased()
            guard ["http://", "https://", "www."].contains(where: raw.hasPrefix) else { continue }
            out[target].link = url
        }
        return out
    }
}
