import CoreGraphics

/// Destroy Windows: shots knock blocks out of other apps' windows, like bricks
/// in a block-breaking game. Purely visual: the overlay paints each knocked-out
/// block black; the windows themselves are never touched, and their content is
/// never read.
@MainActor
final class WindowBreaker {
    private let overlay: OverlayView
    private let windowMap = WindowMap()
    private var blocks = BlockField()

    init(overlay: OverlayView) {
        self.overlay = overlay
    }

    /// Clear all damage. The windows were never touched, so this is all it takes.
    func repair() {
        blocks.clear()
        windowMap.clear()
        overlay.updateHoles([])
    }

    /// Move the shots, letting them strike other windows. Each hit knocks out a
    /// block; the hits are returned to draw explosions.
    func advance(_ shots: inout ShotField, tick: Int) -> [Hit] {
        // The window list is only needed while something can hit or sit on a window.
        let active = !shots.isEmpty || !blocks.isEmpty
        var holesChanged = false
        if active, tick % Tuning.windowRefreshInterval == 0 || windowMap.windows.isEmpty {
            windowMap.refresh()
            var frames: [CGWindowID: CGRect] = [:]
            for window in windowMap.windows where frames[window.id] == nil {
                frames[window.id] = window.frame
            }
            blocks.prune(frames: frames, tick: tick)
            holesChanged = !blocks.isEmpty // windows may have moved over or off the holes
        }

        // Shots fly through knocked-out blocks and on into whatever is behind.
        let hits = shots.advance { [windowMap, blocks] p in
            windowMap.windows.first { $0.frame.contains(p) && !blocks.isHole(in: $0.id, at: p) }
        }
        for hit in hits {
            guard let target = windowMap.windows.first(where: { $0.id == hit.window }) else { continue }
            if blocks.knock(hit, frame: target.frame, tick: tick) {
                holesChanged = true
            }
        }
        if holesChanged {
            syncHoles()
        }
        return hits
    }

    /// Show each broken window's holes, except where another window now covers them.
    private func syncHoles() {
        overlay.updateHoles(blocks.windows.values.map { window in
            let holes = window.broken.compactMap { block -> CGRect? in
                let g = window.globalRect(block)
                guard windowMap.window(at: CGPoint(x: g.midX, y: g.midY))?.id == window.id else { return nil }
                return window.imageRect(block)
            }
            return HoleSpec(id: window.id, frame: window.frame, holes: holes)
        })
    }
}
