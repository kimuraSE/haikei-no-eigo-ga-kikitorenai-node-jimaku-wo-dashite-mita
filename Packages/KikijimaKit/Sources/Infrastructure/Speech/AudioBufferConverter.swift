@preconcurrency import AVFoundation

/// Tap の音声を、音声認識が受け付ける形式に変換する（design D7）。
/// 1 本のストリームを順に変換する前提で、同じキューからだけ呼ぶ。
final class AudioBufferConverter: @unchecked Sendable {
    private let converter: AVAudioConverter
    private let outputFormat: AVAudioFormat

    init?(from inputFormat: AVAudioFormat, to outputFormat: AVAudioFormat) {
        guard let converter = AVAudioConverter(from: inputFormat, to: outputFormat) else { return nil }
        converter.downmix = true
        self.converter = converter
        self.outputFormat = outputFormat
    }

    /// 変換したバッファを返す。入力はこの呼び出しの間だけ使う。
    func convert(_ input: AVAudioPCMBuffer) -> AVAudioPCMBuffer? {
        guard input.frameLength > 0 else { return nil }
        let ratio = outputFormat.sampleRate / input.format.sampleRate
        let capacity = AVAudioFrameCount((Double(input.frameLength) * ratio).rounded(.up)) + 16
        guard let output = AVAudioPCMBuffer(pcmFormat: outputFormat, frameCapacity: capacity) else { return nil }

        let provider = SingleBufferProvider(input)
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            provider.next(inputStatus)
        }
        guard status != .error, output.frameLength > 0 else { return nil }
        return output
    }
}

/// 変換器に 1 回だけ入力を渡す。2 回目以降は「今はデータなし」を返し、変換器の内部状態を保つ。
private final class SingleBufferProvider: @unchecked Sendable {
    private var buffer: AVAudioPCMBuffer?

    init(_ buffer: AVAudioPCMBuffer) {
        self.buffer = buffer
    }

    func next(_ status: UnsafeMutablePointer<AVAudioConverterInputStatus>) -> AVAudioBuffer? {
        guard let buffer else {
            status.pointee = .noDataNow
            return nil
        }
        self.buffer = nil
        status.pointee = .haveData
        return buffer
    }
}
