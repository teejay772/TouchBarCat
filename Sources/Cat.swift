import Foundation

/// What the cat can choose to do on its own when its current activity runs out.
enum Activity { case walk, sit, sleep, groom }

/// The cat's state and behavior: a bubbly, chonky cat who cleans himself whenever
/// he has nothing else to do, and purrs when you hold a finger on him.
/// Knows nothing about drawing: the views ask it where the cat is and which frame
/// to show, and pass touches to it.
final class Cat {
    enum Mode { case walking, sitting, sleeping, grooming, hopping, chasing, purring }

    static let fps = 12.0

    private(set) var mode: Mode = .grooming
    private(set) var x: CGFloat = 40              // left edge of the cat, in points
    private(set) var facingRight = true
    private(set) var hopOffset: CGFloat = 0       // how high the cat is in a hop, in points
    private(set) var heartTicks = 0               // > 0 while a heart is showing
    private(set) var tick = 0                     // frames since launch

    private var ticksLeft = Int(4 * Cat.fps)      // frames left in the current activity
    private var hopTick = 0
    private var chaseTarget: CGFloat?
    private var ticksSinceTouch = 0

    /// Seconds since anyone last touched the cat.
    var idleSeconds: Double { Double(ticksSinceTouch) / Self.fps }

    /// The frame to draw right now.
    var sprite: Sprite {
        switch mode {
        case .walking:  return (tick / 4) % 2 == 0 ? Sprites.walk1 : Sprites.walk2   // slow waddle
        case .chasing:  return (tick / 2) % 2 == 0 ? Sprites.walk1 : Sprites.walk2
        case .hopping:  return Sprites.walk2
        case .sitting:  return tick % 40 < 2 ? Sprites.sitBlink : Sprites.sit
        case .purring:  return Sprites.purr
        case .grooming: return (tick / 4) % 2 == 0 ? Sprites.groom1 : Sprites.groom2
        case .sleeping: return (tick / 12) % 2 == 0 ? Sprites.sleep1 : Sprites.sleep2
        }
    }

    /// Advances the cat by one frame. Called `fps` times a second.
    func update(barWidth: CGFloat, catWidth: CGFloat) {
        tick += 1
        ticksSinceTouch += 1
        if heartTicks > 0 { heartTicks -= 1 }
        let maxX = max(0, barWidth - catWidth)

        switch mode {
        case .walking:
            // A chonk waddles: 1.5 points a frame.
            x += facingRight ? 1.5 : -1.5
            if x <= 0 { x = 0; facingRight = true }
            if x >= maxX { x = maxX; facingRight = false }
            // Bubbly: every so often a little happy skip mid-waddle.
            if Double.random(in: 0..<1) < 0.01 * bubbliness { hop(withHeart: false) }

        case .sitting:
            // Bubbly: the odd heart while he sits there being cute.
            if heartTicks == 0 && Double.random(in: 0..<1) < bubbliness / 150 { heartTicks = 18 }

        case .chasing:
            // Run toward the finger, then wait there until it lifts.
            if let target = chaseTarget {
                let dx = target - (x + catWidth / 2)
                if abs(dx) > 3 {
                    facingRight = dx > 0
                    x += (dx > 0 ? 1 : -1) * min(abs(dx), 5)
                }
            }
            x = min(max(x, 0), maxX)
            return

        case .purring:
            // Purrs for as long as the finger stays on him, with a fresh heart every second.
            if tick % 12 == 0 { heartTicks = 18 }
            return

        case .hopping:
            hopTick += 1
            hopOffset = CGFloat(sin(Double(hopTick) / 8 * .pi)) * 4
            if hopTick >= 8 {
                hopOffset = 0
                start(.sitting, seconds: 2)
            }
            return

        case .sleeping, .grooming:
            break
        }

        ticksLeft -= 1
        if ticksLeft <= 0 {
            switch chooseNextActivity(after: mode, idleSeconds: idleSeconds) {
            case .walk:
                facingRight = Bool.random()
                start(.walking, seconds: .random(in: 3...8))
            case .sit:
                start(.sitting, seconds: .random(in: 2...5))
            case .sleep:
                start(.sleeping, seconds: .random(in: 10...25))
            case .groom:
                start(.grooming, seconds: .random(in: 3...6))
            }
        }
    }

    // MARK: - Touches (a finger on the Touch Bar, or the mouse in the preview window)

    func pointerDown(at px: CGFloat, catWidth: CGFloat) {
        ticksSinceTouch = 0
        let touchedCat = px >= x - 8 && px <= x + catWidth + 8
        if mode == .sleeping {
            // Woken up: a sleepy-happy hop.
            hop(withHeart: true)
        } else if touchedCat {
            // Finger on the cat: he purrs until you let go.
            mode = .purring
            heartTicks = 18
        } else {
            // Tap somewhere else: the cat runs to your finger.
            chaseTarget = px
            mode = .chasing
        }
    }

    func pointerMoved(to px: CGFloat) {
        if mode == .chasing { chaseTarget = px }
    }

    func pointerUp() {
        switch mode {
        case .chasing:
            chaseTarget = nil
            start(.sitting, seconds: 3)
        case .purring:
            hop(withHeart: true)   // let go: a happy bounce
        default:
            break
        }
    }

    /// A happy hop with a heart, e.g. when you reach your step goal. A sleeping cat wakes up for it.
    func celebrate() {
        ticksSinceTouch = 0
        hop(withHeart: true)
    }

    private func hop(withHeart: Bool) {
        hopTick = 0
        if withHeart { heartTicks = 18 }
        mode = .hopping
    }

    private func start(_ newMode: Mode, seconds: Double) {
        mode = newMode
        ticksLeft = Int(seconds * Self.fps)
    }

    // MARK: - Personality

    /// Decides what the cat does next when its current activity runs out.
    /// `current` is what he was just doing; `idleSeconds` is how long since someone touched him.
    ///
    /// "Whenever he's not doing something, he's cleaning himself": grooming is his home base.
    /// After walking, sitting or a nap he always grooms; only after grooming does he pick
    /// something new, and the longer nobody plays with him, the more he naps.
    func chooseNextActivity(after current: Mode, idleSeconds: Double) -> Activity {
        guard current == .grooming else { return .groom }

        // Nap chance: 20 %, or 50 % once bored for a minute, scaled by today's sleepiness.
        let napChance = min(0.9, (idleSeconds > 60 ? 0.5 : 0.2) * sleepiness)
        if Double.random(in: 0..<1) < napChance { return .sleep }
        return Double.random(in: 0..<1) < 0.7 ? .walk : .sit   // mostly a waddle, sometimes a sit
    }

    // MARK: - Mood from WHOOP

    /// How often he does happy skips and hearts: 1 = normal, 2 = twice as often, 0.5 = half.
    var bubbliness = 1.0
    /// How likely he is to nap after grooming: 1 = normal, 2 = twice as likely.
    var sleepiness = 1.0

    /// Sets his mood from today's WHOOP recovery (0–100 %, or nil if there's none yet).
    /// Called each time new WHOOP numbers arrive.
    func setMood(recovery: Int?) {
        // TODO(human): set `bubbliness` and `sleepiness` from `recovery`.
    }
}
