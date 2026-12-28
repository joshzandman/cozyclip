import Foundation

public struct PreviewStream: Equatable, Sendable {
    public var url: URL
    public var headers: [String: String]
    public var width: Int?
    public var height: Int?
    public var fps: Double?
    public var formatID: String?
    public var isHLS: Bool

    public init(
        url: URL,
        headers: [String: String],
        width: Int?,
        height: Int?,
        fps: Double?,
        formatID: String?,
        isHLS: Bool
    ) {
        self.url = url
        self.headers = headers
        self.width = width
        self.height = height
        self.fps = fps
        self.formatID = formatID
        self.isHLS = isHLS
    }
}

public enum PreviewStreamSelector {
    public static let defaultHeaders: [String: String] = [
        "User-Agent": "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_0) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15",
        "Referer": "https://www.youtube.com/"
    ]

    public static func select(from formats: [[String: Any]], topHeaders: [String: String] = [:]) -> PreviewStream? {
        var choices: [(PreviewStream, Int)] = []

        for format in formats {
            guard let stream = compatibleStream(from: format, topHeaders: topHeaders) else { continue }
            choices.append((stream, score(format: format, stream: stream)))
        }

        return choices.max(by: { $0.1 < $1.1 })?.0
    }

    public static func isAVPlayerCompatible(
        ext: String,
        vcodec: String,
        acodec: String,
        protocolName: String
    ) -> Bool {
        let ext = ext.lowercased()
        let vcodec = vcodec.lowercased()
        let acodec = acodec.lowercased()
        let protocolName = protocolName.lowercased()

        let hasVideo = !vcodec.isEmpty && vcodec != "none" && vcodec != "null"
        let hasAudio = !acodec.isEmpty && acodec != "none" && acodec != "null"
        guard hasVideo, hasAudio else { return false }

        if isUnsupportedCodec(vcodec) || isUnsupportedCodec(acodec) {
            return false
        }

        let isHLS = protocolName.contains("m3u8") || ext == "m3u8"
        if isHLS {
            return isH264(vcodec) && isAAC(acodec)
        }

        let isMP4 = ext == "mp4" || ext == "m4v" || ext == "mov"
        return isMP4 && isH264(vcodec) && isAAC(acodec)
    }

    public static func mergedHeaders(_ headers: [String: String]) -> [String: String] {
        var result = defaultHeaders
        for (key, value) in headers where !value.isEmpty {
            result[key] = value
        }
        if result["Referer"] == nil {
            result["Referer"] = "https://www.youtube.com/"
        }

        // yt-dlp navigation headers can break AVPlayer media byte-range requests.
        let blocked = Set(["accept", "sec-fetch-mode", "sec-fetch-dest", "sec-fetch-site"])
        return result.filter { key, _ in
            !blocked.contains(key.lowercased())
        }
    }

    private static func compatibleStream(from format: [String: Any], topHeaders: [String: String]) -> PreviewStream? {
        guard let urlString = format["url"] as? String, let url = URL(string: urlString) else { return nil }
        let scheme = url.scheme?.lowercased() ?? ""
        guard scheme == "http" || scheme == "https" else { return nil }

        let ext = (format["ext"] as? String) ?? ""
        let vcodec = (format["vcodec"] as? String) ?? "none"
        let acodec = (format["acodec"] as? String) ?? "none"
        let proto = (format["protocol"] as? String) ?? ""
        guard isAVPlayerCompatible(ext: ext, vcodec: vcodec, acodec: acodec, protocolName: proto) else {
            return nil
        }

        let formatHeaders = stringDictionary(format["http_headers"])
        let headers = mergedHeaders(formatHeaders.merging(topHeaders) { current, _ in current })
        let isHLS = proto.lowercased().contains("m3u8") || ext.lowercased() == "m3u8"
        return PreviewStream(
            url: url,
            headers: headers,
            width: intValue(format["width"]),
            height: intValue(format["height"]),
            fps: doubleValue(format["fps"]),
            formatID: format["format_id"] as? String,
            isHLS: isHLS
        )
    }

    private static func score(format: [String: Any], stream: PreviewStream) -> Int {
        let height = stream.height ?? 0
        var score = 0
        if stream.formatID == "18" { score += 500 }
        if !stream.isHLS { score += 300 }
        if stream.isHLS { score += 180 }
        if height > 0 && height <= 720 { score += height }
        if height > 720 { score += 720 - min(height - 720, 400) }
        if (format["protocol"] as? String)?.lowercased().hasPrefix("http") == true { score += 40 }
        return score
    }

    private static func isH264(_ codec: String) -> Bool {
        codec.hasPrefix("avc1") || codec.hasPrefix("avc3") || codec.contains("h264") || codec == "avc"
    }

    private static func isAAC(_ codec: String) -> Bool {
        codec.hasPrefix("mp4a") || codec.contains("aac")
    }

    private static func isUnsupportedCodec(_ codec: String) -> Bool {
        let blocked = ["vp9", "vp8", "av01", "av1", "opus", "vorbis", "webm"]
        return blocked.contains { codec.contains($0) }
    }

    private static func doubleValue(_ value: Any?) -> Double? {
        if let number = value as? Double { return number }
        if let number = value as? Int { return Double(number) }
        if let number = value as? NSNumber { return number.doubleValue }
        if let string = value as? String { return Double(string) }
        return nil
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? Double { return Int(number.rounded()) }
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String, let number = Double(string) { return Int(number.rounded()) }
        return nil
    }

    private static func stringDictionary(_ value: Any?) -> [String: String] {
        guard let dict = value as? [String: Any] else { return [:] }
        var result: [String: String] = [:]
        for (key, raw) in dict {
            if let string = raw as? String {
                result[key] = string
            }
        }
        return result
    }
}
