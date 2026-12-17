import AppKit

/// Colors for the letters used in the pixel art below. "." means transparent.
enum Palette {
    static let colors: [Character: NSColor] = [
        "O": NSColor(srgbRed: 0.96, green: 0.63, blue: 0.30, alpha: 1), // orange fur
        "S": NSColor(srgbRed: 0.78, green: 0.43, blue: 0.16, alpha: 1), // darker stripes
        "W": NSColor(srgbRed: 1.00, green: 0.95, blue: 0.88, alpha: 1), // white belly and muzzle
        "P": NSColor(srgbRed: 1.00, green: 0.60, blue: 0.70, alpha: 1), // pink nose
        "E": NSColor(srgbRed: 0.10, green: 0.10, blue: 0.12, alpha: 1), // open eyes
        "C": NSColor(srgbRed: 0.45, green: 0.24, blue: 0.08, alpha: 1), // closed eyes
        "H": NSColor(srgbRed: 1.00, green: 0.35, blue: 0.47, alpha: 1), // heart
    ]
}

/// One frame of pixel art. Each string is a row, top to bottom; each character is one pixel.
struct Sprite {
    let pixels: [[Character]]
    var width: Int { pixels.first?.count ?? 0 }
    var height: Int { pixels.count }

    init(_ rows: [String]) {
        // Pad short rows so every row has the same width.
        let w = rows.map(\.count).max() ?? 0
        pixels = rows.map { Array($0.padding(toLength: w, withPad: ".", startingAt: 0)) }
    }

    /// Draws the sprite with its bottom-left corner at `origin` (y grows upward).
    /// `flipped` mirrors it left-to-right, so the cat can face either way.
    func draw(at origin: CGPoint, pixelSize: CGFloat, flipped: Bool = false) {
        for (r, row) in pixels.enumerated() {
            let y = origin.y + CGFloat(height - 1 - r) * pixelSize
            for (c, ch) in row.enumerated() {
                guard let color = Palette.colors[ch] else { continue }
                let col = flipped ? width - 1 - c : c
                color.setFill()
                NSRect(x: origin.x + CGFloat(col) * pixelSize, y: y,
                       width: pixelSize, height: pixelSize).fill()
            }
        }
    }
}

/// All cat frames: a chonky orange tabby. Every cat frame is 12 rows tall and faces right.
enum Sprites {
    // Waddling: big round body, white belly, stubby legs, tail up.
    static let walk1 = Sprite([
        "..............O....O.",
        ".O............OO..OO.",
        "O.............OOOOOOO",
        "O....OSOOSOOOOOEOOOEO",
        ".O.OOOOOOOOOOOOOOPOOO",
        "..OOOOOOOOOOOOOWWWWWO",
        "..OOOOOOOOOOOOOOWWWO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        ".OOOWWWWWWWWWWWWWOOO.",
        ".OOOWWWWWWWWWWWWWOOO.",
        "..OOOWWWWWWWWWWWOOO..",
        "..OO..OO.....OO..OO..",
    ])

    static let walk2 = Sprite([
        "..............O....O.",
        "O.............OO..OO.",
        ".O............OOOOOOO",
        ".O...OSOOSOOOOOEOOOEO",
        ".O.OOOOOOOOOOOOOOPOOO",
        "..OOOOOOOOOOOOOWWWWWO",
        "..OOOOOOOOOOOOOOWWWO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        ".OOOWWWWWWWWWWWWWOOO.",
        ".OOOWWWWWWWWWWWWWOOO.",
        "..OOOWWWWWWWWWWWOOO..",
        "...OO.OO.....OO.OO...",
    ])

    // Sitting, facing you, tail curled on the ground.
    static let sit = Sprite([
        "......O.....O....",
        "......OO...OO....",
        "......OOOOOOO....",
        "......OEOOOEO....",
        "......OOOPOOO....",
        ".....OOWWWWWOO...",
        "....OOOOWWWOOOO..",
        "...OSOOOWWWOOOSO.",
        "...OOOOWWWWWOOOO.",
        "...OSOOWWWWWOOSO.",
        "O..OOOOWWWWWOOOO.",
        ".OOOOOWWOOWWOOOO.",
    ])

    static let sitBlink = Sprite([
        "......O.....O....",
        "......OO...OO....",
        "......OOOOOOO....",
        "......OCOOOCO....",
        "......OOOPOOO....",
        ".....OOWWWWWOO...",
        "....OOOOWWWOOOO..",
        "...OSOOOWWWOOOSO.",
        "...OOOOWWWWWOOOO.",
        "...OSOOWWWWWOOSO.",
        "O..OOOOWWWWWOOOO.",
        ".OOOOOWWOOWWOOOO.",
    ])

    // Purring: eyes squeezed shut, very content.
    static let purr = Sprite([
        "......O.....O....",
        "......OO...OO....",
        "......OOOOOOO....",
        "......OCCOCCO....",
        "......OOOPOOO....",
        ".....OOWWWWWOO...",
        "....OOOOWWWOOOO..",
        "...OSOOOWWWOOOSO.",
        "...OOOOWWWWWOOOO.",
        "...OSOOWWWWWOOSO.",
        "O..OOOOWWWWWOOOO.",
        ".OOOOOWWOOWWOOOO.",
    ])

    // Grooming: paw up at the face, tongue out (groom1), then rubbing the face (groom2).
    static let groom1 = Sprite([
        "......O.....O....",
        "......OO...OO....",
        "......OOOOOOO....",
        "......OCCOCCO....",
        "......OOOPOOOWW..",
        ".....OOWWPWWOWW..",
        "....OOOOWWWOOWO..",
        "...OSOOOWWWOOOSO.",
        "...OOOOWWWWWOOOO.",
        "...OSOOWWWWWOOSO.",
        "O..OOOOWWWWWOOOO.",
        ".OOOOOWWOOOOOOOO.",
    ])

    static let groom2 = Sprite([
        "......O.....O....",
        "......OO...OO....",
        "......OOOOOOOWW..",
        "......OCCOCCOWW..",
        "......OOOPOOOWO..",
        ".....OOWWWWWOWO..",
        "....OOOOWWWOOO...",
        "...OSOOOWWWOOOSO.",
        "...OOOOWWWWWOOOO.",
        "...OSOOWWWWWOOSO.",
        "O..OOOOWWWWWOOOO.",
        ".OOOOOWWOOOOOOOO.",
    ])

    // Sleeping: a big orange loaf with the tail wrapped round.
    static let sleep1 = Sprite([
        ".....................",
        ".....................",
        ".....................",
        ".....................",
        "..............O....O.",
        "..............OOOOOOO",
        ".....OSOOSOOOOOCCOCCO",
        "...OOOOOOOOOOOOOOPOOO",
        "..OOOOOOOOOOOOOOOOOO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        "..SOSOSOOOOOOOOOOOO..",
    ])

    // Same loaf, one pixel taller: breathing in.
    static let sleep2 = Sprite([
        ".....................",
        ".....................",
        ".....................",
        "..............O....O.",
        "..............OOOOOOO",
        ".....OSOOSOOOOOCCOCCO",
        "...OOOOOOOOOOOOOOPOOO",
        "..OOOOOOOOOOOOOOOOOO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        ".OOOOOOOOOOOOOOOOOOO.",
        "..SOSOSOOOOOOOOOOOO..",
    ])

    static let heart = Sprite([
        ".HH.HH.",
        "HHHHHHH",
        "HHHHHHH",
        ".HHHHH.",
        "..HHH..",
        "...H...",
    ])

    static let all: [(String, Sprite)] = [
        ("walk1", walk1), ("walk2", walk2), ("sit", sit), ("sitBlink", sitBlink),
        ("purr", purr), ("groom1", groom1), ("groom2", groom2),
        ("sleep1", sleep1), ("sleep2", sleep2), ("heart", heart),
    ]
}

/// `TouchBarCat --snapshot out.png` draws every frame side by side into one image,
/// so the art can be checked without a Touch Bar.
enum Snapshot {
    static func run(outputPath: String) {
        let scale: CGFloat = 10, gap: CGFloat = 4
        let width = Sprites.all.reduce(gap) { $0 + CGFloat($1.1.width) + gap } * scale
        let height = (CGFloat(Sprites.all.map { $0.1.height }.max() ?? 0) + gap * 2) * scale
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(width), pixelsHigh: Int(height),
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.black.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        var x = gap * scale
        for (_, sprite) in Sprites.all {
            sprite.draw(at: CGPoint(x: x, y: gap * scale), pixelSize: scale)
            x += (CGFloat(sprite.width) + gap) * scale
        }
        NSGraphicsContext.restoreGraphicsState()

        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: outputPath))
        }
    }
}
