import AppKit
import Observation
import Presentation
import SwiftUI

/// 最前面に浮かび、フォーカスを奪わない字幕パネル（design D9）。
final class OverlayPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        isMovable = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 編集モードでは、どこを押してもパネルごとドラッグで動かせるホスティングビュー。
private final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// 字幕パネルの表示・ロック・位置の保存と復元を受け持つ（タスク 7.2）。
@MainActor
public final class OverlayController: NSObject, NSWindowDelegate {
    private let viewModel: SubtitleViewModel
    private let commands: CaptionCommands
    private let panel = OverlayPanel()
    private var isPositioningProgrammatically = false
    private var saveMoveTask: Task<Void, Never>?

    public init(viewModel: SubtitleViewModel, commands: CaptionCommands) {
        self.viewModel = viewModel
        self.commands = commands
        super.init()
        panel.delegate = self
        panel.contentView = DraggableHostingView(rootView: SubtitleView(viewModel: viewModel))
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    /// 保存された位置（使えなければメイン画面の下端中央）に置き、状態の監視を始める。
    public func show() {
        placePanel()
        observeViewModel()
    }

    // MARK: - 配置

    /// 字幕の大きさ: メイン画面の幅の 60%（design の Open Questions）、高さは最大 5 行ぶん。
    private func overlaySize(for screen: NSScreen) -> NSSize {
        let width = min(max(screen.visibleFrame.width * 0.6, 480), 1280)
        return NSSize(width: width.rounded(), height: 230)
    }

    private func placePanel() {
        guard let main = NSScreen.main ?? NSScreen.screens.first else { return }
        let size = overlaySize(for: main)
        let position = commands.resolveOverlayPosition(
            overlaySize: (Double(size.width), Double(size.height)),
            screens: NSScreen.screens.map { Self.rect($0.visibleFrame) },
            mainScreen: Self.rect(main.visibleFrame)
        )
        isPositioningProgrammatically = true
        panel.setFrame(NSRect(x: position.x, y: position.y, width: size.width, height: size.height), display: true)
        isPositioningProgrammatically = false
    }

    @objc private func screensDidChange() {
        placePanel()
    }

    private static func rect(_ frame: NSRect) -> OverlayRect {
        OverlayRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.height)
    }

    // MARK: - 状態の反映

    private func observeViewModel() {
        withObservationTracking {
            apply(isLocked: viewModel.isLocked, isVisible: viewModel.isVisible)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeViewModel() }
        }
    }

    private func apply(isLocked: Bool, isVisible: Bool) {
        // ロック中はマウス操作をすべて下のウィンドウへ通す（クリック透過）。
        panel.ignoresMouseEvents = isLocked
        if isVisible {
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    // MARK: - NSWindowDelegate

    public func windowDidMove(_ notification: Notification) {
        guard !isPositioningProgrammatically else { return }
        let origin = panel.frame.origin
        saveMoveTask?.cancel()
        saveMoveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            self?.commands.moveOverlay(to: OverlayPosition(x: origin.x, y: origin.y))
        }
    }
}
