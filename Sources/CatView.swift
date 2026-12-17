import AppKit

/// Draws the cat on a black strip and passes touches and clicks to it.
/// The same class is used on the Touch Bar and in the preview window.
final class CatView: NSView {
    let cat: Cat
    let pixelSize: CGFloat = 2   // one sprite pixel = 2 points (the Touch Bar is 30 points tall)

    init(cat: Cat, frame: NSRect) {
        self.cat = cat
        super.init(frame: frame)
        allowedTouchTypes = [.direct]   // receive finger touches on the Touch Bar
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    var catWidth: CGFloat { CGFloat(cat.sprite.width) * pixelSize }

    /// WHOOP numbers shown at the left end of the bar (nil: nothing shown).
    var summary: WhoopSummary? { didSet { needsDisplay = true } }

    /// Black strip on the Touch Bar; see-through with a soft shadow when the cat walks on the desktop.
    var drawsBackground = true
    /// The WHOOP numbers at the left end (off for the desktop cat: they go in the menu bar there).
    var showsSummary = true

    /// Where the cat is right now, in this view's points (for clicks on the desktop cat).
    var catRect: NSRect {
        NSRect(x: catAreaStart + cat.x, y: pixelSize + cat.hopOffset,
               width: catWidth, height: CGFloat(cat.sprite.height) * pixelSize)
    }

    /// Daily step goal: the ring is full when today's steps reach it.
    var stepGoal = 7_500 { didSet { needsDisplay = true } }

    private static let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    private static let white: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
    private let ringDiameter: CGFloat = 20
    private let ringLineWidth: CGFloat = 3

    /// Room the WHOOP summary takes at the left end, including gaps; 0 when there is none.
    /// Layout, left to right: the step ring, the step count, then the numbers text.
    /// The cat walks in the space to the right of it.
    var summaryWidth: CGFloat {
        guard showsSummary, let text = summaryText(), let steps = stepsText() else { return 0 }
        return 6 + ringDiameter + 5 + ceil(steps.size().width) + 14 + ceil(text.size().width) + 12
    }

    /// How much of this strip can actually be seen. On the Touch Bar the strip can be
    /// wider than the space macOS shows it in (the ✕ button and the Control Strip take room),
    /// and anything past the edge of the window is cut off.
    var visibleWidth: CGFloat {
        guard let window else { return bounds.width }
        let leftEdgeInWindow = convert(NSPoint.zero, to: nil).x
        return max(0, min(bounds.width, window.frame.width - leftEdgeInWindow))
    }

    /// The cat's positions are measured from the end of the summary.
    private var catAreaStart: CGFloat { summaryWidth }

    /// Today's steps, e.g. "6,214".
    private func stepsText() -> NSAttributedString? {
        guard let summary else { return nil }
        let label = summary.steps.map { NumberFormatter.localizedString(from: NSNumber(value: $0), number: .decimal) } ?? "–"
        return NSAttributedString(string: label, attributes: Self.white)
    }

    /// The step ring: a faint full circle, with a bright arc for the steps done so far,
    /// starting at 12 o'clock and going clockwise. Green and a ✓ once the goal is reached.
    private func drawStepRing(in rect: NSRect) {
        Self.drawStepRing(in: rect, steps: summary?.steps ?? 0, goal: stepGoal, lineWidth: ringLineWidth,
                          track: NSColor.white.withAlphaComponent(0.18), checkSize: 10)
    }

    static func drawStepRing(in rect: NSRect, steps: Int, goal stepGoal: Int, lineWidth ringLineWidth: CGFloat,
                             track trackColor: NSColor, checkSize: CGFloat) {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = (rect.width - ringLineWidth) / 2

        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = ringLineWidth
        trackColor.setStroke()
        track.stroke()

        let reached = stepGoal > 0 && steps >= stepGoal
        if steps > 0 && stepGoal > 0 {
            let progress = min(1, CGFloat(steps) / CGFloat(stepGoal))
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius,
                          startAngle: 90, endAngle: 90 - 360 * progress, clockwise: true)
            arc.lineWidth = ringLineWidth
            arc.lineCapStyle = .round
            (reached ? Self.green : NSColor(srgbRed: 0.30, green: 0.75, blue: 1.0, alpha: 1)).setStroke()
            arc.stroke()
        }

        if reached {
            let check = NSAttributedString(string: "✓", attributes: [
                .font: NSFont.boldSystemFont(ofSize: checkSize), .foregroundColor: Self.green])
            let size = check.size()
            check.draw(at: CGPoint(x: center.x - size.width / 2, y: center.y - size.height / 2))
        }
    }

    static let green = NSColor(srgbRed: 0.09, green: 0.85, blue: 0.45, alpha: 1)

    /// e.g. "● 78%   💤 7h 12m   ⚡ 12.4". The dot is colored like WHOOP's recovery zones.
    private func summaryText() -> NSAttributedString? {
        guard let summary else { return nil }
        let font = Self.font
        let white = Self.white

        let dotColor: NSColor
        switch summary.zone {
        case .green: dotColor = NSColor(srgbRed: 0.09, green: 0.85, blue: 0.45, alpha: 1)
        case .yellow: dotColor = NSColor(srgbRed: 1.00, green: 0.82, blue: 0.20, alpha: 1)
        case .red: dotColor = NSColor(srgbRed: 1.00, green: 0.30, blue: 0.30, alpha: 1)
        case nil: dotColor = NSColor.gray
        }

        let text = NSMutableAttributedString(string: "●", attributes: [.font: font, .foregroundColor: dotColor])
        text.append(NSAttributedString(string: " " + (summary.recovery.map { "\($0)%" } ?? "–"), attributes: white))

        let sleep = summary.sleepMillis.map { millis -> String in
            let minutes = millis / 60_000
            return "\(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
        } ?? "–"
        text.append(NSAttributedString(string: "   💤 " + sleep, attributes: white))
        text.append(NSAttributedString(string: "   ⚡ " + (summary.strain.map { String(format: "%.1f", $0) } ?? "–"),
                                       attributes: white))
        return text
    }

    override func draw(_ dirtyRect: NSRect) {
        if drawsBackground {
            NSColor.black.setFill()
            bounds.fill()
        } else {
            // On the desktop: a soft shadow so the cat and its z's show on any wallpaper.
            NSGraphicsContext.current?.saveGraphicsState()
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.55)
            shadow.shadowBlurRadius = 2
            shadow.shadowOffset = NSSize(width: 0, height: -0.5)
            shadow.set()
        }
        defer { if !drawsBackground { NSGraphicsContext.current?.restoreGraphicsState() } }

        if showsSummary, let text = summaryText(), let stepsLabel = stepsText() {
            // Left to right: step ring, step count, numbers.
            var x: CGFloat = 6
            drawStepRing(in: NSRect(x: x, y: (bounds.height - ringDiameter) / 2,
                                    width: ringDiameter, height: ringDiameter))
            x += ringDiameter + 5

            let stepsSize = stepsLabel.size()
            stepsLabel.draw(at: CGPoint(x: x, y: ((bounds.height - stepsSize.height) / 2).rounded()))
            x += ceil(stepsSize.width) + 14

            let textSize = text.size()
            text.draw(at: CGPoint(x: x, y: ((bounds.height - textSize.height) / 2).rounded()))
        }

        let sprite = cat.sprite
        // While purring the whole cat vibrates by one point, left-right.
        let purrShake: CGFloat = cat.mode == .purring ? (cat.tick % 2 == 0 ? 1 : -1) : 0
        let origin = CGPoint(x: catAreaStart + cat.x.rounded() + purrShake, y: pixelSize + cat.hopOffset.rounded())
        sprite.draw(at: origin, pixelSize: pixelSize, flipped: !cat.facingRight)

        // Where the head is, for the z's and the heart.
        let headX = cat.facingRight ? origin.x + catWidth - 4 : origin.x + 4

        if cat.mode == .sleeping { drawZs(nearX: headX) }
        if cat.mode == .purring { drawPurr(besideCatAt: origin.x) }

        if cat.heartTicks > 0 {
            let heart = Sprites.heart
            let heartWidth = CGFloat(heart.width) * pixelSize
            let rise = CGFloat(18 - cat.heartTicks) * 0.5
            let hx = cat.facingRight ? headX + 4 : headX - 4 - heartWidth
            heart.draw(at: CGPoint(x: hx, y: 8 + rise), pixelSize: pixelSize)
        }
    }

    /// Two small z's that float up from the sleeping cat's head and fade out.
    private func drawZs(nearX x: CGFloat) {
        let cycle = 36
        for i in 0..<2 {
            let p = (cat.tick + i * cycle / 2) % cycle
            let t = CGFloat(p) / CGFloat(cycle)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.boldSystemFont(ofSize: 7 + 3 * t),
                .foregroundColor: NSColor.white.withAlphaComponent(1 - t),
            ]
            let zx = cat.facingRight ? x + 2 + 10 * t : x - 8 - 10 * t
            ("z" as NSString).draw(at: CGPoint(x: zx, y: 10 + 12 * t), withAttributes: attrs)
        }
    }

    /// A small "prr" that wobbles beside the cat, on the opposite side from the hearts.
    private func drawPurr(besideCatAt catX: CGFloat) {
        let wobble: CGFloat = (cat.tick / 3) % 2 == 0 ? 0 : 1
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.boldSystemFont(ofSize: 9),
            .foregroundColor: NSColor(srgbRed: 1.0, green: 0.85, blue: 0.65, alpha: 0.9),
        ]
        let text = "prr" as NSString
        let width = text.size(withAttributes: attrs).width
        let px = cat.facingRight ? catX - width - 3 : catX + catWidth + 3
        text.draw(at: CGPoint(x: px, y: 9 + wobble), withAttributes: attrs)
    }

    // MARK: - Fingers on the Touch Bar

    override func touchesBegan(with event: NSEvent) {
        for touch in event.touches(matching: .began, in: self) {
            cat.pointerDown(at: touch.location(in: self).x - catAreaStart, catWidth: catWidth)
        }
    }

    override func touchesMoved(with event: NSEvent) {
        for touch in event.touches(matching: .moved, in: self) {
            cat.pointerMoved(to: touch.location(in: self).x - catAreaStart)
        }
    }

    override func touchesEnded(with event: NSEvent) { cat.pointerUp() }
    override func touchesCancelled(with event: NSEvent) { cat.pointerUp() }

    // MARK: - Mouse in the preview window

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        cat.pointerDown(at: convert(event.locationInWindow, from: nil).x - catAreaStart, catWidth: catWidth)
    }

    override func mouseDragged(with event: NSEvent) {
        cat.pointerMoved(to: convert(event.locationInWindow, from: nil).x - catAreaStart)
    }

    override func mouseUp(with event: NSEvent) { cat.pointerUp() }
}
