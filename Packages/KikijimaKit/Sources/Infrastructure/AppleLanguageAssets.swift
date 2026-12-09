import Application
import Foundation
import Speech
@preconcurrency import Translation

/// 音声認識・翻訳の言語モデルの状態確認と準備（タスク 6.4）。
public struct AppleLanguageAssets: LanguageAssets {
    private let speechLocale: Locale
    private let source: Locale.Language
    private let target: Locale.Language

    public init(
        speechLocale: Locale = Locale(identifier: "en-US"),
        source: Locale.Language = Locale.Language(identifier: "en"),
        target: Locale.Language = Locale.Language(identifier: "ja")
    ) {
        self.speechLocale = speechLocale
        self.source = source
        self.target = target
    }

    public func availability(of kind: AssetKind) async -> AssetAvailability {
        switch kind {
        case .speech:
            guard let transcriber = await makeTranscriber() else { return .unsupported }
            switch await AssetInventory.status(forModules: [transcriber]) {
            case .installed: return .installed
            case .supported, .downloading: return .needsDownload
            case .unsupported: return .unsupported
            @unknown default: return .unsupported
            }
        case .translation:
            switch await LanguageAvailability().status(from: source, to: target) {
            case .installed: return .installed
            case .supported: return .needsDownload
            case .unsupported: return .unsupported
            @unknown default: return .unsupported
            }
        }
    }

    public func prepare(_ kind: AssetKind) async throws {
        switch kind {
        case .speech:
            guard let transcriber = await makeTranscriber() else {
                throw CaptionError.failed("この Mac では英語の音声認識を利用できません")
            }
            if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
                try await request.downloadAndInstall()
            }
        case .translation:
            try await TranslationModelDownloader.download(source: source, target: target)
        }
    }

    private func makeTranscriber() async -> SpeechTranscriber? {
        guard let locale = await SpeechTranscriber.supportedLocale(equivalentTo: speechLocale) else { return nil }
        return SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [.volatileResults], attributeOptions: [])
    }
}
