import CozyClipCore
import SwiftUI

struct EmptyStateView: View {
    @EnvironmentObject private var model: AppModel
    @FocusState private var urlFocused: Bool

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(CozyTheme.terracotta.opacity(0.12))
                        .frame(width: 46, height: 46)
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(CozyTheme.terracotta)
                }
                Text("Paste a YouTube link to trim & save")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(CozyTheme.ink)
                Text("Preview, set exact In and Out handles, add an optional fade to black, and save locally.")
                    .font(.system(size: 12))
                    .foregroundStyle(CozyTheme.inkSoft)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 320)

                HStack(spacing: 8) {
                    ForEach(["MP4", "MP3", "WAV", "M4A"], id: \.self) { label in
                        Text(label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(CozyTheme.inkSoft)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(CozyTheme.pill)
                            .clipShape(Capsule())
                    }
                }
                .padding(.top, 2)
            }
            .padding(.vertical, 22)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.2, dash: [6, 5]))
                    .foregroundStyle(CozyTheme.dash)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(CozyTheme.oat)
                    )
            )

            HStack(spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "link")
                        .foregroundStyle(CozyTheme.inkSoft)
                    TextField("https://youtube.com/watch?v=…", text: $model.urlText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                        .foregroundStyle(CozyTheme.ink)
                        .focused($urlFocused)
                        .onSubmit { model.fetch() }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(CozyTheme.border, lineWidth: 1)
                )

                Button(model.isFetching ? "Fetching…" : "Fetch") {
                    model.fetch()
                }
                .buttonStyle(TerracottaButtonStyle())
                .disabled(model.isFetching)
            }

            if let errorMessage = model.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(CozyTheme.terracottaDeep)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            FooterStatusView()
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .onAppear { urlFocused = true }
    }
}

struct FooterStatusView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(model.tools.isReady ? CozyTheme.sage : CozyTheme.terracotta)
                    .frame(width: 7, height: 7)
                Text(model.tools.statusText)
                    .font(.system(size: 11))
                    .foregroundStyle(CozyTheme.inkSoft)
            }
            Spacer()
            Text("Local · Saves to \(model.destinationLabel)")
                .font(.system(size: 11))
                .foregroundStyle(CozyTheme.inkSoft)
        }
    }
}
