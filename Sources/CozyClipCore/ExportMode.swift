import Foundation

public enum AudioFormat: String, CaseIterable, Equatable, Sendable {
    case mp3
    case wav
    case m4a

    public var fileExtension: String { rawValue }

    public var displayName: String { rawValue.uppercased() }
}

public enum ExportMode: Equatable, Sendable {
    case videoMP4
    case audioOnly(AudioFormat)

    public var fileExtension: String {
        switch self {
        case .videoMP4:
            return "mp4"
        case .audioOnly(let format):
            return format.fileExtension
        }
    }

    public var displayName: String {
        switch self {
        case .videoMP4:
            return "MP4"
        case .audioOnly(let format):
            return format.displayName
        }
    }

    public var isAudioOnly: Bool {
        if case .audioOnly = self { return true }
        return false
    }
}
