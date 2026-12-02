import CoreGraphics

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

    /// The trailing edge: a laser is a segment up to laserLength, anything else a point.
    var tailX: CGFloat {
        switch kind {
        case .laser: max(originX, x - Tuning.laserLength)
        case .normal, .diagonal, .missile: x
        }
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
    mutating func advance() {
        for i in shots.indices {
            switch shots[i].kind {
            case .normal:
                shots[i].x += Tuning.shotSpeed
            case .diagonal:
                // Same speed as a normal shot, split evenly between right and up.
                let step = Tuning.shotSpeed * 0.5.squareRoot()
                shots[i].x += step
                shots[i].y += step
            case .laser:
                shots[i].x += Tuning.laserSpeed
            case .missile:
                if shots[i].isCrawling {
                    shots[i].x += Tuning.missileCrawlSpeed
                } else {
                    shots[i].x += Tuning.missileFallSpeed
                    shots[i].y = max(shots[i].floorY, shots[i].y - Tuning.missileFallSpeed)
                }
            }
        }
        shots.removeAll { $0.tailX > $0.limitX || $0.y > $0.limitY }
    }

    mutating func clear() {
        shots.removeAll()
    }
}
