import Foundation
import Synchronization
@testable import Application
import Domain

/// 決まったイベント列を流す SpeechSource。終わり方を選べる。
final class FakeSpeechSource: SpeechSource {
    enum Ending: Sendable {
        case keepOpen
        case finish
        case fail(CaptionError)
    }

    private let events: [TranscriptEvent]
    private let ending: Ending
    private let requested = Mutex<[AudioApp]>([])
    private let terminated = Flag()

    init(_ events: [TranscriptEvent], ending: Ending = .keepOpen) {
        self.events = events
        self.ending = ending
    }

    var requestedApps: [AudioApp] { requested.withLock { $0 } }
    var wasTerminated: Bool { terminated.value }

    func transcripts(of app: AudioApp) -> AsyncThrowingStream<TranscriptEvent, any Error> {
        requested.withLock { $0.append(app) }
        let (stream, continuation) = AsyncThrowingStream<TranscriptEvent, any Error>.makeStream()
        continuation.onTermination = { [terminated] _ in terminated.set() }
        events.forEach { continuation.yield($0) }
        switch ending {
        case .keepOpen: break
        case .finish: continuation.finish()
        case .fail(let error): continuation.finish(throwing: error)
        }
        return stream
    }
}

final class Flag: Sendable {
    private let state = Mutex(false)
    var value: Bool { state.withLock { $0 } }
    func set() { state.withLock { $0 = true } }
}

/// 訳の返り方（成功・失敗・待たせる）を制御できる Translator。
actor FakeTranslator: Translator {
    struct Failure: Error {}

    private var gates: [String: CheckedContinuation<Void, Never>] = [:]
    private var heldTexts: Set<String>
    private let failing: Set<String>
    private(set) var requests: [String] = []

    init(holding: Set<String> = [], failing: Set<String> = []) {
        self.heldTexts = holding
        self.failing = failing
    }

    func translate(_ english: String) async throws -> String {
        requests.append(english)
        if heldTexts.contains(english) {
            await withCheckedContinuation { gates[english] = $0 }
        }
        if failing.contains(english) { throw Failure() }
        return "訳:\(english)"
    }

    /// 待たせている訳を返させる。
    func release(_ english: String) {
        heldTexts.remove(english)
        gates.removeValue(forKey: english)?.resume()
    }

    func isWaiting(_ english: String) -> Bool { gates[english] != nil }
}

final class FakeAssets: LanguageAssets {
    private let state: Mutex<(availability: [AssetKind: AssetAvailability], prepared: [AssetKind])>
    private let failingPrepare: Set<AssetKind>

    init(speech: AssetAvailability = .installed, translation: AssetAvailability = .installed, failingPrepare: Set<AssetKind> = []) {
        state = Mutex((availability: [.speech: speech, .translation: translation], prepared: []))
        self.failingPrepare = failingPrepare
    }

    var prepared: [AssetKind] { state.withLock { $0.prepared } }

    func availability(of kind: AssetKind) async -> AssetAvailability {
        state.withLock { $0.availability[kind] ?? .unsupported }
    }

    func prepare(_ kind: AssetKind) async throws {
        if failingPrepare.contains(kind) { throw FakeTranslator.Failure() }
        state.withLock {
            $0.prepared.append(kind)
            $0.availability[kind] = .installed
        }
    }
}

final class InMemorySettingsStore: SettingsStore {
    private let state: Mutex<(current: AppSettings, saves: Int)>

    init(_ settings: AppSettings = .default) {
        state = Mutex((current: settings, saves: 0))
    }

    var current: AppSettings { state.withLock { $0.current } }
    var saveCount: Int { state.withLock { $0.saves } }

    func load() -> AppSettings { current }

    func save(_ settings: AppSettings) {
        state.withLock {
            $0.current = settings
            $0.saves += 1
        }
    }
}

@MainActor
final class RecordingOutput: CaptionOutput, UserConsent {
    var boards: [SubtitleBoard] = []
    var states: [SessionState] = []
    var settings: [AppSettings] = []
    var consentAnswers: [AssetKind: Bool] = [:]
    var askedConsent: [AssetKind] = []

    func present(board: SubtitleBoard) { boards.append(board) }
    func present(state: SessionState) { states.append(state) }
    func present(settings: AppSettings) { self.settings.append(settings) }

    func confirmDownload(of kind: AssetKind) async -> Bool {
        askedConsent.append(kind)
        return consentAnswers[kind] ?? false
    }
}

/// 条件が満たされるまで待つ（非同期に届くイベントの処理待ち用）。
@MainActor
func waitUntil(
    timeout: Duration = .seconds(2),
    _ condition: @MainActor () async -> Bool
) async -> Bool {
    let clock = ContinuousClock()
    let deadline = clock.now + timeout
    while clock.now < deadline {
        if await condition() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return await condition()
}

let chrome = AudioApp(bundleID: "com.google.Chrome", name: "Google Chrome")

@MainActor
struct Harness {
    let source: FakeSpeechSource
    let translator: FakeTranslator
    let assets: FakeAssets
    let store: InMemorySettingsStore
    let output: RecordingOutput
    let preferences: Preferences
    let session: CaptionSession

    init(
        events: [TranscriptEvent] = [],
        ending: FakeSpeechSource.Ending = .keepOpen,
        translator: FakeTranslator = FakeTranslator(),
        assets: FakeAssets = FakeAssets(),
        settings: AppSettings = AppSettings(targetApp: chrome)
    ) {
        self.source = FakeSpeechSource(events, ending: ending)
        self.translator = translator
        self.assets = assets
        self.store = InMemorySettingsStore(settings)
        self.output = RecordingOutput()
        self.preferences = Preferences(store: store, output: output)
        self.session = CaptionSession(
            speechSource: source,
            translator: translator,
            assets: assets,
            preferences: preferences,
            output: output,
            consent: output
        )
    }
}
