import CoreGraphics

/// A shot striking another app's window.
struct Hit {
    let point: CGPoint
    let window: CGWindowID
}

enum ShotKind {
    case normal
    /// A normal shot flying diagonally up and to the right (the second half of Double).
    case diagonal
    case laser
    /// Dives down and to the right until it reaches the bottom edge of the screen
    /// it was fired on, then crawls rightward along that edge.
    case missile
}

/// One projectile, in global screen coordinates. Every shot heads to the right.
struct Shot {
    let id: Int
    let kind: ShotKind
    /// Where it was fired from. A laser's tail stays here until the beam is full length.
    let originX: CGFloat
    /// The leading edge.
    var x: CGFloat
    var y: CGFloat
    /// Missiles only: the height they crawl at, just above the bottom of their screen.
    let floorY: CGFloat
    /// The shot is dropped once its tail passes this ...
    let limitX: CGFloat
    /// ... or it rises above this.
    let limitY: CGFloat

    /// The window the shot was fired from inside, if any: it flies out of that one
    /// without hitting it. Cleared once the shot is over open desktop.
    var homeWindow: CGWindowID?
    var homeChecked = false
    /// Lasers only: the x where the beam struck a window. The head stops there
    /// while the tail keeps moving, so the beam shortens into the window's edge.
    var stopX: CGFloat?

    /// The visible leading edge.
    var headX: CGFloat {
        min(x, stopX ?? x)
    }

    /// The trailing edge: a laser is a segment up to laserLength, anything else a point.
    var tailX: CGFloat {
        switch kind {
        case .laser: max(originX, x - Tuning.laserLength)
        case .normal, .diagonal, .missile: x
        }
    }

    /// A laser whose tail has caught up with the point where it hit.
    var isSpent: Bool {
        stopX.map { tailX >= $0 } ?? false
    }

    /// A missile that has reached the bottom edge and is crawling along it.
    var isCrawling: Bool {
        kind == .missile && y <= floorY
    }
}

/// All shots in flight. `advance` is called once per 60fps tick.
struct ShotField {
    private(set) var shots: [Shot] = []
    private var nextID = 0

    var isEmpty: Bool {
        shots.isEmpty
    }

    /// One volley of `weapon` from each muzzle. Shots leave `bounds` (the area
    /// covered by all screens) through its right or top edge.
    mutating func fire(_ weapon: Weapon, from muzzles: [CGPoint], bounds: CGRect) {
        for p in muzzles {
            let x = p.x + Tuning.muzzleOffset
            let kinds: [ShotKind] = switch weapon {
            case .normal: [.normal]
            case .double: [.normal, .diagonal]
            case .laser: [.laser]
            }
            for kind in kinds {
                add(kind, at: CGPoint(x: x, y: p.y), floorY: p.y, limit: CGPoint(x: bounds.maxX, y: bounds.maxY))
            }
        }
    }

    /// One missile from each muzzle. `screen` is the frame of the screen the muzzle
    /// is on: the missile crawls along its bottom edge and ends at its right edge.
    mutating func fireMissiles(from muzzles: [(point: CGPoint, screen: CGRect)]) {
        for (p, screen) in muzzles {
            let floorY = screen.minY + Tuning.missileFloor
            add(.missile, at: CGPoint(x: p.x, y: max(floorY, p.y - Tuning.missileDrop)),
                floorY: floorY, limit: CGPoint(x: screen.maxX, y: screen.maxY))
        }
    }

    /// `limit` is the far corner: the shot is dropped past its x or above its y.
    private mutating func add(_ kind: ShotKind, at p: CGPoint, floorY: CGFloat, limit: CGPoint) {
        shots.append(Shot(id: nextID, kind: kind, originX: p.x, x: p.x, y: p.y,
                          floorY: floorY, limitX: limit.x, limitY: limit.y))
        nextID += 1
        if shots.count > Tuning.maxShots {
            shots.removeFirst(shots.count - Tuning.maxShots)
        }
    }

    /// Move every shot and drop those whose tail has passed their limit.
    ///
    /// With `windowAt` (the frontmost window at a point), shots also strike other
    /// apps' windows: a shot that flies into a window other than the one it was
    /// fired from inside is removed (a laser stops at the window's edge instead),
    /// and the hit is returned.
    mutating func advance(windowAt: ((CGPoint) -> TargetWindow?)? = nil) -> [Hit] {
        var hits: [Hit] = []
        var struck = Set<Int>()
        for i in shots.indices {
            let before = CGPoint(x: shots[i].headX, y: shots[i].y)
            if let windowAt, !shots[i].homeChecked {
                shots[i].homeWindow = windowAt(before)?.id
                shots[i].homeChecked = true
            }
            Self.move(&shots[i])
            guard let windowAt, shots[i].stopX == nil else { continue }
            let after = CGPoint(x: shots[i].x, y: shots[i].y)
            guard let target = windowAt(after) else {
                shots[i].homeWindow = nil // out over the desktop: any window is fair game now
                continue
            }
            guard target.id != shots[i].homeWindow else { continue }
            let point = Self.entryPoint(from: before, to: after, into: target.frame)
            hits.append(Hit(point: point, window: target.id))
            if shots[i].kind == .laser {
                shots[i].stopX = point.x
            } else {
                struck.insert(shots[i].id)
            }
        }
        shots.removeAll { $0.tailX > $0.limitX || $0.y > $0.limitY || $0.isSpent || struck.contains($0.id) }
        return hits
    }

    /// Roughly where a shot moving `from` -> `to` crossed into `frame`: on the edge
    /// it came through.
    private static func entryPoint(from: CGPoint, to: CGPoint, into frame: CGRect) -> CGPoint {
        var p = to
        if from.x < frame.minX {
            p.x = frame.minX
        }
        if from.y < frame.minY {
            p.y = frame.minY
        }
        if from.y > frame.maxY {
            p.y = frame.maxY
        }
        return p
    }

    private static func move(_ shot: inout Shot) {
        switch shot.kind {
        case .normal:
            shot.x += Tuning.shotSpeed
        case .diagonal:
            // Same speed as a normal shot, split evenly between right and up.
            let step = Tuning.shotSpeed * 0.5.squareRoot()
            shot.x += step
            shot.y += step
        case .laser:
            shot.x += Tuning.laserSpeed
        case .missile:
            if shot.isCrawling {
                shot.x += Tuning.missileCrawlSpeed
            } else {
                shot.x += Tuning.missileFallSpeed
                shot.y = max(shot.floorY, shot.y - Tuning.missileFallSpeed)
            }
        }
    }

    mutating func clear() {
        shots.removeAll()
    }
}
