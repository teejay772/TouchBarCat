import AppKit
import IOKit
import ServiceManagement

/// Sets up the cat, the Touch Bar, the preview window, WHOOP and the 🐈 menu bar icon,
/// and runs the animation clock. Everything here runs on the main thread.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let cat = Cat()
    private var touchBarView: CatView!
    private var previewView: CatView!
    private var previewWindow: NSWindow!
    private var statusItem: NSStatusItem!
    private var touchBar: TouchBarController!
    private var timer: Timer?
    private let purr = PurrSound()
    private var purrMenuItem: NSMenuItem!

    // WHOOP
    private let whoop = Whoop()
    private var whoopTimer: Timer?
    private var whoopStatusItem: NSMenuItem!
    private var whoopConnectItem: NSMenuItem!
    private var whoopRefreshItem: NSMenuItem!
    private var whoopDisconnectItem: NSMenuItem!
    private var whoopStatus = "WHOOP: not connected"
    private var stepGoalItem: NSMenuItem!
    private var lastSteps: Int?
    private var lastLoggedWidth: CGFloat = -1

    // Desktop mode (Macs without a Touch Bar)
    private var dockCat: DockCat!
    private var dockCatMenuItem: NSMenuItem!
    private var menuBarSummaryItem: NSMenuItem!
    private var whoopDetailsItem: NSMenuItem!
    private var lastSummary: WhoopSummary?

    /// The cat walking above the Dock. On by default on Macs without a Touch Bar.
    private var dockCatOn: Bool {
        get { UserDefaults.standard.object(forKey: "dockCat") as? Bool ?? !Self.hasTouchBar }
        set { UserDefaults.standard.set(newValue, forKey: "dockCat") }
    }

    /// WHOOP numbers in the menu bar. On by default on Macs without a Touch Bar.
    private var menuBarSummaryOn: Bool {
        get { UserDefaults.standard.object(forKey: "menuBarSummary") as? Bool ?? !Self.hasTouchBar }
        set { UserDefaults.standard.set(newValue, forKey: "menuBarSummary") }
    }
    /// Points the cat can use on the Touch Bar beside the ✕ button and the Control Strip.
    static let touchBarRoom: CGFloat = 640

    /// Daily step goal, remembered between launches (7,500 by default).
    private var stepGoal: Int {
        get { (UserDefaults.standard.object(forKey: "stepGoal") as? Int) ?? 7_500 }
        set { UserDefaults.standard.set(newValue, forKey: "stepGoal") }
    }

    /// Purr sound on or off, remembered between launches (on by default).
    private var purrSoundOn: Bool {
        get { UserDefaults.standard.object(forKey: "purrSound") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "purrSound") }
    }

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        log("Touch Bar Cat \(Self.version) started on macOS \(ProcessInfo.processInfo.operatingSystemVersionString);"
            + " Touch Bar hardware: \(Self.hasTouchBar ? "yes" : "no")")
        setUpEditMenu()
        let strip = NSRect(x: 0, y: 0, width: 1004, height: 30)
        touchBarView = CatView(cat: cat, frame: strip)
        previewView = CatView(cat: cat, frame: strip)
        touchBarView.stepGoal = stepGoal
        previewView.stepGoal = stepGoal

        touchBar = TouchBarController(catView: touchBarView)
        if Self.hasTouchBar { touchBar.install() }
        dockCat = DockCat(cat: cat)
        if dockCatOn { dockCat.show() }

        previewWindow = NSWindow(contentRect: strip, styleMask: [.titled, .closable],
                                 backing: .buffered, defer: false)
        previewWindow.title = "Touch Bar Cat (preview)"
        previewWindow.contentView = previewView
        previewWindow.isReleasedWhenClosed = false
        previewWindow.center()

        setUpMenuBarIcon()
        if CommandLine.arguments.contains("--preview") { showPreview() }

        let timer = Timer(timeInterval: 1 / Cat.fps, repeats: true) { [weak self] _ in self?.step() }
        RunLoop.main.add(timer, forMode: .common)   // keep animating while a menu is open
        self.timer = timer

        if whoop.isConnected { startWhoopUpdates() }
        updateWhoopMenu()
        turnOnOpenAtLoginFirstTime()

        // Until WHOOP is connected (setup time), open the settings window at launch.
        if !whoop.isConnected || CommandLine.arguments.contains("--settings") { showSettings() }
        if CommandLine.arguments.contains("--menu-selftest") { runMenuSelfTest() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        touchBar.remove()
    }

    /// One animation frame: move the cat, then redraw.
    private func step() {
        // Use the Touch Bar's width once the cat is showing there, else the preview's,
        // minus the room the WHOOP numbers take at the right end.
        let view: CatView = touchBarView.window != nil ? touchBarView
            : dockCat.isVisible ? dockCat.view : previewView
        var visible = view.visibleWidth
        // With the Control Strip showing, the cat gets about two thirds of the 1085-point
        // Touch Bar, minus the ✕ button. macOS doesn't tell the app that, so stay inside it.
        if view === touchBarView { visible = min(visible, Self.touchBarRoom) }
        if view === touchBarView, visible != lastLoggedWidth {
            lastLoggedWidth = visible
            log("Touch Bar strip: \(Int(view.bounds.width)) points wide, \(Int(visible)) visible")
        }
        cat.update(barWidth: visible - view.summaryWidth, catWidth: view.catWidth)
        purr.setPurring(purrSoundOn && cat.mode == .purring)
        if touchBarView.window != nil { touchBarView.needsDisplay = true }
        if previewWindow.isVisible { previewView.needsDisplay = true }
        if dockCat.isVisible {
            dockCat.view.needsDisplay = true
            dockCat.updateClickThrough(catIsBusy: cat.mode == .purring || cat.mode == .chasing)
            if cat.tick % 36 == 0 { dockCat.placeAboveDock() }   // every 3 seconds
        }
    }

    // MARK: - Menu

    /// ⌘X / ⌘C / ⌘V / ⌘A in text boxes only work through an Edit menu. A menu bar app has
    /// none by default, so pasting the WHOOP Client ID and Secret with ⌘V did nothing.
    /// This menu isn't visible (there's no Dock icon), but it makes the shortcuts work.
    private func setUpEditMenu() {
        let mainMenu = NSMenu()
        let editItem = NSMenuItem(title: "Edit", action: nil, keyEquivalent: "")
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        mainMenu.addItem(editItem)
        NSApp.mainMenu = mainMenu
    }

    private func setUpMenuBarIcon() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🐈"
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        // Shows which copy of the app is running.
        menu.addItem(withTitle: "Touch Bar Cat \(Self.version)", action: nil, keyEquivalent: "").isEnabled = false
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings Window…", action: #selector(showSettings), keyEquivalent: ",")
        menu.addItem(withTitle: "Show Cat on Touch Bar", action: #selector(showOnTouchBar), keyEquivalent: "")
            .isHidden = !Self.hasTouchBar
        dockCatMenuItem = menu.addItem(withTitle: "Cat Above the Dock", action: #selector(toggleDockCat), keyEquivalent: "")
        dockCatMenuItem.state = dockCatOn ? .on : .off
        menuBarSummaryItem = menu.addItem(withTitle: "WHOOP in Menu Bar", action: #selector(toggleMenuBarSummary), keyEquivalent: "")
        menuBarSummaryItem.state = menuBarSummaryOn ? .on : .off
        menu.addItem(withTitle: "Show Preview Window", action: #selector(showPreview), keyEquivalent: "")
        purrMenuItem = menu.addItem(withTitle: "Purr Sound", action: #selector(togglePurrSound), keyEquivalent: "")
        purrMenuItem.state = purrSoundOn ? .on : .off
        loginMenuItem = menu.addItem(withTitle: "Open at Login", action: #selector(toggleOpenAtLogin), keyEquivalent: "")

        menu.addItem(.separator())
        whoopStatusItem = menu.addItem(withTitle: whoopStatus, action: nil, keyEquivalent: "")
        whoopStatusItem.isEnabled = false
        whoopDetailsItem = menu.addItem(withTitle: "", action: nil, keyEquivalent: "")
        whoopDetailsItem.isEnabled = false
        whoopDetailsItem.isHidden = true
        whoopConnectItem = menu.addItem(withTitle: "Connect WHOOP…", action: #selector(connectWhoop), keyEquivalent: "")
        whoopRefreshItem = menu.addItem(withTitle: "Refresh WHOOP Now", action: #selector(refreshWhoop), keyEquivalent: "")
        whoopDisconnectItem = menu.addItem(withTitle: "Disconnect WHOOP", action: #selector(disconnectWhoop), keyEquivalent: "")
        stepGoalItem = menu.addItem(withTitle: stepGoalTitle, action: #selector(changeStepGoal), keyEquivalent: "")

        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Touch Bar Cat", action: #selector(quit), keyEquivalent: "q")
        for item in menu.items where item.action != nil { item.target = self }
        statusMenu = menu

        // The icon calls `statusIconClicked` first (so clicks are logged), which then opens the menu.
        statusItem.button?.target = self
        statusItem.button?.action = #selector(statusIconClicked)
        statusItem.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        log("menu bar icon ready: \(statusItem.button != nil ? "yes" : "NO BUTTON")")
    }

    private var statusMenu: NSMenu!

    @objc private func statusIconClicked() {
        log("🐈 icon clicked")
        // Attach the menu only for this click, so the icon keeps calling this method.
        statusItem.menu = statusMenu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpenedDuringTest = true
        log("🐈 menu opened")
    }

    /// `--menu-selftest`: clicks the 🐈 icon from code, checks the menu opens, then quits.
    private func runMenuSelfTest() {
        let menuOpened = { [weak self] in self?.menuOpenedDuringTest ?? false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self else { return }
            // The menu stays open (and blocks) until closed, so close it from a timer.
            let closer = Timer(timeInterval: 1, repeats: false) { _ in
                MainActor.assumeIsolated {
                    self.statusMenu.cancelTracking()
                    log(menuOpened() ? "SELFTEST PASSED: menu opened" : "SELFTEST FAILED: menu did not open")
                    exit(menuOpened() ? 0 : 1)
                }
            }
            RunLoop.main.add(closer, forMode: .common)
            self.statusItem.button?.performClick(nil)
            // If the click returned without tracking a menu, report now.
            if !menuOpened() {
                log("SELFTEST FAILED: menu did not open")
                exit(1)
            }
        }
    }
    private var menuOpenedDuringTest = false

    func menuDidClose(_ menu: NSMenu) {
        log("🐈 menu closed")
    }

    // MARK: - Settings window (works even if the menu bar icon doesn't)

    private var settingsWindow: NSWindow?
    private var settingsWhoopLabel: NSTextField?
    private var settingsConnectButton: NSButton?
    private var settingsRefreshButton: NSButton?
    private var settingsDisconnectButton: NSButton?
    private var settingsStepGoalButton: NSButton?
    private var settingsPurrCheckbox: NSButton?
    private var settingsLoginCheckbox: NSButton?
    private var loginMenuItem: NSMenuItem!

    /// Double-clicking the app while it's already running opens the settings window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        log("app opened again: showing the settings window")
        showSettings()
        return false
    }

    @objc private func showSettings() {
        if settingsWindow == nil { settingsWindow = makeSettingsWindow() }
        updateSettingsWindow()
        bringAppForward()
        settingsWindow?.collectionBehavior.insert(.moveToActiveSpace)
        settingsWindow?.makeKeyAndOrderFront(nil)
        settingsWindow?.orderFrontRegardless()
    }

    private func makeSettingsWindow() -> NSWindow {
        func button(_ title: String, _ action: Selector) -> NSButton {
            let button = NSButton(title: title, target: self, action: action)
            button.bezelStyle = .rounded
            return button
        }
        let title = NSTextField(labelWithString: "🐈 Touch Bar Cat \(Self.version)")
        title.font = .boldSystemFont(ofSize: 15)
        let whoopLabel = NSTextField(labelWithString: whoopStatus)
        whoopLabel.textColor = .secondaryLabelColor
        let connect = button("Connect WHOOP…", #selector(connectWhoop))
        let refresh = button("Refresh WHOOP Now", #selector(refreshWhoop))
        let disconnect = button("Disconnect WHOOP", #selector(disconnectWhoop))
        let goal = button(stepGoalTitle, #selector(changeStepGoal))
        let purrBox = NSButton(checkboxWithTitle: "Purr sound", target: self, action: #selector(togglePurrSound))
        let loginBox = NSButton(checkboxWithTitle: "Open at login", target: self, action: #selector(toggleOpenAtLogin))
        let showCat = button("Show Cat on Touch Bar", #selector(showOnTouchBar))
        showCat.isHidden = !Self.hasTouchBar
        let quitButton = button("Quit Touch Bar Cat", #selector(quit))

        let stack = NSStackView(views: [title, whoopLabel, connect, refresh, disconnect, goal, purrBox, loginBox, showCat, quitButton])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 24, bottom: 20, right: 24)
        stack.setCustomSpacing(18, after: whoopLabel)
        stack.setCustomSpacing(18, after: loginBox)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 340, height: 360),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "Touch Bar Cat"
        window.contentView = stack
        window.isReleasedWhenClosed = false
        window.center()

        settingsWhoopLabel = whoopLabel
        settingsConnectButton = connect
        settingsRefreshButton = refresh
        settingsDisconnectButton = disconnect
        settingsStepGoalButton = goal
        settingsPurrCheckbox = purrBox
        settingsLoginCheckbox = loginBox
        return window
    }

    private func updateSettingsWindow() {
        settingsWhoopLabel?.stringValue = whoopStatus
        settingsConnectButton?.isHidden = whoop.isConnected
        settingsRefreshButton?.isHidden = !whoop.isConnected
        settingsDisconnectButton?.isHidden = !whoop.isConnected
        settingsStepGoalButton?.title = stepGoalTitle
        settingsPurrCheckbox?.state = purrSoundOn ? .on : .off
        updateLoginItemUI()
    }

    @objc private func showOnTouchBar() { touchBar.present() }

    @objc private func showPreview() {
        bringAppForward()
        previewWindow.makeKeyAndOrderFront(nil)
    }

    @objc private func toggleDockCat() {
        dockCatOn.toggle()
        dockCatOn ? dockCat.show() : dockCat.hide()
        dockCatMenuItem.state = dockCatOn ? .on : .off
    }

    @objc private func toggleMenuBarSummary() {
        menuBarSummaryOn.toggle()
        menuBarSummaryItem.state = menuBarSummaryOn ? .on : .off
        updateMenuBarTitle()
    }

    /// "🐈" alone, or "🐈 ◯ 5,214  ● 44%" once WHOOP numbers are in and the option is on.
    private func updateMenuBarTitle() {
        guard let button = statusItem.button else { return }
        if menuBarSummaryOn, let summary = lastSummary {
            button.attributedTitle = MenuBarSummary.title(for: summary, stepGoal: stepGoal)
        } else {
            button.title = "🐈"
        }
        if let summary = lastSummary {
            whoopDetailsItem.title = MenuBarSummary.details(for: summary, stepGoal: stepGoal)
        }
        whoopDetailsItem.isHidden = lastSummary == nil
    }

    @objc private func togglePurrSound() {
        purrSoundOn.toggle()
        purrMenuItem.state = purrSoundOn ? .on : .off
        updateSettingsWindow()
    }

    @objc private func quit() { NSApp.terminate(nil) }

    // MARK: - WHOOP

    private func updateWhoopMenu() {
        whoopStatusItem.title = whoopStatus
        whoopConnectItem.isHidden = whoop.isConnected
        whoopRefreshItem.isHidden = !whoop.isConnected
        whoopDisconnectItem.isHidden = !whoop.isConnected
        updateSettingsWindow()
    }

    /// Asks for the Client ID and Client Secret from your WHOOP developer app, then logs in.
    @objc private func connectWhoop() {
        bringAppForward()
        let alert = NSAlert()
        alert.messageText = "Connect WHOOP"
        alert.informativeText = """
        1. On developer.whoop.com, create an app with the scopes read:recovery, read:cycles and read:sleep.
        2. Add this exact Redirect URL to it:  \(Whoop.redirectURI)
        3. Paste its Client ID and Client Secret below. They're kept in your Mac's Keychain.

        Your browser will then open WHOOP's login page so you can approve read access.
        """
        let idField = NSTextField(frame: NSRect(x: 0, y: 30, width: 320, height: 24))
        idField.placeholderString = "Client ID"
        let secretField = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
        secretField.placeholderString = "Client Secret"
        let fields = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 54))
        fields.addSubview(idField)
        fields.addSubview(secretField)
        alert.accessoryView = fields
        alert.addButton(withTitle: "Connect")
        alert.addButton(withTitle: "Cancel")
        alert.addButton(withTitle: "Open WHOOP Developer Site")
        alert.window.initialFirstResponder = idField

        switch runInFront(alert) {
        case .alertFirstButtonReturn:
            let id = idField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            let secret = secretField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !id.isEmpty, !secret.isEmpty else { return showWhoopError("Both the Client ID and the Client Secret are needed.") }
            whoopStatus = "WHOOP: waiting for you to log in…"
            updateWhoopMenu()
            Task {
                do {
                    try await whoop.connect(clientID: id, clientSecret: secret)
                    startWhoopUpdates()
                } catch {
                    whoopStatus = "WHOOP: not connected"
                    updateWhoopMenu()
                    showWhoopError(error.localizedDescription)
                }
            }
        case .alertThirdButtonReturn:
            NSWorkspace.shared.open(URL(string: "https://developer.whoop.com")!)
        default:
            break
        }
    }

    private var stepGoalTitle: String {
        "Step Goal: " + NumberFormatter.localizedString(from: NSNumber(value: stepGoal), number: .decimal) + "…"
    }

    @objc private func changeStepGoal() {
        bringAppForward()
        let alert = NSAlert()
        alert.messageText = "Daily Step Goal"
        alert.informativeText = "The step ring fills up as your WHOOP steps get closer to this number."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 160, height: 24))
        field.stringValue = String(stepGoal)
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        guard runInFront(alert) == .alertFirstButtonReturn else { return }

        // Accept "7500", "7,500" or "7.500".
        let digits = field.stringValue.filter(\.isNumber)
        guard let goal = Int(digits), (100...200_000).contains(goal) else {
            return showWhoopError("Please enter a step goal between 100 and 200,000.")
        }
        stepGoal = goal
        touchBarView.stepGoal = goal
        previewView.stepGoal = goal
        stepGoalItem.title = stepGoalTitle
        updateSettingsWindow()
        updateMenuBarTitle()
    }

    @objc private func refreshWhoop() {
        Task { await loadWhoopSummary() }
    }

    @objc private func disconnectWhoop() {
        Task {
            await whoop.disconnect()
            whoopTimer?.invalidate()
            touchBarView.summary = nil
            previewView.summary = nil
            lastSummary = nil
            updateMenuBarTitle()
            cat.setMood(recovery: nil)
            whoopStatus = "WHOOP: not connected"
            updateWhoopMenu()
        }
    }

    /// Loads the numbers now, then every 5 minutes (about 900 requests a day; WHOOP allows 10,000).
    private func startWhoopUpdates() {
        updateWhoopMenu()
        refreshWhoop()
        whoopTimer?.invalidate()
        let timer = Timer(timeInterval: 5 * 60, repeats: true) { [weak self] _ in self?.refreshWhoop() }
        RunLoop.main.add(timer, forMode: .common)
        whoopTimer = timer
    }

    private func loadWhoopSummary() async {
        guard whoop.isConnected else { return }
        do {
            let summary = try await whoop.fetchSummary()
            // Just reached the step goal since the last refresh? The cat celebrates (once).
            if let steps = summary.steps, let before = lastSteps, before < stepGoal, steps >= stepGoal {
                cat.celebrate()
            }
            lastSteps = summary.steps
            touchBarView.summary = summary
            previewView.summary = summary
            lastSummary = summary
            updateMenuBarTitle()
            cat.setMood(recovery: summary.recovery)
            let time = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .short)
            whoopStatus = "WHOOP: updated at \(time)"
        } catch {
            // Keep showing the last numbers; say what went wrong in the menu.
            whoopStatus = "WHOOP: couldn't update (\(error.localizedDescription.prefix(60)))"
            if case WhoopError.notConnected = error { whoopStatus = "WHOOP: not connected" }
        }
        updateWhoopMenu()
    }

    private func showWhoopError(_ message: String) {
        bringAppForward()
        let alert = NSAlert()
        alert.messageText = "WHOOP"
        alert.informativeText = message
        runInFront(alert)
    }

    // MARK: - Open at login

    /// True when macOS will open the app at login (macOS 13 and later).
    private var openAtLogin: Bool {
        guard #available(macOS 13.0, *) else { return false }
        return SMAppService.mainApp.status == .enabled
    }

    @objc private func toggleOpenAtLogin() { setOpenAtLogin(!openAtLogin) }

    private func setOpenAtLogin(_ on: Bool) {
        guard #available(macOS 13.0, *) else { return }
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            log("open at login: \(on ? "on" : "off")")
        } catch {
            log("open at login: could not change it: \(error.localizedDescription)")
        }
        // macOS may ask you to allow it first, in System Settings > General > Login Items.
        if SMAppService.mainApp.status == .requiresApproval {
            log("open at login: waiting for approval in System Settings")
            SMAppService.openSystemSettingsLoginItems()
        }
        updateLoginItemUI()
    }

    /// The first time the copy in Applications runs, turn Open at Login on.
    /// Only once, so turning it off in the menu sticks. Test builds elsewhere are left alone.
    private func turnOnOpenAtLoginFirstTime() {
        let key = "openAtLoginSetUp"
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"),
              !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        setOpenAtLogin(true)
    }

    private func updateLoginItemUI() {
        let state: NSControl.StateValue = openAtLogin ? .on : .off
        let supported: Bool
        if #available(macOS 13.0, *) { supported = true } else { supported = false }
        loginMenuItem?.state = state
        loginMenuItem?.isHidden = !supported
        settingsLoginCheckbox?.state = state
        settingsLoginCheckbox?.isHidden = !supported
    }

    // MARK: - Dialogs in front

    /// Asks macOS to bring this menu bar app forward. On macOS 14 and later the old
    /// `activate(ignoringOtherApps:)` is only a request that macOS may ignore.
    private func bringAppForward() {
        if #available(macOS 14.0, *) {
            NSApp.activate()
        } else {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    /// Shows a dialog above every other window, on the Space you're looking at.
    /// Without this, a dialog could open hidden behind other windows, and while a dialog
    /// is open the 🐈 menu can't respond to clicks.
    @discardableResult
    private func runInFront(_ alert: NSAlert) -> NSApplication.ModalResponse {
        bringAppForward()
        alert.window.level = .floating
        alert.window.collectionBehavior.insert(.moveToActiveSpace)
        alert.window.orderFrontRegardless()
        return alert.runModal()
    }

    /// True on Macs with a Touch Bar. macOS runs a "TouchBarServer" process only on those
    /// (Intel and Apple Silicon alike); the I/O registry check covers older Intel Macs with a T2 chip.
    static var hasTouchBar: Bool {
        if isProcessRunning(named: "TouchBarServer") { return true }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleEmbeddedOSSupportHost"))
        defer { if service != 0 { IOObjectRelease(service) } }
        return service != 0
    }

    private static func isProcessRunning(named name: String) -> Bool {
        var pids = [pid_t](repeating: 0, count: 4096)
        let bytes = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        guard bytes > 0 else { return false }
        var buffer = [CChar](repeating: 0, count: 256)
        for pid in pids.prefix(Int(bytes)) where pid > 0 {
            if proc_name(pid, &buffer, UInt32(buffer.count)) > 0, String(cString: buffer) == name { return true }
        }
        return false
    }
}
