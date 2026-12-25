import CozyClipCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            CozyTheme.cream.ignoresSafeArea()
            VStack(spacing: 0) {
                TitleBarView()
                Group {
                    switch model.phase {
                    case .empty, .fetching:
                        EmptyStateView()
                    case .loaded:
                        LoadedStateView()
                    case .exporting:
                        ProgressStateView()
                    case .completed:
                        CompletionStateView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(width: model.windowSize.width, height: model.windowSize.height)
        .background(WindowConfigurator(size: model.windowSize, title: model.windowTitle))
        .onAppear { model.refreshTools() }
    }
}

struct TitleBarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ZStack {
            HStack {
                Spacer().frame(width: 68)
                Spacer()
                if model.phase == .loaded {
                    Button("+ New Link") {
                        model.resetToEmpty()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                } else if model.phase == .exporting {
                    Button("Cancel") {
                        model.cancelExport()
                    }
                    .buttonStyle(SoftPillButtonStyle())
                }
            }
            .padding(.horizontal, 14)

            Text(titleText)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(CozyTheme.ink)
                .lineLimit(1)
                .padding(.horizontal, 120)
        }
        .frame(height: 38)
        .background(CozyTheme.oat)
        .background(WindowDragArea())
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(CozyTheme.border.opacity(0.7))
                .frame(height: 1)
        }
    }

    private var titleText: String {
        switch model.phase {
        case .loaded, .exporting, .completed:
            if let title = model.metadata?.title {
                return "CozyClip · \(title)"
            }
            return "CozyClip"
        default:
            return "CozyClip"
        }
    }
}

struct SoftPillButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(CozyTheme.ink)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(CozyTheme.oatDeep)
            .clipShape(Capsule())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct TerracottaButtonStyle: ButtonStyle {
    var wide = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, wide ? 16 : 14)
            .padding(.vertical, 8)
            .background(configuration.isPressed ? CozyTheme.terracottaDeep : CozyTheme.terracotta)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
