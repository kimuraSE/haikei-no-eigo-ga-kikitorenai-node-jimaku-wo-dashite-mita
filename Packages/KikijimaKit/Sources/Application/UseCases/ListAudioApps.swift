import Domain

/// ListAudioApps: 字幕の対象に選べるアプリ（音声を出力中のアプリ）の一覧を返す。
public struct ListAudioApps: Sendable {
    private let catalog: any AudioAppCatalog

    public init(catalog: any AudioAppCatalog) {
        self.catalog = catalog
    }

    public func callAsFunction() async -> [AudioApp] {
        await catalog.appsPlayingAudio()
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
