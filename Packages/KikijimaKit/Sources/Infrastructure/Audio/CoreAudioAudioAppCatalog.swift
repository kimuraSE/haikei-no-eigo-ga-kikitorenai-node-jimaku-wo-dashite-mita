import AppKit
import Application
import Domain

/// Core Audio のプロセス一覧から、音声を出力中のアプリを返す（タスク 6.1）。
/// 補助プロセスは、バンドル ID の前方一致で本体アプリに束ねる（design D6）。
public struct CoreAudioAudioAppCatalog: AudioAppCatalog {
    public init() {}

    public func appsPlayingAudio() async -> [AudioApp] {
        let playing = AudioProcessList.all().filter(\.isRunningOutput)
        guard !playing.isEmpty else { return [] }

        let ownBundleID = Bundle.main.bundleIdentifier
        let regularApps: [(bundleID: String, name: String)] = await MainActor.run {
            NSWorkspace.shared.runningApplications.compactMap { app in
                guard app.activationPolicy == .regular, let bundleID = app.bundleIdentifier else { return nil }
                return (bundleID, app.localizedName ?? bundleID)
            }
        }

        var apps: [String: AudioApp] = [:]
        for process in playing {
            // 最も長く一致する本体アプリを選ぶ（入れ子のバンドル ID への備え）。
            let owner = regularApps
                .filter { AudioProcessList.process(process.bundleID, belongsTo: $0.bundleID) }
                .max { $0.bundleID.count < $1.bundleID.count }
            guard let owner, owner.bundleID != ownBundleID else { continue }
            apps[owner.bundleID] = AudioApp(bundleID: owner.bundleID, name: owner.name)
        }
        return Array(apps.values)
    }
}
