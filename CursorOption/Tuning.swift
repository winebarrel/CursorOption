import CoreGraphics

enum Tuning {
    /// Most options the menu offers.
    static let maxOptions = 4
    /// Distance along the cursor's path from the cursor to the first option, and
    /// between neighbouring options, in points.
    static let optionGap: CGFloat = 60

    /// Size of an option's glow, in points: a horizontal oval, wider than tall.
    static let orbWidth: CGFloat = 32
    static let orbHeight: CGFloat = 20

    /// Shots start this far to the right of the option that fires them.
    static let muzzleOffset: CGFloat = 8
    /// Hard cap on live shots: the oldest are dropped beyond this.
    static let maxShots = 400

    static let shotSpeed: CGFloat = 16 // points per 60fps tick
    static let shotInterval = 10 // ticks between volleys in auto fire

    static let laserSpeed: CGFloat = 28
    static let laserLength: CGFloat = 220
    /// About laserLength / laserSpeed, so auto-fired beams read as one continuous ray.
    static let laserInterval = 8

    /// Missiles dive at 45 degrees (this much right and down per tick) ...
    static let missileFallSpeed: CGFloat = 6
    /// ... then crawl along the bottom edge of the screen at this speed.
    static let missileCrawlSpeed: CGFloat = 9
    /// Height of a crawling missile's centre above the bottom edge.
    static let missileFloor: CGFloat = 6 // half the level sprite's height plus a dot's worth
    /// Missiles leave from this far below their option.
    static let missileDrop: CGFloat = 8
    static let missileInterval = 30 // ticks between missile volleys in auto fire

    // Destroy Windows: all purely visual, drawn over the windows on the overlay.

    /// Windows smaller than this (either side, in points) are not targets.
    static let minTargetSize: CGFloat = 40
    /// How often the window list is re-read while shots or holes are on screen.
    static let windowRefreshInterval = 4 // ticks
    /// Size of the blocks a window breaks into, like bricks in a block-breaking game.
    static let blockWidth: CGFloat = 32
    static let blockHeight: CGFloat = 16
    /// A window left alone this long is put back together ...
    static let repairAfter = 60 * 60 // ticks
    /// ... and one off screen (closed, minimised, another Space) this long is forgotten.
    static let forgetAfter = 60 * 5
    /// Explosions running at once; further hits skip theirs.
    static let maxEffects = 80
}
