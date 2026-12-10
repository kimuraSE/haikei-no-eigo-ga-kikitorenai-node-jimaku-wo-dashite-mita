import AppKit

/// 音声プロセスがどのアプリのものかを決める規則（design D1・D2）。
///
/// 前方一致 → 責任プロセス → 親プロセスの順に、Dock に出る通常のアプリを探す。
/// OS への問い合わせは関数として受け取るので、テストで任意のプロセス構成を再現できる。
struct AudioProcessOwnership: Sendable {
    /// Dock に出る通常のアプリ。
    struct App: Equatable, Sendable {
        let pid: pid_t
        let bundleID: String
        let name: String
    }

    /// 親プロセスをたどる深さの上限。
    static let maxParentDepth = 8

    let apps: [App]
    let responsiblePID: @Sendable (pid_t) -> pid_t?
    let parentPID: @Sendable (pid_t) -> pid_t?

    func owner(of process: AudioProcess) -> App? {
        owner(bundleID: process.bundleID, pid: process.pid)
    }

    func owner(bundleID: String, pid: pid_t) -> App? {
        // 1. バンドル ID の前方一致。最も長く一致するアプリを選ぶ（入れ子のバンドル ID への備え）。
        let matched = apps
            .filter { AudioProcessList.process(bundleID, belongsTo: $0.bundleID) }
            .max { $0.bundleID.count < $1.bundleID.count }
        if let matched { return matched }

        // 2. 責任プロセス（XPC サービスとして起動された共有プロセスは、ここでだけ決まる）。
        if let responsible = responsiblePID(pid), let app = app(pid: responsible) {
            return app
        }

        // 3. 親プロセスを launchd の手前までたどる。
        var current = pid
        for _ in 0..<Self.maxParentDepth {
            guard let parent = parentPID(current), parent > 1, parent != current else { return nil }
            if let app = app(pid: parent) { return app }
            current = parent
        }
        return nil
    }

    private func app(pid: pid_t) -> App? {
        apps.first { $0.pid == pid }
    }
}

extension AudioProcessOwnership {
    /// 今動いている通常のアプリと、OS への実際の問い合わせで作る。
    static func current() async -> AudioProcessOwnership {
        let apps: [App] = await MainActor.run {
            NSWorkspace.shared.runningApplications.compactMap { app in
                guard app.activationPolicy == .regular, let bundleID = app.bundleIdentifier else { return nil }
                return App(pid: app.processIdentifier, bundleID: bundleID, name: app.localizedName ?? bundleID)
            }
        }
        return AudioProcessOwnership(
            apps: apps,
            responsiblePID: ProcessRelations.responsiblePID,
            parentPID: ProcessRelations.parentPID
        )
    }
}

/// プロセスどうしの関係を OS に問い合わせる（design D3）。
enum ProcessRelations {
    private typealias ResponsibleFunction = @convention(c) (pid_t) -> pid_t

    // 公開 API がないため、システムの非公開関数を動的に引く。見つからなければ nil。
    private static let responsibleFunction: ResponsibleFunction? = {
        guard let symbol = dlsym(dlopen(nil, RTLD_NOW), "responsibility_get_pid_responsible_for_pid") else {
            return nil
        }
        return unsafeBitCast(symbol, to: ResponsibleFunction.self)
    }()

    /// そのプロセスの起動を引き起こしたアプリのプロセス。分からなければ nil。
    static func responsiblePID(_ pid: pid_t) -> pid_t? {
        guard let responsibleFunction else { return nil }
        let responsible = responsibleFunction(pid)
        return responsible > 0 ? responsible : nil
    }

    /// 親プロセス。分からなければ nil。
    static func parentPID(_ pid: pid_t) -> pid_t? {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { return nil }
        return pid_t(info.pbi_ppid)
    }
}
