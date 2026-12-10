import AVFoundation
import CoreAudio
import Foundation

/// 指定したプロセス群の音声を取得する Core Audio Process Tap（タスク 6.2 / design D6）。
///
/// - Tap はミュートしない（ユーザーには元の音がそのまま聞こえる）。
/// - IOProc ブロックは専用のシリアルキューで呼ばれる。ハンドラ内では受け取ったバッファを
///   すぐに変換・コピーし、呼び出しの外へ持ち出さない（バッファはコールバック中だけ有効）。
final class ProcessTap: @unchecked Sendable {
    let format: AVAudioFormat

    private let tapID: AudioObjectID
    private let aggregateID: AudioObjectID
    private let queue = DispatchQueue(label: "app.kikijima.process-tap", qos: .userInitiated)
    private let lock = NSLock()
    private var ioProcID: AudioDeviceIOProcID?
    private var isDestroyed = false

    init(processes: [AudioObjectID]) throws {
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.uuid = UUID()
        description.name = "Kikijima"
        description.isPrivate = true
        description.muteBehavior = .unmuted

        var tapID = AudioObjectID(kAudioObjectUnknown)
        try checkStatus(AudioHardwareCreateProcessTap(description, &tapID), "AudioHardwareCreateProcessTap")

        do {
            var streamDescription = try tapID.readValue(kAudioTapPropertyFormat, initial: AudioStreamBasicDescription())
            guard let format = AVAudioFormat(streamDescription: &streamDescription) else {
                throw CoreAudioError(operation: "Tap の音声フォーマットの解釈", status: -1)
            }

            // 集約デバイスの基準は、アプリの音が実際に出る「既定の出力先」にする。
            // 警告音の出力先（DefaultSystemOutputDevice）は別の仮想デバイスのことがあり、
            // それが動いていないと IOProc が一度も呼ばれない。
            let outputDevice = try AudioObjectID.systemObject.readValue(
                kAudioHardwarePropertyDefaultOutputDevice,
                initial: AudioObjectID(kAudioObjectUnknown)
            )
            let outputUID = try outputDevice.readString(kAudioDevicePropertyDeviceUID)

            let aggregateDescription: [String: Any] = [
                kAudioAggregateDeviceNameKey: "Kikijima Tap",
                kAudioAggregateDeviceUIDKey: UUID().uuidString,
                kAudioAggregateDeviceMainSubDeviceKey: outputUID,
                kAudioAggregateDeviceIsPrivateKey: true,
                kAudioAggregateDeviceIsStackedKey: false,
                kAudioAggregateDeviceTapAutoStartKey: true,
                kAudioAggregateDeviceSubDeviceListKey: [
                    [kAudioSubDeviceUIDKey: outputUID],
                ],
                kAudioAggregateDeviceTapListKey: [
                    [
                        kAudioSubTapDriftCompensationKey: true,
                        kAudioSubTapUIDKey: description.uuid.uuidString,
                    ],
                ],
            ]
            var aggregateID = AudioObjectID(kAudioObjectUnknown)
            try checkStatus(
                AudioHardwareCreateAggregateDevice(aggregateDescription as CFDictionary, &aggregateID),
                "AudioHardwareCreateAggregateDevice"
            )

            self.format = format
            self.tapID = tapID
            self.aggregateID = aggregateID
        } catch {
            AudioHardwareDestroyProcessTap(tapID)
            throw error
        }
    }

    deinit {
        stop()
    }

    /// 取得を始める。`handler` は専用キューで、音声が届くたびに呼ばれる。
    func start(_ handler: @escaping @Sendable (AVAudioPCMBuffer) -> Void) throws {
        let format = self.format
        var procID: AudioDeviceIOProcID?
        try checkStatus(
            AudioDeviceCreateIOProcIDWithBlock(&procID, aggregateID, queue) { _, inputData, _, _, _ in
                guard let buffer = AVAudioPCMBuffer(pcmFormat: format, bufferListNoCopy: inputData, deallocator: nil) else {
                    return
                }
                handler(buffer)
            },
            "AudioDeviceCreateIOProcIDWithBlock"
        )
        lock.withLock { ioProcID = procID }
        try checkStatus(AudioDeviceStart(aggregateID, procID), "AudioDeviceStart")
    }

    /// 取得を止め、Tap と集約デバイスを破棄する。何度呼んでもよい。
    func stop() {
        lock.withLock {
            guard !isDestroyed else { return }
            isDestroyed = true
            if let ioProcID {
                AudioDeviceStop(aggregateID, ioProcID)
                AudioDeviceDestroyIOProcID(aggregateID, ioProcID)
                self.ioProcID = nil
            }
            AudioHardwareDestroyAggregateDevice(aggregateID)
            AudioHardwareDestroyProcessTap(tapID)
        }
    }
}
