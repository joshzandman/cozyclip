import Foundation

public enum YouTubeURL {
    public static func normalize(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let candidate: String
        if trimmed.lowercased().hasPrefix("http://") || trimmed.lowercased().hasPrefix("https://") {
            candidate = trimmed
        } else {
            candidate = "https://\(trimmed)"
        }

        guard let url = URL(string: candidate), let host = url.host?.lowercased() else {
            return nil
        }

        let allowedHosts = [
            "youtube.com",
            "www.youtube.com",
            "m.youtube.com",
            "music.youtube.com",
            "youtu.be",
            "www.youtu.be",
            "youtube-nocookie.com",
            "www.youtube-nocookie.com"
        ]
        guard allowedHosts.contains(host) else { return nil }

        if host.contains("youtu.be") {
            let id = url.path.split(separator: "/").first.map(String.init) ?? ""
            return isVideoID(id) ? url : nil
        }

        if url.path.lowercased().hasPrefix("/shorts/") {
            let id = url.path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
            return isVideoID(id) ? url : nil
        }

        if url.path.lowercased().hasPrefix("/embed/") {
            let id = url.path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
            return isVideoID(id) ? url : nil
        }

        if url.path.lowercased().hasPrefix("/live/") {
            let id = url.path.split(separator: "/").dropFirst().first.map(String.init) ?? ""
            return isVideoID(id) ? url : nil
        }

        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let id = items.first(where: { $0.name == "v" })?.value, isVideoID(id) {
            return url
        }

        return nil
    }

    public static func isVideoID(_ value: String) -> Bool {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "_-"))
        return value.count == 11 && value.unicodeScalars.allSatisfy { allowed.contains($0) }
    }
}
