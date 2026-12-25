import Foundation

public struct MediaMetadata: Equatable, Sendable {
    public var id: String
    public var title: String
    public var duration: Double
    public var width: Int?
    public var height: Int?
    public var fps: Double?
    public var previewURL: URL?
    public var previewHeaders: [String: String]
    public var webpageURL: URL
    public var needsLocalPreview: Bool

    public init(
        id: String,
        title: String,
        duration: Double,
        width: Int?,
        height: Int?,
        fps: Double?,
        previewURL: URL?,
        previewHeaders: [String: String],
        webpageURL: URL,
        needsLocalPreview: Bool = false
    ) {
        self.id = id
        self.title = title
        self.duration = duration
        self.width = width
        self.height = height
        self.fps = fps
        self.previewURL = previewURL
        self.previewHeaders = previewHeaders
        self.webpageURL = webpageURL
        self.needsLocalPreview = needsLocalPreview
    }

    public var resolutionLabel: String {
        let heightLabel: String
        if let height, height > 0 {
            heightLabel = "\(height)p"
        } else {
            heightLabel = "HD"
        }

        if let fps, fps > 0 {
            let rounded = fps.rounded()
            if abs(fps - rounded) < 0.05 {
                return "\(heightLabel) · \(Int(rounded))fps"
            }
            return String(format: "%@ · %.2ffps", heightLabel, fps)
        }
        return heightLabel
    }
}

public enum MetadataParser {
    public static func parse(jsonData: Data, fallbackURL: URL) throws -> MediaMetadata {
        let object = try JSONSerialization.jsonObject(with: jsonData)
        guard let json = object as? [String: Any] else {
            throw CozyClipError.invalidMetadata("yt-dlp returned unexpected JSON.")
        }

        if let error = json["error"] as? String, !error.isEmpty {
            throw CozyClipError.invalidMetadata(error)
        }

        let id = (json["id"] as? String) ?? "video"
        let title = (json["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let duration = doubleValue(json["duration"]) ?? 0
        guard duration > 0 else {
            throw CozyClipError.invalidMetadata("Could not read the video duration.")
        }

        let webpage = (json["webpage_url"] as? String).flatMap(URL.init(string:)) ?? fallbackURL
        let topHeaders = stringDictionary(json["http_headers"])
        let formats = json["formats"] as? [[String: Any]] ?? []

        let preview = PreviewStreamSelector.select(from: formats, topHeaders: topHeaders)
        let width = intValue(json["width"]) ?? preview?.width
        let height = intValue(json["height"]) ?? preview?.height
        let fps = doubleValue(json["fps"]) ?? preview?.fps

        return MediaMetadata(
            id: id,
            title: (title?.isEmpty == false ? title! : "YouTube Video"),
            duration: duration,
            width: width,
            height: height,
            fps: fps,
            previewURL: preview?.url,
            previewHeaders: preview?.headers ?? PreviewStreamSelector.mergedHeaders(topHeaders),
            webpageURL: webpage,
            needsLocalPreview: preview == nil
        )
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

public enum CozyClipError: LocalizedError, Equatable {
    case invalidURL
    case missingTools(String)
    case invalidMetadata(String)
    case processFailed(String)
    case cancelled
    case exportFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Paste a valid YouTube link."
        case .missingTools(let message):
            return message
        case .invalidMetadata(let message):
            return message
        case .processFailed(let message):
            return message
        case .cancelled:
            return "Cancelled."
        case .exportFailed(let message):
            return message
        }
    }
}
