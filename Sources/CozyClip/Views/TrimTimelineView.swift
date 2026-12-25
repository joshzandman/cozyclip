import CozyClipCore
import SwiftUI

struct TrimTimelineView: View {
    @EnvironmentObject private var model: AppModel
    @ObservedObject var player: PlayerController
    @State private var dragMode: TimelineDragMode = .none

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let width = geo.size.width
                let duration = max(model.trim.mediaDuration, 0.001)
                ZStack(alignment: .leading) {
                    waveform(width: width, height: geo.size.height)
                    selectionOverlay(width: width, duration: duration)
                    playhead(width: width, duration: duration, height: geo.size.height)
                    handle(isIn: true, width: width, duration: duration, height: geo.size.height)
                    handle(isIn: false, width: width, duration: duration, height: geo.size.height)
                }
                .coordinateSpace(name: "trim-timeline")
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named("trim-timeline"))
                        .onChanged { value in
                            if dragMode == .none {
                                dragMode = hitTest(
                                    x: value.startLocation.x,
                                    width: width,
                                    duration: duration
                                )
                            }
                            let time = timeFor(x: value.location.x, width: width, duration: duration)
                            switch dragMode {
                            case .inHandle:
                                model.updateIn(time)
                            case .outHandle:
                                model.updateOut(time)
                            case .scrub, .none:
                                model.scrub(to: time)
                            }
                        }
                        .onEnded { _ in
                            dragMode = .none
                        }
                )
            }
            .frame(height: 54)

            HStack {
                badge(icon: "arrow.right.to.line", text: "In  \(Timecode.formatBadge(model.trim.start))", emphasized: false)
                badge(icon: "arrow.left.to.line", text: "Out  \(Timecode.formatBadge(model.trim.end))", emphasized: false)
                badge(icon: nil, text: "Duration  \(Timecode.formatBadge(model.trim.duration))", emphasized: true)
                Spacer()
                Text("Drag In / Out handles or scrub preview")
                    .font(.system(size: 11))
                    .foregroundStyle(CozyTheme.inkSoft)
            }
        }
    }

    private func waveform(width: CGFloat, height: CGFloat) -> some View {
        let bars = waveformHeights(count: 92)
        return HStack(alignment: .center, spacing: 2) {
            ForEach(Array(bars.enumerated()), id: \.offset) { _, value in
                Capsule()
                    .fill(CozyTheme.oatDeep)
                    .frame(maxWidth: .infinity)
                    .frame(height: max(8, height * value))
            }
        }
        .frame(width: width, height: height)
    }

    private func selectionOverlay(width: CGFloat, duration: Double) -> some View {
        let startX = CGFloat(model.trim.start / duration) * width
        let endX = CGFloat(model.trim.end / duration) * width
        return RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(CozyTheme.terracotta.opacity(0.18))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(CozyTheme.terracotta.opacity(0.85), lineWidth: 1.5)
            )
            .frame(width: max(8, endX - startX))
            .offset(x: startX)
    }

    private func playhead(width: CGFloat, duration: Double, height: CGFloat) -> some View {
        let x = CGFloat(player.currentTime / duration) * width
        return VStack(spacing: 0) {
            Circle()
                .fill(CozyTheme.ink)
                .frame(width: 8, height: 8)
            Rectangle()
                .fill(CozyTheme.ink)
                .frame(width: 1.5, height: height - 8)
        }
        .offset(x: x - 4)
        .allowsHitTesting(false)
    }

    private func handle(isIn: Bool, width: CGFloat, duration: Double, height: CGFloat) -> some View {
        let time = isIn ? model.trim.start : model.trim.end
        let x = CGFloat(time / duration) * width
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(CozyTheme.terracotta)
            .frame(width: 10, height: height - 6)
            .overlay(
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: 2, height: 16)
            )
            .offset(x: x - 5)
            .allowsHitTesting(false)
    }

    private func hitTest(x: CGFloat, width: CGFloat, duration: Double) -> TimelineDragMode {
        let inX = CGFloat(model.trim.start / duration) * width
        let outX = CGFloat(model.trim.end / duration) * width
        let inDistance = abs(x - inX)
        let outDistance = abs(x - outX)
        if inDistance <= 28 && inDistance <= outDistance {
            return .inHandle
        }
        if outDistance <= 28 {
            return .outHandle
        }
        return .scrub
    }

    private func badge(icon: String?, text: String, emphasized: Bool) -> some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(emphasized ? CozyTheme.terracottaDeep : CozyTheme.ink)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(emphasized ? CozyTheme.terracotta.opacity(0.12) : Color.white)
        .clipShape(Capsule())
        .overlay(
            Capsule().stroke(emphasized ? CozyTheme.terracotta.opacity(0.25) : CozyTheme.border, lineWidth: 1)
        )
    }

    private func timeFor(x: CGFloat, width: CGFloat, duration: Double) -> Double {
        let clamped = min(max(0, x), width)
        return duration * Double(clamped / max(width, 1))
    }

    private func waveformHeights(count: Int) -> [CGFloat] {
        let seed = model.metadata?.id ?? "cozy"
        var values: [CGFloat] = []
        var hash: UInt64 = 5381
        for scalar in seed.unicodeScalars {
            hash = ((hash << 5) &+ hash) &+ UInt64(scalar.value)
        }
        for index in 0..<count {
            hash = hash &* 1_103_515_245 &+ 12_345
            let unit = Double(hash % 1000) / 1000.0
            let envelope = 0.45 + 0.55 * sin(Double(index) / Double(count) * .pi)
            values.append(CGFloat(0.22 + unit * 0.7 * envelope))
        }
        return values
    }
}

struct TimelineTicksView: View {
    let duration: Double

    var body: some View {
        GeometryReader { geo in
            let ticks = tickValues()
            ZStack(alignment: .topLeading) {
                ForEach(ticks, id: \.self) { tick in
                    let x = CGFloat(tick / max(duration, 0.001)) * geo.size.width
                    Text(Timecode.formatTick(tick))
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(CozyTheme.inkSoft)
                        .position(x: min(max(16, x), geo.size.width - 16), y: 8)
                }
            }
        }
        .frame(height: 16)
    }

    private func tickValues() -> [Double] {
        guard duration > 0 else { return [0] }
        let count = 6
        return (0...count).map { duration * Double($0) / Double(count) }
    }
}

private enum TimelineDragMode {
    case none
    case inHandle
    case outHandle
    case scrub
}
