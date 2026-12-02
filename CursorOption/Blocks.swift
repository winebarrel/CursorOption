import CoreGraphics

/// One cell of a window's block grid: column from the left, row from the top.
struct Block: Hashable {
    let col: Int
    let row: Int
}

/// A window being knocked apart block by block. Purely visual: the overlay paints
/// a hole over each knocked-out block.
struct BrokenWindow {
    let id: CGWindowID
    /// The window's frame (global AppKit coordinates) when the damage began. The
    /// grid is laid over this frame, so if the window moves or resizes, the damage
    /// is dropped rather than left floating in the wrong place.
    let frame: CGRect
    private(set) var broken: Set<Block> = []
    var lastHit: Int
    var lastSeen: Int

    init(id: CGWindowID, frame: CGRect, tick: Int) {
        self.id = id
        self.frame = frame
        lastHit = tick
        lastSeen = tick
    }

    private var columns: Int {
        Int((frame.width / Tuning.blockWidth).rounded(.up))
    }

    private var rows: Int {
        Int((frame.height / Tuning.blockHeight).rounded(.up))
    }

    /// The block under `p` (global coordinates), if `p` is on the window.
    func block(at p: CGPoint) -> Block? {
        guard frame.contains(p) else { return nil }
        let col = Int((p.x - frame.minX) / Tuning.blockWidth)
        let row = Int((frame.maxY - p.y) / Tuning.blockHeight)
        return Block(col: min(max(col, 0), columns - 1), row: min(max(row, 0), rows - 1))
    }

    func isBroken(at p: CGPoint) -> Bool {
        block(at: p).map(broken.contains) ?? false
    }

    /// The block's rect relative to the window, origin at the top left (rows count
    /// down from the title bar), clipped to the window.
    func imageRect(_ b: Block) -> CGRect {
        let x = CGFloat(b.col) * Tuning.blockWidth, y = CGFloat(b.row) * Tuning.blockHeight
        return CGRect(x: x, y: y, width: min(Tuning.blockWidth, frame.width - x), height: min(Tuning.blockHeight, frame.height - y))
    }

    /// The block's rect in global AppKit coordinates.
    func globalRect(_ b: Block) -> CGRect {
        let r = imageRect(b)
        return CGRect(x: frame.minX + r.minX, y: frame.maxY - r.maxY, width: r.width, height: r.height)
    }

    /// Knock out the block under `p`. Returns false if it was already gone.
    mutating func knock(at p: CGPoint) -> Bool {
        guard let b = block(at: p) else { return false }
        return broken.insert(b).inserted
    }
}

/// Every window with knocked-out blocks.
struct BlockField {
    private(set) var windows: [CGWindowID: BrokenWindow] = [:]

    var isEmpty: Bool {
        windows.isEmpty
    }

    /// Knock out the block a hit landed on, on a window whose frame is `frame`.
    /// Returns false if that block was already gone.
    mutating func knock(_ hit: Hit, frame: CGRect, tick: Int) -> Bool {
        var window = windows[hit.window].flatMap { $0.frame == frame ? $0 : nil }
            ?? BrokenWindow(id: hit.window, frame: frame, tick: tick)
        window.lastHit = tick
        window.lastSeen = tick
        let knocked = window.knock(at: hit.point)
        windows[hit.window] = window
        return knocked
    }

    /// Whether `p` falls in a knocked-out block of window `id`: shots fly through.
    func isHole(in id: CGWindowID, at p: CGPoint) -> Bool {
        windows[id]?.isBroken(at: p) ?? false
    }

    /// Put windows back together: those that moved or resized (`frames` holds the
    /// current frames of the windows on screen), those off screen for a while, and
    /// those left alone for Tuning.repairAfter.
    mutating func prune(frames: [CGWindowID: CGRect], tick: Int) {
        for (id, window) in windows {
            if let frame = frames[id] {
                if frame != window.frame {
                    windows[id] = nil
                    continue
                }
                windows[id]?.lastSeen = tick
            }
            let w = windows[id] ?? window
            if tick - w.lastSeen > Tuning.forgetAfter || tick - w.lastHit > Tuning.repairAfter {
                windows[id] = nil
            }
        }
    }

    mutating func clear() {
        windows.removeAll()
    }
}
