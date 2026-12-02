import CoreGraphics

/// The cursor's recent path. Each option sits a fixed distance back along it,
/// measured along the path itself, so the options retrace exactly where the cursor
/// has been and stay evenly spaced however fast or slow the cursor moves. Points
/// are added only when the cursor moves: when it stops, the options stop too.
struct Trail {
    /// Oldest first; the last element is the cursor itself.
    private var points: [CGPoint]

    /// Path length the farthest option can need; older points are dropped.
    private static let maxLength = Tuning.optionGap * CGFloat(Tuning.maxOptions)

    init(start: CGPoint) {
        points = [start]
    }

    /// Record the cursor position. Returns true if it moved since the last call.
    @discardableResult
    mutating func record(_ p: CGPoint) -> Bool {
        guard p != points.last else { return false }
        points.append(p)
        trim()
        return true
    }

    /// Collapse the trail onto one point, e.g. after resuming from pause.
    mutating func reset(to p: CGPoint) {
        points = [p]
    }

    /// Where option `index` (0 = nearest the cursor) is now: (index + 1) gaps back
    /// along the path, interpolated between recorded points. Until the cursor has
    /// travelled that far, the option waits at the oldest point.
    func position(ofOption index: Int) -> CGPoint {
        var remaining = Tuning.optionGap * CGFloat(index + 1)
        for i in stride(from: points.count - 1, to: 0, by: -1) {
            let a = points[i], b = points[i - 1]
            let d = Self.distance(a, b)
            if d >= remaining {
                let t = remaining / d
                return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
            }
            remaining -= d
        }
        return points[0]
    }

    /// Drop points beyond maxLength of path from the cursor, keeping the one that
    /// crosses it so the farthest option can still be interpolated.
    private mutating func trim() {
        var length: CGFloat = 0
        for i in stride(from: points.count - 1, to: 0, by: -1) {
            length += Self.distance(points[i], points[i - 1])
            if length >= Self.maxLength {
                points.removeFirst(i - 1)
                return
            }
        }
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = a.x - b.x, dy = a.y - b.y
        return (dx * dx + dy * dy).squareRoot()
    }
}
