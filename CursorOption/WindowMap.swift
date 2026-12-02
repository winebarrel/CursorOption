import AppKit

/// Another app's window, as a target for shots.
struct TargetWindow {
    let id: CGWindowID
    /// In global AppKit coordinates (origin at the bottom left of the primary screen).
    let frame: CGRect
}

/// The on-screen windows of other apps, front to back. Only their numbers and
/// bounds are read, which needs no Screen Recording permission; nothing is ever
/// done to the windows themselves.
@MainActor
final class WindowMap {
    private(set) var windows: [TargetWindow] = []

    private let ownPID = ProcessInfo.processInfo.processIdentifier

    func refresh() {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            windows = []
            return
        }
        // Window Server bounds have their origin at the top left of the primary screen.
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        windows = list.compactMap { info in
            // Layer 0 holds ordinary app windows; the menu bar, Dock and panels sit higher.
            guard info[kCGWindowLayer as String] as? Int == 0,
                  info[kCGWindowOwnerPID as String] as? pid_t != ownPID,
                  (info[kCGWindowAlpha as String] as? Double ?? 1) > 0,
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let dict = info[kCGWindowBounds as String] as? NSDictionary,
                  let r = CGRect(dictionaryRepresentation: dict),
                  r.width >= Tuning.minTargetSize, r.height >= Tuning.minTargetSize
            else { return nil }
            return TargetWindow(id: id, frame: CGRect(x: r.minX, y: primaryHeight - r.maxY, width: r.width, height: r.height))
        }
    }

    func clear() {
        windows = []
    }

    /// The frontmost window under `p`, i.e. the one actually visible there.
    func window(at p: CGPoint) -> TargetWindow? {
        windows.first { $0.frame.contains(p) }
    }
}
