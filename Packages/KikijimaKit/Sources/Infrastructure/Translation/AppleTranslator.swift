import Application
import Foundation
@preconcurrency import Translation

/// Translation framework による端末内の英→日翻訳（タスク 6.5 / design D8）。
/// 導入済みの言語モデルで、SwiftUI を介さずにセッションを作る。
public actor AppleTranslator: Translator {
    private let source: Locale.Language
    private let target: Locale.Language
    private var session: TranslationSession?

    public init(
        source: Locale.Language = Locale.Language(identifier: "en"),
        target: Locale.Language = Locale.Language(identifier: "ja")
    ) {
        self.source = source
        self.target = target
    }

    public func translate(_ english: String) async throws -> String {
        let session = self.session ?? TranslationSession(installedSource: source, target: target)
        self.session = session
        do {
            return try await session.translate(english).targetText
        } catch {
            // セッションが使えなくなった場合に備え、次回は作り直す。
            self.session = nil
            throw error
        }
    }
}
