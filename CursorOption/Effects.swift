import AppKit
import QuartzCore

/// Fire-and-forget layers for Destroy Windows. Each is built around its own
/// origin, so the caller only sets `position`, and returns how long it runs,
/// after which the caller removes it.
@MainActor
enum Effects {
    /// A burst at a hit: a flash that swells and fades, and pixel sparks flying out.
    static func makeExplosion() -> (layer: CALayer, duration: CFTimeInterval) {
        let duration: CFTimeInterval = 0.3
        let boom = CALayer()

        let flash = CAGradientLayer()
        flash.type = .radial
        flash.bounds = CGRect(x: 0, y: 0, width: 30, height: 30)
        flash.position = .zero
        flash.colors = [
            NSColor.white,
            NSColor(calibratedRed: 1.0, green: 0.9, blue: 0.4, alpha: 1),
            NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.1, alpha: 0.7),
            NSColor(calibratedRed: 1.0, green: 0.2, blue: 0.0, alpha: 0),
        ].map(\.cgColor)
        flash.locations = [0, 0.2, 0.5, 1]
        flash.startPoint = CGPoint(x: 0.5, y: 0.5)
        flash.endPoint = CGPoint(x: 1, y: 1)
        flash.opacity = 0
        flash.add(group(duration: duration, [
            basic("transform.scale", from: 0.2, to: 1.3),
            basic("opacity", from: 1, to: 0),
        ]), forKey: "flash")
        boom.addSublayer(flash)

        for i in 0 ..< 6 {
            let spark = CALayer()
            spark.bounds = CGRect(x: 0, y: 0, width: 3, height: 3)
            spark.position = .zero
            spark.backgroundColor = (i.isMultiple(of: 2)
                ? NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.5, alpha: 1)
                : NSColor(calibratedRed: 1.0, green: 0.55, blue: 0.1, alpha: 1)).cgColor
            spark.opacity = 0
            let a = CGFloat.random(in: 0 ..< 2 * .pi), dist = CGFloat.random(in: 12 ... 30)
            let move = basic("position", from: NSValue(point: .zero), to: NSValue(point: NSPoint(x: cos(a) * dist, y: sin(a) * dist)))
            move.timingFunction = CAMediaTimingFunction(name: .easeOut)
            spark.add(group(duration: duration * .random(in: 0.7 ... 1), [move, basic("opacity", from: 1, to: 0)]), forKey: "spark")
            boom.addSublayer(spark)
        }
        return (boom, duration)
    }

    private static func basic(_ keyPath: String, from: Any, to: Any) -> CABasicAnimation {
        let anim = CABasicAnimation(keyPath: keyPath)
        anim.fromValue = from
        anim.toValue = to
        return anim
    }

    private static func group(duration: CFTimeInterval, _ animations: [CAAnimation]) -> CAAnimationGroup {
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        return group
    }
}
