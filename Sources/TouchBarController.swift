import AppKit

/// Keeps the cat on the Touch Bar whichever app is in front.
///
/// macOS has no public way to do this: an app's Touch Bar normally shows only while
/// that app is active. Touch Bar utilities use private methods of NSTouchBar and
/// DFRFoundation instead. They are looked up by name at run time, so if a macOS
/// update removes them the app keeps running and only the Touch Bar part stops working.
final class TouchBarController: NSObject, NSTouchBarDelegate {
    static let catItemID = NSTouchBarItem.Identifier("local.touchbarcat.cat")
    static let trayItemID = NSTouchBarItem.Identifier("local.touchbarcat.tray")

    private let catView: CatView
    private let touchBar = NSTouchBar()
    private var trayItem: NSCustomTouchBarItem?

    init(catView: CatView) {
        self.catView = catView
        super.init()
        touchBar.delegate = self
        touchBar.defaultItemIdentifiers = [Self.catItemID]
    }

    func touchBar(_ touchBar: NSTouchBar,
                  makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == Self.catItemID else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        // Let the cat's strip stretch across all the room it is given.
        catView.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let width = catView.widthAnchor.constraint(equalToConstant: 1085)
        width.priority = .defaultLow
        width.isActive = true
        item.view = catView
        return item
    }

    /// Adds a 🐈 button to the Control Strip (the right end of the Touch Bar)
    /// and shows the cat across the Touch Bar.
    func install() {
        let tray = NSCustomTouchBarItem(identifier: Self.trayItemID)
        tray.view = NSButton(title: "🐈", target: self, action: #selector(present))
        trayItem = tray
        let added = callClassMethod(on: NSTouchBarItem.self, "addSystemTrayItem:", tray)
        log("Touch Bar: 🐈 Control Strip button \(added ? "added" : "NOT available on this macOS")")
        setControlStripPresence(true)
        present()
    }

    /// Shows the cat across the Touch Bar. Pressing ✕ on the Touch Bar hides it;
    /// the 🐈 button in the Control Strip brings it back.
    @objc func present() {
        let id = Self.trayItemID.rawValue as NSString
        // The method's name changed once; try the current name, then the old one.
        if callClassMethod(on: NSTouchBar.self, "presentSystemModalTouchBar:systemTrayItemIdentifier:", touchBar, id) {
            log("Touch Bar: cat shown")
        } else if callClassMethod(on: NSTouchBar.self, "presentSystemModalFunctionBar:systemTrayItemIdentifier:", touchBar, id) {
            log("Touch Bar: cat shown (older method)")
        } else {
            log("Touch Bar: could NOT show the cat: no way to do it on this macOS")
        }
    }

    /// Takes the cat and the 🐈 button off the Touch Bar (on quit).
    func remove() {
        if !callClassMethod(on: NSTouchBar.self, "dismissSystemModalTouchBar:", touchBar) {
            callClassMethod(on: NSTouchBar.self, "dismissSystemModalFunctionBar:", touchBar)
        }
        if let tray = trayItem {
            setControlStripPresence(false)
            callClassMethod(on: NSTouchBarItem.self, "removeSystemTrayItem:", tray)
        }
    }

    /// Calls a private class method by name if it exists. Returns false if it doesn't.
    @discardableResult
    private func callClassMethod(on cls: AnyClass, _ name: String, _ a: Any, _ b: Any? = nil) -> Bool {
        let target = cls as AnyObject
        let selector = NSSelectorFromString(name)
        guard target.responds(to: selector) else { return false }
        if let b {
            _ = target.perform(selector, with: a, with: b)
        } else {
            _ = target.perform(selector, with: a)
        }
        return true
    }

    /// Makes the 🐈 button visible in the Control Strip (DFRFoundation private function).
    private func setControlStripPresence(_ visible: Bool) {
        guard let lib = dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW),
              let symbol = dlsym(lib, "DFRElementSetControlStripPresenceForIdentifier") else { return }
        typealias SetPresence = @convention(c) (CFString, Bool) -> Void
        unsafeBitCast(symbol, to: SetPresence.self)(Self.trayItemID.rawValue as CFString, visible)
    }
}
