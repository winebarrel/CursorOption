import AppKit

/// The missile as pixel art: a plain white shell with a dark outline, a flat back
/// and a rounded nose. One character per dot: "k" outline, "w" body, "." clear.
///
/// The diving pose is drawn separately instead of rotating the level one, since a
/// rotated pixel grid turns the dots into blurry diamonds.
@MainActor
enum MissileSprite {
    struct Pose {
        let image: CGImage
        let size: CGSize
    }

    /// Points per dot on screen.
    private static let dot: CGFloat = 2

    /// Crawling along the bottom edge, nose to the right.
    static let level = pose([
        "kkkkkkkk..",
        "kwwwwwwwk.",
        "kwwwwwwwwk",
        "kwwwwwwwk.",
        "kkkkkkkk..",
    ])

    /// Diving at 45 degrees, nose down and to the right.
    static let dive = pose([
        ".kk.......",
        "kwwk......",
        "kwwwk.....",
        ".kwwwk....",
        "..kwwwk...",
        "...kwwwk..",
        "....kwwk..",
        ".....kk...",
    ])

    private static func pose(_ rows: [String]) -> Pose {
        let h = rows.count, w = rows[0].count
        let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let outline = NSColor(calibratedWhite: 0.2, alpha: 1).cgColor
        let body = NSColor(calibratedWhite: 0.97, alpha: 1).cgColor
        for (row, line) in rows.enumerated() {
            for (col, ch) in line.enumerated() {
                switch ch {
                case "k": ctx.setFillColor(outline)
                case "w": ctx.setFillColor(body)
                default: continue
                }
                // Bitmap contexts have their origin at the bottom left; row 0 is the top.
                ctx.fill(CGRect(x: col, y: h - 1 - row, width: 1, height: 1))
            }
        }
        return Pose(image: ctx.makeImage()!, size: CGSize(width: CGFloat(w) * dot, height: CGFloat(h) * dot))
    }
}
