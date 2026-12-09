import CoreAudio
import Foundation

/// Core Audio が把握している、音声を扱うプロセス。
struct AudioProcess: Sendable {
    let objectID: AudioObjectID
    let pid: pid_t
    let bundleID: String
    let isRunningOutput: Bool
}

enum AudioProcessList {
    /// 音声を扱うプロセスをすべて返す。読めないプロセスは飛ばす。
    static func all() -> [AudioProcess] {
        let objectIDs = (try? AudioObjectID.systemObject.readObjectIDs(kAudioHardwarePropertyProcessObjectList)) ?? []
        return objectIDs.compactMap { id in
            guard let bundleID = try? id.readString(kAudioProcessPropertyBundleID), !bundleID.isEmpty else {
                return nil
            }
            let pid = (try? id.readValue(kAudioProcessPropertyPID, initial: pid_t(-1))) ?? -1
            let running = (try? id.readValue(kAudioProcessPropertyIsRunningOutput, initial: UInt32(0))) ?? 0
            return AudioProcess(objectID: id, pid: pid, bundleID: bundleID, isRunningOutput: running != 0)
        }
    }

    /// プロセスが、指定した本体アプリ（またはその補助プロセス）のものか（design D6）。
    /// 例: `com.google.Chrome.helper` は `com.google.Chrome` に属する。
    static func process(_ processBundleID: String, belongsTo appBundleID: String) -> Bool {
        processBundleID == appBundleID || processBundleID.hasPrefix(appBundleID + ".")
    }

    /// 指定したアプリに属するプロセスのオブジェクト ID。
    static func objectIDs(of appBundleID: String) -> [AudioObjectID] {
        all().filter { process($0.bundleID, belongsTo: appBundleID) }.map(\.objectID)
    }
}
