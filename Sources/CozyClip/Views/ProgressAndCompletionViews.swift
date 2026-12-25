import CozyClipCore
import SwiftUI

struct ProgressStateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: "arrow.down.circle.fill")
                    .foregroundStyle(CozyTheme.terracotta)
                Text(model.exportProgress.status)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(CozyTheme.ink)
                    .lineLimit(2)
                Spacer()
                Text("\(Int((model.exportProgress.fraction * 100).rounded()))%")
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundStyle(CozyTheme.terracotta)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(CozyTheme.oatDeep)
                    Capsule()
                        .fill(CozyTheme.terracotta)
                        .frame(width: max(8, geo.size.width * model.exportProgress.fraction))
                }
            }
            .frame(height: 8)

            HStack {
                Text("\(Timecode.formatBadge(model.trim.start)) – \(Timecode.formatBadge(model.trim.end)) (\(Timecode.formatBadge(model.trim.duration)))")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(CozyTheme.inkSoft)
                Spacer()
                Text("Saving to \(model.destinationLabel)")
                    .font(.system(size: 11))
                    .foregroundStyle(CozyTheme.inkSoft)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct CompletionStateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(CozyTheme.sage)
                    .font(.system(size: 18))
                Text("Clip saved")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(CozyTheme.ink)
            }

            Text(model.completedFile?.lastPathComponent ?? "Your clip is ready.")
                .font(.system(size: 12))
                .foregroundStyle(CozyTheme.inkSoft)
                .lineLimit(2)

            HStack {
                Button("Back to trim") {
                    model.backToEditor()
                }
                .buttonStyle(SoftPillButtonStyle())

                Spacer()

                Button {
                    model.revealInFinder()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder")
                        Text("Reveal in Finder")
                    }
                }
                .buttonStyle(TerracottaButtonStyle(wide: true))
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
