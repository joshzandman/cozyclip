import CozyClipCore
import SwiftUI

struct LoadedStateView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        LoadedStateContent(player: model.player)
    }
}

private struct LoadedStateContent: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var player: PlayerController

    var body: some View {
        VStack(spacing: 12) {
            preview
            TimelineTicksView(duration: model.trim.mediaDuration)
            TrimTimelineView(player: player)
            formatRow
            saveRow
            if let errorMessage = model.errorMessage {
                Text(errorMessage)
                    .font(.system(size: 11))
                    .foregroundStyle(CozyTheme.terracottaDeep)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .onAppear { model.resignTextFocus() }
    }

    private var preview: some View {
        ZStack(alignment: .bottom) {
            PlayerSurface(player: player.player)
            if !player.isReady {
                VStack(spacing: 8) {
                    ProgressView()
                    Text(player.loadError ?? player.previewStatus)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.85))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
            }
            previewChrome
        }
        .aspectRatio(16 / 9, contentMode: .fit)
        .frame(maxHeight: 372)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(CozyTheme.border.opacity(0.5), lineWidth: 1)
        )
    }

    private var previewChrome: some View {
        HStack(spacing: 10) {
            Button {
                model.togglePlayback()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(CozyTheme.terracotta)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
            .buttonStyle(.plain)

            Text("\(Timecode.formatPlayer(player.currentTime)) / \(Timecode.formatPlayer(model.trim.mediaDuration))")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)

            Spacer()

            Text(model.metadata?.resolutionLabel ?? "HD")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.35))
                .clipShape(Capsule())

            Button {
                player.toggleMute()
            } label: {
                Image(systemName: player.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private var formatRow: some View {
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                segmentButton(title: "Video (MP4)", selected: !model.audioOnly) {
                    model.audioOnly = false
                }
                segmentButton(title: "Audio Only", selected: model.audioOnly) {
                    model.audioOnly = true
                }
            }
            .padding(3)
            .background(CozyTheme.oatDeep)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            HStack(spacing: 6) {
                ForEach(AudioFormat.allCases, id: \.self) { format in
                    Button(format.displayName) {
                        model.audioFormat = format
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(model.audioOnly && model.audioFormat == format ? CozyTheme.ink : CozyTheme.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(model.audioOnly && model.audioFormat == format ? Color.white : Color.clear)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule().stroke(model.audioOnly ? CozyTheme.border : Color.clear, lineWidth: 1)
                    )
                    .disabled(!model.audioOnly)
                    .opacity(model.audioOnly ? 1 : 0.45)
                }
            }

            Spacer()

            Toggle(isOn: $model.fade.enabled) {
                Text(model.audioOnly ? "Fade In & Out" : "Fade In & Out to Black")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(CozyTheme.ink)
            }
            .toggleStyle(SageToggleStyle())

            HStack(spacing: 4) {
                fadePill(0.5, "0.5s")
                fadePill(1.0, "1s")
                fadePill(2.0, "2s")
            }
            .opacity(model.fade.enabled ? 1 : 0.4)
            .disabled(!model.fade.enabled)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .cozyCard(radius: 14)
    }

    private var saveRow: some View {
        HStack {
            Button {
                model.chooseFolder()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "folder")
                    Text("Save to:")
                        .foregroundStyle(CozyTheme.inkSoft)
                    Text(model.destinationLabel)
                        .fontWeight(.semibold)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .font(.system(size: 12))
                .foregroundStyle(CozyTheme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(CozyTheme.border, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                model.downloadClip()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.down.to.line")
                    Text("Download Clip")
                }
            }
            .buttonStyle(TerracottaButtonStyle(wide: true))
        }
    }

    private func segmentButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(selected ? CozyTheme.ink : CozyTheme.inkSoft)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(selected ? Color.white : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func fadePill(_ value: Double, _ label: String) -> some View {
        Button(label) {
            model.fade.requestedDuration = value
        }
        .buttonStyle(.plain)
        .font(.system(size: 11, weight: .semibold))
        .foregroundStyle(abs(model.fade.requestedDuration - value) < 0.01 ? Color.white : CozyTheme.inkSoft)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(abs(model.fade.requestedDuration - value) < 0.01 ? CozyTheme.sage : CozyTheme.oatDeep)
        .clipShape(Capsule())
    }
}

struct SageToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.label
            Button {
                configuration.isOn.toggle()
            } label: {
                ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(configuration.isOn ? CozyTheme.sage : CozyTheme.oatDeep)
                        .frame(width: 36, height: 20)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 16, height: 16)
                        .padding(2)
                        .shadow(color: .black.opacity(0.12), radius: 1, y: 1)
                }
            }
            .buttonStyle(.plain)
        }
    }
}
