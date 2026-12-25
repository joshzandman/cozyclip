import Foundation

public enum SpacebarGate {
    public static let spaceKeyCode: UInt16 = 49

    public static func shouldTogglePlayback(
        keyCode: UInt16,
        hasCommand: Bool,
        hasControl: Bool,
        hasOption: Bool,
        isEditingText: Bool,
        videoLoaded: Bool
    ) -> Bool {
        guard videoLoaded else { return false }
        guard keyCode == spaceKeyCode else { return false }
        guard !hasCommand, !hasControl, !hasOption else { return false }
        guard !isEditingText else { return false }
        return true
    }
}
