import AppKit

/// The WHOOP numbers as menu bar text: "🐈 ◯ 5,214  ● 44%" (◯ is a small step ring).
/// Text uses the menu bar's own color, so it reads well in light and dark mode.
@MainActor
enum MenuBarSummary {
    static func title(for summary: WhoopSummary, stepGoal: Int) -> NSAttributedString {
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        // labelColor follows the menu bar: dark text on a light bar, light text on a dark one.
        let plain: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.labelColor]
        let text = NSMutableAttributedString(string: "🐈 ", attributes: plain)

        let ring = NSTextAttachment()
        ring.image = ringImage(steps: summary.steps ?? 0, goal: stepGoal)
        ring.bounds = NSRect(x: 0, y: -2.5, width: 14, height: 14)
        text.append(NSAttributedString(attachment: ring))

        text.append(NSAttributedString(string: " " + summary.stepsText + "  ", attributes: plain))
        text.append(NSAttributedString(string: "●", attributes: [.font: font, .foregroundColor: summary.zoneColor]))
        text.append(NSAttributedString(string: " " + summary.recoveryText, attributes: plain))
        return text
    }

    /// A 14-point step ring. Drawn when shown, so its faint track follows the menu bar's colors.
    static func ringImage(steps: Int, goal: Int) -> NSImage {
        NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            CatView.drawStepRing(in: rect, steps: steps, goal: goal, lineWidth: 2,
                                 track: NSColor.labelColor.withAlphaComponent(0.25), checkSize: 8)
            return true
        }
    }

    /// The line in the 🐈 menu: "5,214 of 7,500 steps · 💤 7h 36m · ⚡ 5.3".
    static func details(for summary: WhoopSummary, stepGoal: Int) -> String {
        let goal = NumberFormatter.localizedString(from: NSNumber(value: stepGoal), number: .decimal)
        return "\(summary.stepsText) of \(goal) steps  ·  💤 \(summary.sleepText)  ·  ⚡ \(summary.strainText)"
    }
}

extension WhoopSummary {
    var stepsText: String {
        steps.map { NumberFormatter.localizedString(from: NSNumber(value: $0), number: .decimal) } ?? "–"
    }
    var recoveryText: String { recovery.map { "\($0)%" } ?? "–" }
    var strainText: String { strain.map { String(format: "%.1f", $0) } ?? "–" }
    var sleepText: String {
        guard let millis = sleepMillis else { return "–" }
        let minutes = millis / 60_000
        return "\(minutes / 60)h \(String(format: "%02d", minutes % 60))m"
    }
    var zoneColor: NSColor {
        switch zone {
        case .green: return NSColor(srgbRed: 0.09, green: 0.85, blue: 0.45, alpha: 1)
        case .yellow: return NSColor(srgbRed: 1.00, green: 0.82, blue: 0.20, alpha: 1)
        case .red: return NSColor(srgbRed: 1.00, green: 0.30, blue: 0.30, alpha: 1)
        case nil: return .gray
        }
    }
}
