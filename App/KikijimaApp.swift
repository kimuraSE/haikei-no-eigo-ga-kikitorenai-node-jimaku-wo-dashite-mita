import AppKit
import SwiftUI
import UI

@main
struct KikijimaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private var container: AppContainer { AppContainer.shared }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent(menu: container.presenter.menu, commands: container.commands)
        } label: {
            MenuBarIcon(menu: container.presenter.menu)
        }

        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated {
            AppContainer.shared.launch()
        }
    }
}
