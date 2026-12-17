import AppKit

// `TouchBarCat --snapshot cats.png` saves every frame of the cat to an image and quits.
let arguments = CommandLine.arguments
if let i = arguments.firstIndex(of: "--snapshot"), i + 1 < arguments.count {
    Snapshot.run(outputPath: arguments[i + 1])
    exit(0)
}
// `TouchBarCat --purr-check` prints how loud the purr is, without playing it.
if arguments.contains("--purr-check") {
    PurrSound.check()
    exit(0)
}
// Developer checks for the WHOOP part (see SelfTest.swift).
// `TouchBarCat --desktop-selftest out.png` draws the menu bar text and the desktop cat.
if let i = arguments.firstIndex(of: "--desktop-selftest"), i + 1 < arguments.count {
    let path = arguments[i + 1]
    MainActor.assumeIsolated { SelfTest.desktop(outputPath: path) }
    exit(0)
}

if let i = arguments.firstIndex(of: "--whoop-selftest"), i + 1 < arguments.count {
    MainActor.assumeIsolated { SelfTest.whoop(outputPath: arguments[i + 1]) }
    exit(0)
}
if arguments.contains("--callback-selftest") {
    Task { @MainActor in
        await SelfTest.callback()
        exit(0)
    }
    RunLoop.main.run()
}

// The program starts on the main thread; tell the compiler so.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)   // menu bar icon only, no Dock icon
    app.run()
}
