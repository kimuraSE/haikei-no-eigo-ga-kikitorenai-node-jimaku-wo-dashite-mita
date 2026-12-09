import Foundation

/// 字幕の対象にできるアプリ（補助プロセスは本体アプリに束ねたもの）。
public struct AudioApp: Sendable, Hashable, Codable, Identifiable {
    /// 本体アプリのバンドル ID。
    public let bundleID: String
    /// 表示名。
    public let name: String

    public var id: String { bundleID }

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}
