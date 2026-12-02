import AppKit
import QuartzCore

/// Draws the options and their shots on a full-screen, click-through overlay.
/// Everything is a Core Animation layer that is only repositioned each tick, so
/// the window server composites the moving parts and nothing is redrawn by the CPU.
/// `originOffset` is the panel's origin in global coordinates; a global point maps
/// to a local one by subtracting it.
@MainActor
final class OverlayView: NSView {
    var originOffset = CGPoint.zero

    private var orbLayers: [CALayer] = []
    private var shotLayers: [Int: CALayer] = [:]

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        for _ in 0 ..< Tuning.maxOptions {
            let orb = Self.makeOrb()
            orb.isHidden = true
            layer?.addSublayer(orb)
            orbLayers.append(orb)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var isFlipped: Bool {
        false
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        let scale = window?.backingScaleFactor ?? 2
        for layer in orbLayers + shotLayers.values {
            Self.setContentsScale(scale, on: layer)
        }
    }

    /// Move the layers to match the model. Layers for new shots are created and
    /// those for vanished shots removed.
    func update(options: [CGPoint], shots: [Shot]) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        for (i, orb) in orbLayers.enumerated() {
            if i < options.count {
                orb.isHidden = false
                orb.position = local(options[i])
            } else {
                orb.isHidden = true
            }
        }

        var alive = Set<Int>()
        for shot in shots {
            alive.insert(shot.id)
            let layer = shotLayers[shot.id] ?? addShotLayer(shot)
            switch shot.kind {
            case .normal, .diagonal:
                layer.position = local(CGPoint(x: shot.x, y: shot.y))
            case .laser:
                let tail = shot.tailX
                layer.bounds.size.width = max(1, shot.x - tail)
                layer.position = local(CGPoint(x: tail, y: shot.y))
            case .missile:
                // Diving pose until it reaches the bottom edge, then level.
                let pose = shot.isCrawling ? MissileSprite.level : MissileSprite.dive
                layer.contents = pose.image
                layer.bounds.size = pose.size
                layer.position = local(CGPoint(x: shot.x, y: shot.y))
            }
        }
        for (id, layer) in shotLayers where !alive.contains(id) {
            layer.removeFromSuperlayer()
            shotLayers[id] = nil
        }
    }

    private func local(_ p: CGPoint) -> CGPoint {
        CGPoint(x: p.x - originOffset.x, y: p.y - originOffset.y)
    }

    private func addShotLayer(_ shot: Shot) -> CALayer {
        let layer = switch shot.kind {
        case .normal: Self.makeBullet()
        case .diagonal: Self.makeBullet(angle: .pi / 4)
        case .laser: Self.makeLaser()
        case .missile: Self.makeMissile()
        }
        Self.setContentsScale(window?.backingScaleFactor ?? 2, on: layer)
        // Below the orbs, so the options always sit on top of their own fire.
        self.layer?.insertSublayer(layer, at: 0)
        shotLayers[shot.id] = layer
        return layer
    }

    /// A hot white core in an orange glow, shaped as a horizontal oval. A radial
    /// gradient stretches to its layer's bounds, so the oval comes from the bounds
    /// alone. It pulses on its own (the animation runs in the render server, not on
    /// our timer).
    private static func makeOrb() -> CALayer {
        let orb = CALayer()
        orb.bounds = CGRect(x: 0, y: 0, width: Tuning.orbWidth, height: Tuning.orbHeight)

        let glow = CAGradientLayer()
        glow.type = .radial
        glow.frame = orb.bounds
        glow.colors = [
            NSColor.white,
            NSColor(calibratedRed: 1.0, green: 0.85, blue: 0.45, alpha: 1),
            NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.1, alpha: 0.6),
            NSColor(calibratedRed: 1.0, green: 0.3, blue: 0.0, alpha: 0),
        ].map(\.cgColor)
        glow.locations = [0, 0.25, 0.55, 1]
        glow.startPoint = CGPoint(x: 0.5, y: 0.5)
        glow.endPoint = CGPoint(x: 1, y: 1)
        orb.addSublayer(glow)

        let pulse = CABasicAnimation(keyPath: "transform.scale")
        pulse.fromValue = 0.85
        pulse.toValue = 1.1
        pulse.duration = 0.2
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        glow.add(pulse, forKey: "pulse")
        return orb
    }

    /// A small glowing pellet, rotated by `angle` (radians, counter-clockwise).
    private static func makeBullet(angle: CGFloat = 0) -> CAGradientLayer {
        let bullet = CAGradientLayer()
        bullet.type = .radial
        bullet.bounds = CGRect(x: 0, y: 0, width: 16, height: 8)
        // Elongated along its direction of travel.
        bullet.setAffineTransform(CGAffineTransform(rotationAngle: angle))
        bullet.colors = [
            NSColor.white,
            NSColor(calibratedRed: 1.0, green: 0.9, blue: 0.5, alpha: 1),
            NSColor(calibratedRed: 1.0, green: 0.6, blue: 0.2, alpha: 0),
        ].map(\.cgColor)
        bullet.locations = [0, 0.4, 1]
        bullet.startPoint = CGPoint(x: 0.5, y: 0.5)
        bullet.endPoint = CGPoint(x: 1, y: 1)
        return bullet
    }

    /// A thin beam: white along the middle, cyan glow fading out above and below.
    /// Anchored at its left end so its width can grow to the right.
    private static func makeLaser() -> CAGradientLayer {
        let laser = CAGradientLayer()
        laser.anchorPoint = CGPoint(x: 0, y: 0.5)
        laser.bounds = CGRect(x: 0, y: 0, width: 1, height: 8)
        laser.colors = [
            NSColor(calibratedRed: 0.3, green: 0.8, blue: 1.0, alpha: 0),
            NSColor(calibratedRed: 0.3, green: 0.8, blue: 1.0, alpha: 0.7),
            NSColor.white,
            NSColor(calibratedRed: 0.3, green: 0.8, blue: 1.0, alpha: 0.7),
            NSColor(calibratedRed: 0.3, green: 0.8, blue: 1.0, alpha: 0),
        ].map(\.cgColor)
        laser.locations = [0, 0.3, 0.5, 0.7, 1]
        laser.startPoint = CGPoint(x: 0.5, y: 0)
        laser.endPoint = CGPoint(x: 0.5, y: 1)
        return laser
    }

    /// A pixel-art missile; `update` sets its pose. Nearest-neighbour scaling keeps
    /// the dots crisp.
    private static func makeMissile() -> CALayer {
        let missile = CALayer()
        missile.contents = MissileSprite.dive.image
        missile.bounds.size = MissileSprite.dive.size
        missile.magnificationFilter = .nearest
        return missile
    }

    private static func setContentsScale(_ scale: CGFloat, on layer: CALayer) {
        layer.contentsScale = scale
        layer.sublayers?.forEach { setContentsScale(scale, on: $0) }
    }
}
