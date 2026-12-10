import Domain

/// 字幕の開始・停止のユースケース（StartCaptioning / StopCaptioning）。
///
/// 状態の変更はすべてメインアクタ上で直列に行う（design D5）。
/// 翻訳は文ごとに子タスクで並行に行い、結果は `SentenceID` で文に対応付ける。
@MainActor
public final class CaptionSession {
    public private(set) var state: SessionState = .idle(lastStop: nil)
    public private(set) var board = SubtitleBoard()

    private let speechSource: any SpeechSource
    private let translator: any Translator
    private let assets: any LanguageAssets
    private let preferences: Preferences
    private weak var output: (any CaptionOutput)?
    private weak var consent: (any UserConsent)?

    var runTask: Task<Void, Never>?
    var translationTasks: [SentenceID: Task<Void, Never>] = [:]

    public init(
        speechSource: any SpeechSource,
        translator: any Translator,
        assets: any LanguageAssets,
        preferences: Preferences,
        output: any CaptionOutput,
        consent: any UserConsent
    ) {
        self.speechSource = speechSource
        self.translator = translator
        self.assets = assets
        self.preferences = preferences
        self.output = output
        self.consent = consent
    }

    /// 起動時に現在の状態を表示側へ渡す。
    public func publish() {
        output?.present(state: state)
        output?.present(board: board)
    }

    /// 対象アプリの字幕を開始する。対象アプリが未選択、またはすでに実行中なら何もしない。
    public func start() async {
        guard state.isIdle, let app = preferences.settings.targetApp else { return }
        setState(.preparing(app))

        // 音声認識モデル: 準備できなければ開始しない。
        switch await assets.availability(of: .speech) {
        case .installed:
            break
        case .unsupported:
            return stopPreparing(app, reason: .speechUnsupported)
        case .needsDownload:
            guard await consent?.confirmDownload(of: .speech) == true else {
                return stopPreparing(app, reason: .speechModelDeclined)
            }
            do {
                try await assets.prepare(.speech)
            } catch {
                return stopPreparing(app, reason: .failed(String(describing: error)))
            }
        }

        // 翻訳モデル: 準備できなければ英語だけで開始する。
        let translates: Bool
        switch await assets.availability(of: .translation) {
        case .installed:
            translates = true
        case .unsupported:
            translates = false
        case .needsDownload:
            if await consent?.confirmDownload(of: .translation) == true {
                translates = (try? await assets.prepare(.translation)) != nil
            } else {
                translates = false
            }
        }

        // 準備中に停止された場合は開始しない。
        guard state == .preparing(app) else { return }

        board.reset(translatesSentences: translates)
        output?.present(board: board)
        setState(.running(app))

        let stream = speechSource.transcripts(of: app)
        runTask = Task { [weak self] in
            do {
                for try await event in stream {
                    self?.handle(event)
                }
                if !Task.isCancelled {
                    self?.finishRunning(reason: .sourceEnded)
                }
            } catch let error as CaptionError {
                self?.finishRunning(reason: StopReason(error))
            } catch is CancellationError {
                // stop() による停止。状態は stop() で更新済み。
            } catch {
                self?.finishRunning(reason: .failed(String(describing: error)))
            }
        }
    }

    /// 字幕を停止して待機状態に戻る。字幕の本文はメモリから消す。
    public func stop() {
        guard !state.isIdle else { return }
        cancelWork()
        clearBoard()
        setState(.idle(lastStop: nil))
    }

    // MARK: - 内部

    private func handle(_ event: TranscriptEvent) {
        guard case .running = state else { return }
        let added = board.apply(event)
        output?.present(board: board)
        for sentence in added where sentence.translation == .pending {
            requestTranslation(of: sentence)
        }
    }

    private func requestTranslation(of sentence: Sentence) {
        let translator = self.translator
        translationTasks[sentence.id] = Task { [weak self] in
            let result: TranslationState
            do {
                result = .done(try await translator.translate(sentence.english))
            } catch {
                result = .failed
            }
            guard let self, !Task.isCancelled else { return }
            self.translationTasks[sentence.id] = nil
            self.board.attach(result, to: sentence.id)
            self.output?.present(board: self.board)
        }
    }

    private func finishRunning(reason: StopReason) {
        guard case .running = state else { return }
        cancelWork()
        clearBoard()
        setState(.idle(lastStop: reason))
    }

    private func stopPreparing(_ app: AudioApp, reason: StopReason) {
        guard state == .preparing(app) else { return }
        setState(.idle(lastStop: reason))
    }

    /// 字幕の本文（確定文・訳・認識途中の文）を消して表示側へ渡す。
    /// 本文は字幕の実行中だけ保持し、停止したら理由を問わず残さない。
    private func clearBoard() {
        board.reset(translatesSentences: board.translatesSentences)
        output?.present(board: board)
    }

    private func cancelWork() {
        runTask?.cancel()
        runTask = nil
        translationTasks.values.forEach { $0.cancel() }
        translationTasks.removeAll()
    }

    private func setState(_ newState: SessionState) {
        state = newState
        output?.present(state: newState)
    }
}
