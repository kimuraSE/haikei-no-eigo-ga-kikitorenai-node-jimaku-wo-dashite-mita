// swift-tools-version: 6.2
import PackageDescription

// 層の依存方向（design D1）:
//   UI ──> Presentation ──> Application ──> Domain
//   Infrastructure ─────────> Application ──> Domain
// ターゲット間の逆向き依存はここで宣言しない限りビルドが通らない。
// システムフレームワークの import は scripts/check-imports.sh で検査する。
let package = Package(
    name: "KikijimaKit",
    defaultLocalization: "ja",
    platforms: [.macOS(.v26)],
    products: [
        .library(
            name: "KikijimaKit",
            targets: ["Domain", "Application", "Presentation", "Infrastructure", "UI"]
        ),
    ],
    dependencies: [
        .package(url: "https://github.com/sindresorhus/KeyboardShortcuts", from: "2.0.0"),
    ],
    targets: [
        .target(name: "Domain"),
        .target(name: "Application", dependencies: ["Domain"]),
        .target(name: "Presentation", dependencies: ["Application", "Domain"]),
        .target(name: "Infrastructure", dependencies: ["Application", "Domain"]),
        .target(
            name: "UI",
            dependencies: [
                "Presentation",
                .product(name: "KeyboardShortcuts", package: "KeyboardShortcuts"),
            ]
        ),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(name: "ApplicationTests", dependencies: ["Application", "Domain"]),
        .testTarget(name: "PresentationTests", dependencies: ["Presentation", "Application", "Domain"]),
        .testTarget(name: "InfrastructureTests", dependencies: ["Infrastructure", "Application", "Domain"]),
    ]
)
