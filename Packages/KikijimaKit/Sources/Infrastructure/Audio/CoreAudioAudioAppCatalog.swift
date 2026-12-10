import Foundation
import Application
import Domain

/// Core Audio のプロセス一覧から、音声を出力中のアプリを返す。
/// 音声プロセスは `AudioProcessOwnership` の規則で本体アプリに束ねる。
public struct CoreAudioAudioAppCatalog: AudioAppCatalog {
    public init() {}

    public func appsPlayingAudio() async -> [AudioApp] {
        let playing = AudioProcessList.all().filter(\.isRunningOutput)
        guard !playing.isEmpty else { return [] }

        let ownership = await AudioProcessOwnership.current()
        let ownBundleID = Bundle.main.bundleIdentifier

        var apps: [String: AudioApp] = [:]
        for process in playing {
            guard let owner = ownership.owner(of: process), owner.bundleID != ownBundleID else { continue }
            apps[owner.bundleID] = AudioApp(bundleID: owner.bundleID, name: owner.name)
        }
        return Array(apps.values)
    }
}
