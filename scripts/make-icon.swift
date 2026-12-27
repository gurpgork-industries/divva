// Redraws the app icon: swift scripts/make-icon.swift Divva/Assets.xcassets/AppIcon.appiconset
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
var images: [[String: String]] = []

func draw(_ pixels: Int) throws -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                  bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let unit = CGFloat(pixels) / 1024
    let tile = NSBezierPath(roundedRect: NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit),
                            xRadius: 185 * unit, yRadius: 185 * unit)
    NSGradient(starting: NSColor(red: 0.13, green: 0.16, blue: 0.24, alpha: 1),
               ending: NSColor(red: 0.24, green: 0.29, blue: 0.42, alpha: 1))!.draw(in: tile, angle: 90)
    for row in 0..<4 {
        for column in 0..<4 {
            let cell = NSRect(x: (222 + CGFloat(column) * 150) * unit, y: (222 + CGFloat(row) * 150) * unit,
                              width: 130 * unit, height: 130 * unit)
            let highlighted = column >= 1 && row >= 1 && column <= 2
            (highlighted ? NSColor(red: 0.29, green: 0.64, blue: 1, alpha: 1) : NSColor(white: 1, alpha: 0.2)).setFill()
            NSBezierPath(roundedRect: cell, xRadius: 26 * unit, yRadius: 26 * unit).fill()
        }
    }
    NSGraphicsContext.current?.flushGraphics()
    return bitmap.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(points)@\(scale)x.png"
        try draw(points * scale).write(to: folder.appendingPathComponent(name))
        images.append(["idiom": "mac", "size": "\(points)x\(points)", "scale": "\(scale)x", "filename": name])
    }
}
let contents: [String: Any] = ["images": images, "info": ["author": "xcode", "version": 1]]
try JSONSerialization.data(withJSONObject: contents, options: [.prettyPrinted, .sortedKeys])
    .write(to: folder.appendingPathComponent("Contents.json"))
