import Foundation
import Testing
@testable import FloodClient
@testable import QBittorrentClient
@testable import TorrentKit
@testable import TransmissionClient

private func links(_ text: String) -> [String] {
    TorrentComment.linked(text).runs.compactMap { $0.link?.absoluteString }
}

@Test func commentLinks() {
    #expect(links("https://pt.example.com/details.php?id=123&hit=1") == ["https://pt.example.com/details.php?id=123&hit=1"])
    #expect(links("HTTP://pt.example.com/t/1") == ["HTTP://pt.example.com/t/1"])
    // 没写协议时，补 http 还是 https 由系统版本决定
    #expect(links("www.example.com/t/1").map { $0.hasSuffix("://www.example.com/t/1") } == [true])
    #expect(links("详情：https://a.example.com/1 ，备用 https://b.example.com/2") == ["https://a.example.com/1", "https://b.example.com/2"])
    #expect(links("详情页https://a.example.com/1，谢谢") == ["https://a.example.com/1"])
}

@Test func commentKeepsOtherTextPlain() {
    for text in ["", "转载请注明出处", "see readme.md", "example.com", "me@example.com", "file:///etc/passwd", "javascript:alert(1)", "magnet:?xt=urn:btih:abc", "ftp://example.com/a"] {
        #expect(links(text).isEmpty, "\(text)")
        #expect(String(TorrentComment.linked(text).characters) == text)
    }
}

@Test func commentFields() throws {
    let qb = try JSONDecoder().decode(QBProperties.self, from: Data(#"{"addition_date":1,"comment":"https://a.example.com/1"}"#.utf8))
    #expect(qb.comment == "https://a.example.com/1")
    let tr = try JSONDecoder().decode(TRCommentList.self, from: Data(#"{"torrents":[{"id":1,"comment":"hi"}]}"#.utf8))
    #expect(tr.torrents.first?.comment == "hi")
    #expect(FloodTorrent(hash: "A", json: ["comment": "hi"]).comment == "hi")
    #expect(FloodTorrent(hash: "A", json: [:]).comment == "")
}
