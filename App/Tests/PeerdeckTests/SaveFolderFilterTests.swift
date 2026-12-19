import Foundation
import SyncEngine
import Testing
import TorrentKit
@testable import Peerdeck

/// 按保存路径筛选
@MainActor struct SaveFolderFilterTests {
    private func torrent(_ server: String, _ id: String, _ path: String) -> Torrent {
        var t = Torrent(ref: TorrentRef(server: ServerID(server), id: id))
        t.name = id
        t.savePath = path
        return t
    }

    /// 查询在后台算，等到条件成立；超时就让后面的断言失败
    private func wait(_ done: () -> Bool) async throws {
        for _ in 0..<500 where !done() { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test(arguments: [
        ("/downloads", "/downloads"), ("/downloads/", "/downloads"), ("/downloads//", "/downloads"),
        ("/", "/"), ("", ""),
        ("D:\\Movies\\", "D:\\Movies"), ("D:\\", "D:\\"), ("D:/", "D:/"),
    ])
    func trailingSlash(_ path: String, _ want: String) {
        #expect(torrent("a", "x", path).saveFolder == want)
    }

    @Test func countsAndFilters() async throws {
        let store = TorrentStore()
        let a = [torrent("a", "1", "/downloads/tv/"), torrent("a", "2", "/downloads/tv/sub"), torrent("a", "3", "")]
        let b = [torrent("b", "4", "/downloads/tv"), torrent("b", "5", "/downloads/TV")]
        for (server, ts) in [("a", a), ("b", b)] {
            var cs = ChangeSet.empty
            cs.isFull = true
            cs.changed = Set(ts.map(\.ref))
            store.apply(server: ServerID(server), changeSet: cs, changed: ts)
        }
        try await wait { store.visibleCount == 5 }
        #expect(store.counts.folders == ["/downloads/tv": 2, "/downloads/tv/sub": 1, "/downloads/TV": 1])

        // 跨服务器合并，末尾斜杠不影响；不含子目录，区分大小写
        store.sidebar = .folder("/downloads/tv")
        try await wait { store.visibleCount == 2 }
        #expect(Set(store.order.map(\.id)) == ["1", "4"])

        // 移走以后计数和列表都跟着变
        store.patchLocally([a[0].ref]) { $0.savePath = "/downloads/tv/sub" }
        try await wait { store.visibleCount == 1 }
        #expect(store.order.map(\.id) == ["4"])
        #expect(store.counts.folders["/downloads/tv/sub"] == 2)
    }
}
