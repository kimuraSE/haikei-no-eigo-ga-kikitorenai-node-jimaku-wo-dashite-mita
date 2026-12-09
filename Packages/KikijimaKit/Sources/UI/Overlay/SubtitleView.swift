import Presentation
import SwiftUI

/// 字幕オーバーレイの中身（タスク 7.1）。
/// 下寄せで行を並べ、新しい文ほど濃く表示する。編集モードでは枠と操作のヒントを出す。
struct SubtitleView: View {
    let viewModel: SubtitleViewModel

    var body: some View {
        ZStack(alignment: .bottom) {
            if !viewModel.isLocked {
                editingFrame
            }
            if !viewModel.lines.isEmpty {
                lines
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(.easeOut(duration: 0.15), value: viewModel.lines)
    }

    private var lines: some View {
        VStack(spacing: 3) {
            ForEach(viewModel.lines) { line in
                Text(line.text)
                    .font(font(for: line.kind))
                    .foregroundStyle(color(for: line.kind))
                    .opacity(line.isEmphasized ? 1 : 0.55)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(.black.opacity(0.62))
        )
        .padding(10)
    }

    private var editingFrame: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(.black.opacity(0.18))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(.white.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [8, 6]))
            )
            .overlay(alignment: .top) {
                Text(hint)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(.black.opacity(0.6)))
                    .padding(.top, 8)
            }
    }

    private var hint: String {
        if let shortcut = ShortcutBindings.toggleLockDescription {
            return "ドラッグで移動・\(shortcut) でロック"
        }
        return "ドラッグで移動・メニューからロック"
    }

    private func font(for kind: SubtitleViewModel.Line.Kind) -> Font {
        switch kind {
        case .english, .volatile, .sample: .system(size: 22, weight: .semibold)
        case .japanese, .translating: .system(size: 18, weight: .medium)
        }
    }

    private func color(for kind: SubtitleViewModel.Line.Kind) -> Color {
        switch kind {
        case .english, .volatile, .sample: .white
        case .japanese: Color(red: 1.0, green: 0.92, blue: 0.62)
        case .translating: .white.opacity(0.6)
        }
    }
}
