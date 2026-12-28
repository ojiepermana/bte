import CoreGraphics
import Foundation

// WindowServer can hide titles. Match only the child PID and a visible normal window.
let pid = Int(CommandLine.arguments[1])!
let deadline = ProcessInfo.processInfo.systemUptime + 20
repeat {
    guard let windows = CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID
    ) as? [[String: Any]] else { exit(2) }
    for window in windows {
        guard window[kCGWindowOwnerPID as String] as? Int == pid,
              window[kCGWindowLayer as String] as? Int == 0,
              let bounds = window[kCGWindowBounds as String] as? [String: Double],
              let width = bounds["Width"], let height = bounds["Height"],
              width >= 300, height >= 140 else { continue }
        print("window pid=\(pid) size=\(width)x\(height)")
        exit(0)
    }
    Thread.sleep(forTimeInterval: 0.1)
} while ProcessInfo.processInfo.systemUptime < deadline
exit(1)
