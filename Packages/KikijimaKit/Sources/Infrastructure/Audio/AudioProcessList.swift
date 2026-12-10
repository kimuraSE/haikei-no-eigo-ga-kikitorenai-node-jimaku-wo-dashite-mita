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

    /// バンドル ID の前方一致で、プロセスが本体アプリ（またはその補助プロセス）のものか。
    /// 例: `com.google.Chrome.helper` は `com.google.Chrome` に属する。
    static func process(_ processBundleID: String, belongsTo appBundleID: String) -> Bool {
        processBundleID == appBundleID || processBundleID.hasPrefix(appBundleID + ".")
    }

    /// 指定したアプリに属するプロセスのオブジェクト ID。一覧づくりと同じ規則で選ぶ（design D2）。
    static func objectIDs(of appBundleID: String) async -> [AudioObjectID] {
        let ownership = await AudioProcessOwnership.current()
        let processes = all().filter { ownership.owner(of: $0)?.bundleID == appBundleID }
        let summary = processes.map { "\($0.bundleID)(\($0.pid))" }.joined(separator: ", ")
        CaptureLog.logger.notice("\(appBundleID, privacy: .public) の取得対象: \(summary, privacy: .public)")
        return processes.map(\.objectID)
    }
}
