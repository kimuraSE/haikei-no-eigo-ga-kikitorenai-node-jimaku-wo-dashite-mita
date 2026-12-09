import Foundation

/// 他のアプリの音声を取得する許可（オーディオ録音）の確認。
///
/// 公開 API がないため、Apple のサンプル（AudioCap）と同様に TCC の非公開関数を動的に呼ぶ。
/// 関数が見つからない環境では「不明」として扱い、実際の取得に任せる。
enum AudioCapturePermission {
    enum Status: Sendable {
        case authorized
        case denied
        case unknown
    }

    private typealias PreflightFunction = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias RequestFunction = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    private static let service = "kTCCServiceAudioCapture"

    // dlopen の戻り値は一度だけ得て以後変えないので、共有しても安全。
    nonisolated(unsafe) private static let handle: UnsafeMutableRawPointer? = dlopen(
        "/System/Library/PrivateFrameworks/TCC.framework/Versions/A/TCC", RTLD_NOW
    )

    static func preflight() -> Status {
        guard let handle, let symbol = dlsym(handle, "TCCAccessPreflight") else { return .unknown }
        let preflight = unsafeBitCast(symbol, to: PreflightFunction.self)
        switch preflight(service as CFString, nil) {
        case 0: return .authorized
        case 1: return .denied
        default: return .unknown
        }
    }

    /// 未決定ならシステムの許可ダイアログを出し、結果を返す。
    static func request() async -> Status {
        guard let handle, let symbol = dlsym(handle, "TCCAccessRequest") else { return .unknown }
        let request = unsafeBitCast(symbol, to: RequestFunction.self)
        return await withCheckedContinuation { continuation in
            request(service as CFString, nil) { granted in
                continuation.resume(returning: granted ? .authorized : .denied)
            }
        }
    }

    /// 許可がなければ `CaptionError.permissionDenied` 相当の判断ができるよう、最終的な状態を返す。
    static func ensure() async -> Status {
        switch preflight() {
        case .authorized: return .authorized
        case .denied: return .denied
        case .unknown: return await request()
        }
    }
}
