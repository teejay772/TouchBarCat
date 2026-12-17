import Foundation

/// Prints a timestamped line. Visible when the app is started from Terminal
/// (/Applications/TouchBarCat.app/Contents/MacOS/TouchBarCat), which helps find problems.
func log(_ message: String) {
    let time = Date().formatted(date: .omitted, time: .standard)
    print("[\(time)] \(message)")
    fflush(stdout)
}
