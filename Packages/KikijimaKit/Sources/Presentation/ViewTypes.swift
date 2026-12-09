import Foundation

// UI 層は Domain / Application を直接知らない（design D1）。
// UI とのやりとりには、この層で定義する表示用の型だけを使う。

/// 画面座標上の位置（左下原点）。
public struct OverlayPosition: Sendable, Equatable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// 画面座標上の矩形（左下原点）。
public struct OverlayRect: Sendable, Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }
}

/// メニューに出す対象アプリの選択肢。
public struct AppChoice: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let isSelected: Bool
}

/// 確認ダイアログの内容。
public struct ConfirmAlert: Sendable, Equatable {
    public let title: String
    public let message: String
    public let confirmTitle: String
    public let cancelTitle: String
}

/// お知らせダイアログの内容。`actionURL` があれば、それを開くボタンを付ける。
public struct InfoAlert: Sendable, Equatable {
    public let title: String
    public let message: String
    public let actionTitle: String?
    public let actionURL: URL?
}

/// ダイアログを出す役。UI 層が実装する。
@MainActor
public protocol AlertPresenting: AnyObject {
    func confirm(_ alert: ConfirmAlert) async -> Bool
    func inform(_ alert: InfoAlert)
}
