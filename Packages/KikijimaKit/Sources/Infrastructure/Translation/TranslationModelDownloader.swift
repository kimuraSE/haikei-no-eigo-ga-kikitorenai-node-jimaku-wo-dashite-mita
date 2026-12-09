import AppKit
import SwiftUI
@preconcurrency import Translation

/// 翻訳モデルのダウンロード（design D8 のスパイク結果）。
///
/// SwiftUI 非依存のセッションではダウンロードを要求できないため、小さなウィンドウに
/// `.translationTask` を載せて `prepareTranslation()` を呼び、システムのダウンロード確認を出す。
@MainActor
enum TranslationModelDownloader {
    static func download(source: Locale.Language, target: Locale.Language) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 420, height: 140),
                styleMask: [.titled],
                backing: .buffered,
                defer: false
            )
            window.title = "翻訳モデルの準備"
            window.isReleasedWhenClosed = false
            let view = TranslationPreparationView(
                configuration: TranslationSession.Configuration(source: source, target: target)
            ) { result in
                window.orderOut(nil)
                continuation.resume(with: result)
            }
            window.contentView = NSHostingView(rootView: view)
            window.center()
            NSApplication.shared.activate()
            window.makeKeyAndOrderFront(nil)
        }
    }
}

private struct TranslationPreparationView: View {
    let configuration: TranslationSession.Configuration
    let onFinish: @MainActor (Result<Void, any Error>) -> Void
    @State private var finished = false

    var body: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("英語→日本語の翻訳モデルを準備しています…")
        }
        .padding(24)
        .frame(minWidth: 380)
        .translationTask(configuration) { session in
            let result: Result<Void, any Error>
            do {
                try await session.prepareTranslation()
                result = .success(())
            } catch {
                result = .failure(error)
            }
            await MainActor.run {
                guard !finished else { return }
                finished = true
                onFinish(result)
            }
        }
    }
}
