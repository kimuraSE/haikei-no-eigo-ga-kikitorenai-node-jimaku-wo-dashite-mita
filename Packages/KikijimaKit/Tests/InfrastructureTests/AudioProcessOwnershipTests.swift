import Foundation
import Testing
@testable import Infrastructure

@Suite("バンドル ID の前方一致")
struct AudioProcessPrefixTests {
    @Test("本体と補助プロセスは本体アプリに属する", arguments: [
        ("com.google.Chrome", true),
        ("com.google.Chrome.helper", true),
        ("com.google.Chrome.helper.Renderer", true),
        ("com.google.ChromeCanary", false),
        ("com.brave.Browser.helper", false),
    ])
    func grouping(_ processBundleID: String, _ expected: Bool) {
        #expect(AudioProcessList.process(processBundleID, belongsTo: "com.google.Chrome") == expected)
    }
}

@Suite("音声プロセスの本体アプリの特定（design D1）")
struct AudioProcessOwnershipTests {
    private static let chrome = AudioProcessOwnership.App(pid: 100, bundleID: "com.google.Chrome", name: "Google Chrome")
    private static let safari = AudioProcessOwnership.App(pid: 200, bundleID: "com.apple.Safari", name: "Safari")
    private static let firefox = AudioProcessOwnership.App(pid: 300, bundleID: "org.mozilla.firefox", name: "Firefox")

    /// 責任プロセスと親プロセスを表で与えて規則を作る。
    private func ownership(
        responsible: [pid_t: pid_t] = [:],
        parent: [pid_t: pid_t] = [:]
    ) -> AudioProcessOwnership {
        AudioProcessOwnership(
            apps: [Self.chrome, Self.safari, Self.firefox],
            responsiblePID: { responsible[$0] },
            parentPID: { parent[$0] }
        )
    }

    @Test("Chromium の helper は前方一致で本体に属する")
    func chromiumHelper() {
        // 責任プロセスが別のアプリを指していても、前方一致を優先する。
        let rule = ownership(responsible: [101: 200])
        #expect(rule.owner(bundleID: "com.google.Chrome.helper", pid: 101) == Self.chrome)
    }

    @Test("WebKit の共有プロセスは責任プロセスの Safari に属する")
    func webKitGPUOfSafari() {
        let rule = ownership(responsible: [201: 200], parent: [201: 1])
        #expect(rule.owner(bundleID: "com.apple.WebKit.GPU", pid: 201) == Self.safari)
    }

    @Test("責任プロセスが通常のアプリでなければ、どのアプリにも属さない")
    func webKitGPUOfAgentApp() {
        // 900 は Dock に出ない常駐アプリ。親は launchd。
        let rule = ownership(responsible: [901: 900], parent: [901: 1, 900: 1])
        #expect(rule.owner(bundleID: "com.apple.WebKit.GPU", pid: 901) == nil)
    }

    @Test("責任プロセスが分からなくても、親をたどって本体に着く")
    func childOfFirefox() {
        // 責任を本体から外して起動された子プロセス（責任プロセスは自分自身）。
        let rule = ownership(responsible: [301: 301], parent: [301: 300])
        #expect(rule.owner(bundleID: "org.mozilla.plugincontainer", pid: 301) == Self.firefox)
    }

    @Test("親を何段かたどって本体に着く")
    func grandchild() {
        let rule = ownership(parent: [303: 302, 302: 300])
        #expect(rule.owner(bundleID: "org.mozilla.plugincontainer", pid: 303) == Self.firefox)
    }

    @Test("親が launchd だけなら、どのアプリにも属さない")
    func parentIsLaunchd() {
        let rule = ownership(parent: [500: 1])
        #expect(rule.owner(bundleID: "com.example.daemon", pid: 500) == nil)
    }

    @Test("親の連鎖が深すぎれば、上限で止まる")
    func tooDeep() {
        // 600 → 601 → … → 600 + 上限 の先に Chrome がある。
        let depth = pid_t(AudioProcessOwnership.maxParentDepth)
        var parent: [pid_t: pid_t] = [:]
        for pid in 600..<(600 + depth) { parent[pid] = pid + 1 }
        parent[600 + depth] = Self.chrome.pid
        let rule = ownership(parent: parent)
        #expect(rule.owner(bundleID: "com.example.deep", pid: 600) == nil)
    }

    @Test("親が自分自身を指していても止まる")
    func selfParent() {
        let rule = ownership(parent: [700: 700])
        #expect(rule.owner(bundleID: "com.example.loop", pid: 700) == nil)
    }
}
