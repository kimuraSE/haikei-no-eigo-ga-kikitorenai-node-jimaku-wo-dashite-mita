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

/// どこを押してもパネルごとドラッグで動かせるホスティングビュー（design D4）。
private final class DraggableHostingView<Content: View>: NSHostingView<Content> {
    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// 字幕パネルの表示・高さ・位置の保存と復元を受け持つ（タスク 7.2）。
@MainActor
public final class OverlayController: NSObject, NSWindowDelegate {
    private let viewModel: SubtitleViewModel
    private let commands: CaptionCommands
    private let panel = OverlayPanel()
    private let hostingView: DraggableHostingView<SubtitleView>
    private var isPositioningProgrammatically = false
    private var saveMoveTask: Task<Void, Never>?

    public init(viewModel: SubtitleViewModel, commands: CaptionCommands) {
        self.viewModel = viewModel
        self.commands = commands
        self.hostingView = DraggableHostingView(rootView: SubtitleView(viewModel: viewModel))
        super.init()
        panel.delegate = self
        panel.contentView = hostingView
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

    /// 字幕の高さの上限（最大 5 行ぶん）。
    private static let maxHeight: CGFloat = 230

    /// 字幕の最大の大きさ: メイン画面の幅の 60%（design の Open Questions）、高さは上限まで。
    /// 保存位置の妥当性はこの大きさで判定する（design D3）。
    private func overlaySize(for screen: NSScreen) -> NSSize {
        let width = min(max(screen.visibleFrame.width * 0.6, 480), 1280)
        return NSSize(width: width.rounded(), height: Self.maxHeight)
    }

    /// 今の中身に合わせた高さ。見えている箱の外でクリックを受け取らないようにする（design D3）。
    private func fittedHeight(width: CGFloat) -> CGFloat {
        // 今の表示内容で測るため、測定用のコントローラをその都度作る（行が変わったときだけ呼ばれる）。
        let measuring = NSHostingController(rootView: SubtitleView(viewModel: viewModel))
        let size = measuring.sizeThatFits(in: CGSize(width: width, height: Self.maxHeight))
        return min(max(CGFloat(size.height).rounded(.up), 1), Self.maxHeight)
    }

    private func placePanel() {
        guard let main = NSScreen.main ?? NSScreen.screens.first else { return }
        let size = overlaySize(for: main)
        let position = commands.resolveOverlayPosition(
            overlaySize: (Double(size.width), Double(size.height)),
            screens: NSScreen.screens.map { Self.rect($0.visibleFrame) },
            mainScreen: Self.rect(main.visibleFrame)
        )
        let height = fittedHeight(width: size.width)
        setFrameProgrammatically(NSRect(x: position.x, y: position.y, width: size.width, height: height))
    }

    /// 下端（左下の原点）を固定したまま、高さを中身に合わせる。
    private func fitHeightToContent() {
        let frame = panel.frame
        let height = fittedHeight(width: frame.width)
        guard abs(height - frame.height) >= 0.5 else { return }
        setFrameProgrammatically(NSRect(x: frame.minX, y: frame.minY, width: frame.width, height: height))
    }

    /// 位置の保存（windowDidMove）を起こさずに枠を変える。
    private func setFrameProgrammatically(_ frame: NSRect) {
        isPositioningProgrammatically = true
        panel.setFrame(frame, display: true)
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
            apply(isVisible: viewModel.isVisible, lines: viewModel.lines)
        } onChange: { [weak self] in
            Task { @MainActor in self?.observeViewModel() }
        }
    }

    private func apply(isVisible: Bool, lines: [SubtitleViewModel.Line]) {
        guard isVisible else {
            panel.orderOut(nil)
            return
        }
        fitHeightToContent()
        panel.orderFrontRegardless()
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
