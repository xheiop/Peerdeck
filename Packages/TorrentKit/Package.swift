// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TorrentKit",
    platforms: [.macOS(.v15), .iOS(.v17)],
    products: [
        .library(name: "L10n", targets: ["L10n"]),
        .library(name: "TorrentKit", targets: ["TorrentKit"]),
        .library(name: "QBittorrentClient", targets: ["QBittorrentClient"]),
        .library(name: "TransmissionClient", targets: ["TransmissionClient"]),
        .library(name: "FloodClient", targets: ["FloodClient"]),
        .library(name: "SyncEngine", targets: ["SyncEngine"]),
        .library(name: "MediaKit", targets: ["MediaKit"]),
        .executable(name: "tcli", targets: ["tcli"]),
        .executable(name: "listbench", targets: ["listbench"]),
    ],
    targets: [
        // 当前界面语言：错误文案、app 的 L("…") 都按它查，切换语言不用重启
        .target(name: "L10n"),
        .target(name: "TorrentKit", dependencies: ["L10n"]),
        .target(name: "QBittorrentClient", dependencies: ["TorrentKit", "L10n"]),
        .target(name: "TransmissionClient", dependencies: ["TorrentKit", "L10n"]),
        .target(name: "FloodClient", dependencies: ["TorrentKit", "L10n"]),
        .target(name: "SyncEngine", dependencies: ["TorrentKit"]),
        // 影视信息：种子名解析、TMDB 客户端、匹配。不依赖 TorrentKit
        .target(name: "MediaKit", dependencies: ["L10n"]),
        .executableTarget(
            name: "tcli",
            dependencies: ["TorrentKit", "QBittorrentClient", "TransmissionClient", "FloodClient", "SyncEngine", "MediaKit", "L10n"]
        ),
        .executableTarget(name: "listbench", dependencies: ["TorrentKit", "SyncEngine"]),
        .testTarget(
            name: "TorrentKitTests",
            dependencies: ["TorrentKit", "QBittorrentClient", "TransmissionClient", "FloodClient", "SyncEngine", "L10n"],
            resources: [.copy("Fixtures")]
        ),
        .testTarget(name: "MediaKitTests", dependencies: ["MediaKit"], resources: [.copy("Fixtures")]),
    ]
)
