import AppKit

/// For Macs without a Touch Bar: the cat walks along the top edge of the Dock (or along
/// the bottom of the screen when the Dock is hidden or on the side), in a see-through
/// window. Clicks go through to whatever is underneath, except on the cat itself.
@MainActor
final class DockCat {
    let view: CatView
    private let panel: NSPanel
    private let scale: CGFloat = 1.5   // a bit bigger than on the Touch Bar
    private var lastFrame = NSRect.zero

    init(cat: Cat) {
        view = CatView(cat: cat, frame: NSRect(x: 0, y: 0, width: 800, height: 45))
        view.drawsBackground = false
        view.showsSummary = false

        // A non-activating panel: clicking the cat doesn't pull focus from the app you're in.
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        // One layer above the Dock, on every Space (full-screen apps too), not in ⌘-Tab.
        panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        panel.contentView = view
        placeAboveDock()
    }

    var isVisible: Bool { panel.isVisible }
    func show() { placeAboveDock(); panel.orderFrontRegardless() }
    func hide() { panel.orderOut(nil) }

    /// Puts the strip just above the Dock on the main screen. Called every few seconds,
    /// because the Dock can change size or be hidden without telling other apps.
    func placeAboveDock() {
        guard let screen = NSScreen.screens.first else { return }
        let height = 30 * scale
        let frame = NSRect(x: screen.frame.minX, y: screen.visibleFrame.minY,
                           width: screen.frame.width, height: height)
        guard frame != lastFrame else { return }
        lastFrame = frame
        panel.setFrame(frame, display: false)
        view.frame = NSRect(origin: .zero, size: frame.size)
        // Same drawing code as the Touch Bar's 30-point strip, scaled up.
        view.setBoundsSize(NSSize(width: frame.width / scale, height: 30))
        log("desktop cat: walking above the Dock, \(Int(frame.width)) points wide at y \(Int(frame.minY))")
    }

    /// Lets clicks through everywhere except on the cat, and while the cat is being pressed.
    func updateClickThrough(catIsBusy: Bool) {
        guard panel.isVisible else { return }
        let point = view.convert(panel.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        let overCat = view.catRect.insetBy(dx: -3, dy: -3).contains(point)
        let ignore = !(catIsBusy || overCat)
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }
}
