import Domain

/// 音声を出力中のアプリの一覧を返す Port。補助プロセスは本体アプリに束ねて返す。
public protocol AudioAppCatalog: Sendable {
    func appsPlayingAudio() async -> [AudioApp]
}
