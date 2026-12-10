import AppKit
@preconcurrency import AVFoundation
import Application
import Domain
import OSLog
import Speech

/// Process Tap と SpeechAnalyzer を組み合わせた SpeechSource（タスク 6.3 / design D2・D7）。
/// 音声バッファはこの型の外に出さず、文字の出来事（TranscriptEvent）だけを流す。
public struct TapSpeechSource: SpeechSource {
    private let locale: Locale

    public init(locale: Locale = Locale(identifier: "en-US")) {
        self.locale = locale
    }

    public func transcripts(of app: AudioApp) -> AsyncThrowingStream<TranscriptEvent, any Error> {
        let (stream, continuation) = AsyncThrowingStream<TranscriptEvent, any Error>.makeStream()
        let locale = self.locale
        let task = Task.detached {
            do {
                try await Self.run(app: app, locale: locale, continuation: continuation)
                CaptureLog.logger.notice("字幕の音声入力が終わりました")
                continuation.finish()
            } catch is CancellationError {
                continuation.finish()
            } catch let error as CaptionError {
                CaptureLog.logger.error("字幕を停止しました: \(String(describing: error), privacy: .public)")
                continuation.finish(throwing: error)
            } catch {
                CaptureLog.logger.error("字幕を停止しました: \(String(describing: error), privacy: .public)")
                continuation.finish(throwing: CaptionError.failed(String(describing: error)))
            }
        }
        continuation.onTermination = { _ in task.cancel() }
        return stream
    }

    private static func run(
        app: AudioApp,
        locale: Locale,
        continuation: AsyncThrowingStream<TranscriptEvent, any Error>.Continuation
    ) async throws {
        guard await AudioCapturePermission.ensure() != .denied else {
            throw CaptionError.permissionDenied
        }

        let processes = await AudioProcessList.objectIDs(of: app.bundleID)
        guard !processes.isEmpty else { throw CaptionError.sourceAppNotPlaying }

        guard let speechLocale = await SpeechTranscriber.supportedLocale(equivalentTo: locale) else {
            throw CaptionError.failed("この Mac では英語の音声認識を利用できません")
        }
        let transcriber = SpeechTranscriber(
            locale: speechLocale,
            transcriptionOptions: [],
            reportingOptions: [.volatileResults],
            attributeOptions: []
        )
        guard let analyzerFormat = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber]) else {
            throw CaptionError.failed("音声認識モデルを利用できません")
        }

        let tap = try ProcessTap(processes: processes)
        CaptureLog.logger.notice("Tap の形式: \(String(describing: tap.format), privacy: .public)")
        let meter = LevelMeter()
        guard let converter = AudioBufferConverter(from: tap.format, to: analyzerFormat) else {
            tap.stop()
            throw CaptionError.failed("音声フォーマットを変換できません")
        }

        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let (inputs, inputBuilder) = AsyncStream<AnalyzerInput>.makeStream(bufferingPolicy: .bufferingNewest(256))

        func cleanUp() async {
            tap.stop()
            inputBuilder.finish()
            await analyzer.cancelAndFinishNow()
        }

        do {
            try await analyzer.start(inputSequence: inputs)
            try tap.start { buffer in
                meter.record(buffer)
                if let converted = converter.convert(buffer) {
                    inputBuilder.yield(AnalyzerInput(buffer: converted))
                }
            }

            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    for try await result in transcriber.results {
                        let text = String(result.text.characters)
                        if result.isFinal {
                            CaptureLog.logger.notice("確定文: \(text.count) 文字")
                        }
                        continuation.yield(result.isFinal ? .finalized(text) : .volatile(text))
                    }
                }
                group.addTask {
                    await AppTermination.wait(for: app.bundleID)
                    throw CaptionError.sourceAppTerminated
                }
                try await group.next()
                group.cancelAll()
            }
        } catch {
            await cleanUp()
            throw error
        }
        await cleanUp()
    }
}

/// 対象アプリの終了を待つ。
enum AppTermination {
    static func wait(for bundleID: String) async {
        let stream = AsyncStream<Void> { continuation in
            let center = NSWorkspace.shared.notificationCenter
            let observer = center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: nil
            ) { notification in
                let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
                if app?.bundleIdentifier == bundleID {
                    continuation.yield()
                    continuation.finish()
                }
            }
            let token = ObserverToken(observer)
            continuation.onTermination = { _ in center.removeObserver(token.observer) }
            if NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty {
                continuation.yield()
                continuation.finish()
            }
        }
        for await _ in stream { return }
    }
}

private final class ObserverToken: @unchecked Sendable {
    let observer: any NSObjectProtocol

    init(_ observer: any NSObjectProtocol) {
        self.observer = observer
    }
}

/// 取得の状況を残すログ（`log show --predicate 'subsystem == "app.kikijima"'` で見る）。
enum CaptureLog {
    static let logger = Logger(subsystem: "app.kikijima", category: "capture")
}

/// 届いた音声の大きさを、約2秒ごとにデバッグログへ残す（`log stream --level debug` で見る）。Tap の専用キュー（直列）からだけ呼ぶ。
private final class LevelMeter: @unchecked Sendable {
    private var frames = 0
    private var peak: Float = 0

    func record(_ buffer: AVAudioPCMBuffer) {
        if let channels = buffer.floatChannelData {
            for channel in 0..<Int(buffer.format.channelCount) {
                for frame in 0..<Int(buffer.frameLength) {
                    peak = max(peak, abs(channels[channel][frame]))
                }
            }
        }
        frames += Int(buffer.frameLength)
        if Double(frames) >= buffer.format.sampleRate * 2 {
            CaptureLog.logger.debug("届いた音声: 最大振幅 \(self.peak, privacy: .public)")
            frames = 0
            peak = 0
        }
    }
}
