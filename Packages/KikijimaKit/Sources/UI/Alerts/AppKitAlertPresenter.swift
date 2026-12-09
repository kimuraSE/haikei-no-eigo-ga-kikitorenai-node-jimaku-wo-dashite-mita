import AppKit
import Presentation

/// NSAlert でダイアログを出す（タスク 7.5）。
@MainActor
public final class AppKitAlertPresenter: AlertPresenting {
    public init() {}

    public func confirm(_ content: ConfirmAlert) async -> Bool {
        // 呼び出し元の処理の途中でモーダルを回さないよう、次のターンで出す。
        await Task.yield()
        NSApplication.shared.activate()
        let alert = NSAlert()
        alert.messageText = content.title
        alert.informativeText = content.message
        alert.addButton(withTitle: content.confirmTitle)
        alert.addButton(withTitle: content.cancelTitle)
        return alert.runModal() == .alertFirstButtonReturn
    }

    public func inform(_ content: InfoAlert) {
        Task { @MainActor in
            NSApplication.shared.activate()
            let alert = NSAlert()
            alert.messageText = content.title
            alert.informativeText = content.message
            if let actionTitle = content.actionTitle {
                alert.addButton(withTitle: actionTitle)
            }
            alert.addButton(withTitle: "閉じる")
            let response = alert.runModal()
            if content.actionTitle != nil, response == .alertFirstButtonReturn, let url = content.actionURL {
                NSWorkspace.shared.open(url)
            }
        }
    }
}
