// Turns the logo into the app icon.
// Run from the project folder:  swift icon/make_icon.swift docs/logo.svg icon/AppIcon.icns
import AppKit

let args = CommandLine.arguments
guard args.count == 3, let logo = NSImage(contentsOfFile: args[1]) else {
    print("usage: swift icon/make_icon.swift <logo.svg> <out.icns>"); exit(1)
}

func bitmap(_ px: Int, _ draw: () -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// Draw the logo once at 8x its own 256-unit grid, so the cat's pixels meet exactly, then shrink that.
// Drawing the SVG straight at odd sizes leaves hairlines between the pixels.
let master = NSImage(size: NSSize(width: 2048, height: 2048))
master.addRepresentation(bitmap(2048) { logo.draw(in: NSRect(x: 0, y: 0, width: 2048, height: 2048)) })

let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon-\(getpid()).iconset")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: iconset) }

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = points * scale
        // Leave out the versions under 64 pixels: macOS puts those on a grey plate, but shrinks a bigger one cleanly.
        if px < 64 { continue }
        // Apple's icon grid: the tile is 824 of 1024 points, centered, with whole-pixel margins for sharp edges.
        let margin = Int((Double(px) * 100 / 1024).rounded())
        let side = px - 2 * margin
        let rep = bitmap(px) { master.draw(in: NSRect(x: margin, y: margin, width: side, height: side)) }
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!.write(to: iconset.appendingPathComponent(name))
    }
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", args[2]]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Made \(args[2])" : "iconutil failed")
exit(iconutil.terminationStatus)
