import AppKit
import Foundation

let outputDirectory = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : FileManager.default.currentDirectoryPath)

let iconset = outputDirectory.appendingPathComponent("AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let master = drawIcon(size: 1024)
guard let masterPNG = pngData(from: master) else {
    fputs("Failed to render master icon.\n", stderr)
    exit(1)
}
try masterPNG.write(to: outputDirectory.appendingPathComponent("AppIcon-1024.png"))

let slots: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in slots {
    let image = drawIcon(size: CGFloat(size))
    guard let data = pngData(from: image) else {
        fputs("Failed to render \(name)\n", stderr)
        exit(1)
    }
    try data.write(to: iconset.appendingPathComponent(name))
}

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let context = NSGraphicsContext.current?.cgContext else {
        image.unlockFocus()
        return image
    }

    context.setFillColor(NSColor.clear.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: size, height: size))

    let inset = size * 0.08
    let rect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let squircle = NSBezierPath(roundedRect: rect, xRadius: size * 0.22, yRadius: size * 0.22)

    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -size * 0.012), blur: size * 0.03, color: NSColor.black.withAlphaComponent(0.16).cgColor)
    NSColor(calibratedRed: 0xF6 / 255, green: 0xF1 / 255, blue: 0xE9 / 255, alpha: 1).setFill()
    squircle.fill()
    context.restoreGState()

    let inner = rect.insetBy(dx: size * 0.018, dy: size * 0.018)
    let innerPath = NSBezierPath(roundedRect: inner, xRadius: size * 0.20, yRadius: size * 0.20)
    NSColor(calibratedRed: 0xFA / 255, green: 0xF7 / 255, blue: 0xF2 / 255, alpha: 1).setFill()
    innerPath.fill()

    let clip = CGRect(
        x: size * 0.22,
        y: size * 0.34,
        width: size * 0.56,
        height: size * 0.40
    )
    let clipPath = NSBezierPath(roundedRect: clip, xRadius: size * 0.07, yRadius: size * 0.07)
    NSColor(calibratedRed: 0xD8 / 255, green: 0x6E / 255, blue: 0x4A / 255, alpha: 1).setFill()
    clipPath.fill()

    let holeW = size * 0.045
    let holeH = size * 0.055
    NSColor(calibratedRed: 0xFA / 255, green: 0xF7 / 255, blue: 0xF2 / 255, alpha: 1).setFill()
    for column in [clip.minX + size * 0.045, clip.maxX - size * 0.045 - holeW] {
        for row in 0..<4 {
            let y = clip.minY + size * 0.045 + CGFloat(row) * (holeH + size * 0.028)
            NSBezierPath(roundedRect: CGRect(x: column, y: y, width: holeW, height: holeH), xRadius: size * 0.012, yRadius: size * 0.012).fill()
        }
    }

    let play = NSBezierPath()
    let playCenter = CGPoint(x: clip.midX + size * 0.012, y: clip.midY)
    play.move(to: CGPoint(x: playCenter.x - size * 0.055, y: playCenter.y - size * 0.075))
    play.line(to: CGPoint(x: playCenter.x - size * 0.055, y: playCenter.y + size * 0.075))
    play.line(to: CGPoint(x: playCenter.x + size * 0.085, y: playCenter.y))
    play.close()
    NSColor(calibratedRed: 0xFA / 255, green: 0xF7 / 255, blue: 0xF2 / 255, alpha: 1).setFill()
    play.fill()

    let barY = size * 0.24
    let bar = NSBezierPath()
    bar.lineWidth = size * 0.028
    bar.lineCapStyle = .round
    bar.move(to: CGPoint(x: size * 0.30, y: barY))
    bar.line(to: CGPoint(x: size * 0.70, y: barY))
    NSColor(calibratedRed: 0x5A / 255, green: 0x9B / 255, blue: 0x82 / 255, alpha: 1).setStroke()
    bar.stroke()

    NSColor(calibratedRed: 0x5A / 255, green: 0x9B / 255, blue: 0x82 / 255, alpha: 1).setFill()
    let handle = size * 0.055
    NSBezierPath(ovalIn: CGRect(x: size * 0.30 - handle / 2, y: barY - handle / 2, width: handle, height: handle)).fill()
    NSBezierPath(ovalIn: CGRect(x: size * 0.70 - handle / 2, y: barY - handle / 2, width: handle, height: handle)).fill()

    image.unlockFocus()
    return image
}

func pngData(from image: NSImage) -> Data? {
    guard let tiff = image.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
    return rep.representation(using: .png, properties: [:])
}
