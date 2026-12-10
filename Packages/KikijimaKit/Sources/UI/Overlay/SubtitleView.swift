import Presentation
import SwiftUI

/// 字幕オーバーレイの中身（タスク 7.1）。
/// 下寄せで行を並べ、新しい文ほど濃く表示する。パネルの高さは中身に合わせる（design D3）。
struct SubtitleView: View {
    let viewModel: SubtitleViewModel

    var body: some View {
        lines
            .frame(maxWidth: .infinity, alignment: .bottom)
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

    private func font(for kind: SubtitleViewModel.Line.Kind) -> Font {
        switch kind {
        case .english, .volatile: .system(size: 22, weight: .semibold)
        case .waiting: .system(size: 18, weight: .medium)
        case .japanese, .translating: .system(size: 18, weight: .medium)
        }
    }

    private func color(for kind: SubtitleViewModel.Line.Kind) -> Color {
        switch kind {
        case .english, .volatile: .white
        case .waiting: .white.opacity(0.75)
        case .japanese: Color(red: 1.0, green: 0.92, blue: 0.62)
        case .translating: .white.opacity(0.6)
        }
    }
}
