import AppKit
import SwiftUI

enum IconState: Equatable {
    case idle, waiting, paused
    case clicking(frame: Int)

    init(_ phase: ClickPhase, frame: Int) {
        switch phase {
        case .idle: self = .idle
        case .waiting: self = .waiting
        case .paused: self = .paused
        case .clicking: self = .clicking(frame: frame)
        }
    }
}

/// Draws the app icon procedurally so it can match the active theme and reflect the clicker state,
/// like the original app's animated Dock icon.
enum IconRenderer {
    static func image(state: IconState, theme: Theme, size: CGFloat = 256) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            draw(in: ctx, size: rect.width, state: state, theme: theme)
            return true
        }
    }

    /// Writes a full .iconset (used by the build script to produce AppIcon.icns).
    static func exportIconset(to directory: String, theme: Theme = .midnight) throws {
        let fm = FileManager.default
        try fm.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let specs: [(String, Int)] = [
            ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
            ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256),
            ("icon_256x256@2x", 512), ("icon_512x512", 512), ("icon_512x512@2x", 1024),
        ]
        for (name, px) in specs {
            guard let ctx = CGContext(
                data: nil, width: px, height: px, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { continue }
            ctx.translateBy(x: 0, y: CGFloat(px))
            ctx.scaleBy(x: 1, y: -1)
            draw(in: ctx, size: CGFloat(px), state: .idle, theme: theme)
            guard let cg = ctx.makeImage(),
                  let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) else { continue }
            try png.write(to: URL(fileURLWithPath: directory).appendingPathComponent("\(name).png"))
        }
    }

    /// Draws in a top-left-origin coordinate space of `size` × `size`.
    static func draw(in ctx: CGContext, size: CGFloat, state: IconState, theme: Theme) {
        let accent = cg(theme.accent)
        let accent2 = cg(theme.accent2)
        let warning = cg(theme.warning)
        let lightTheme = theme.appearance == .aqua

        ctx.saveGState()
        ctx.scaleBy(x: size / 100, y: size / 100)

        // Tile (macOS icon grid: ~10% margin, continuous-ish corners).
        let tile = CGRect(x: 10, y: 10, width: 80, height: 80)
        let tilePath = CGPath(roundedRect: tile, cornerWidth: 18, cornerHeight: 18, transform: nil)

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.008), blur: size * 0.03, color: CGColor(gray: 0, alpha: 0.35))
        ctx.addPath(tilePath)
        ctx.setFillColor(cg(theme.background.first ?? .black))
        ctx.fillPath()
        ctx.restoreGState()

        ctx.saveGState()
        ctx.addPath(tilePath)
        ctx.clip()
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        if let bg = CGGradient(colorsSpace: space, colors: theme.background.map(cg) as CFArray, locations: nil) {
            ctx.drawLinearGradient(bg, start: CGPoint(x: 10, y: 10), end: CGPoint(x: 90, y: 90), options: [])
        }

        let tip = CGPoint(x: 41, y: 39)
        if let glow = CGGradient(colorsSpace: space, colors: [accent.copy(alpha: 0.55)!, accent.copy(alpha: 0)!] as CFArray, locations: nil) {
            ctx.drawRadialGradient(glow, startCenter: tip, startRadius: 0, endCenter: tip, endRadius: 42, options: [])
        }

        // State-dependent rings around the cursor tip.
        ctx.setLineCap(.round)
        switch state {
        case .idle:
            ring(ctx, tip, 13, accent, alpha: 0.95, width: 2.6)
            ring(ctx, tip, 22, accent2, alpha: 0.45, width: 2)
        case .clicking(let frame):
            for i in 0..<3 {
                let p = (Double(i) + Double(frame % 4) / 4) / 3
                ring(ctx, tip, 8 + p * 30, i % 2 == 0 ? accent : accent2, alpha: 1 - p, width: 2.6)
            }
        case .waiting:
            ring(ctx, tip, 15, warning, alpha: 0.25, width: 3)
            ctx.addArc(center: tip, radius: 15, startAngle: -.pi / 2, endAngle: .pi, clockwise: false)
            ctx.setStrokeColor(warning)
            ctx.setLineWidth(3)
            ctx.strokePath()
        case .paused:
            ring(ctx, tip, 13, accent, alpha: 0.35, width: 2.4)
        }
        ctx.restoreGState()

        // Hairline edge.
        ctx.addPath(tilePath)
        ctx.setStrokeColor(CGColor(gray: lightTheme ? 0 : 1, alpha: lightTheme ? 0.08 : 0.12))
        ctx.setLineWidth(0.6)
        ctx.strokePath()

        // Cursor arrow.
        let pts: [CGPoint] = [(0, 0), (0, 37), (9.5, 28.5), (16, 43), (22.5, 40), (16, 26), (27.5, 26)]
            .map { CGPoint(x: tip.x + $0.0, y: tip.y + $0.1) }
        let cursor = CGMutablePath()
        cursor.addLines(between: pts)
        cursor.closeSubpath()
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.01), blur: size * 0.025, color: CGColor(gray: 0, alpha: 0.4))
        ctx.addPath(cursor)
        ctx.setLineJoin(.round)
        ctx.setLineWidth(4)
        ctx.setStrokeColor(lightTheme ? CGColor(gray: 1, alpha: 1) : CGColor(gray: 0.05, alpha: 1))
        ctx.strokePath()
        ctx.restoreGState()
        ctx.addPath(cursor)
        ctx.setFillColor(lightTheme ? cg(theme.text) : CGColor(gray: 1, alpha: 1))
        ctx.fillPath()

        if state == .paused {
            let c = CGPoint(x: 73, y: 73)
            ctx.addEllipse(in: CGRect(x: c.x - 12, y: c.y - 12, width: 24, height: 24))
            ctx.setFillColor(warning)
            ctx.fillPath()
            ctx.setFillColor(CGColor(gray: 0.08, alpha: 1))
            ctx.fill(CGRect(x: c.x - 5, y: c.y - 6, width: 3.4, height: 12))
            ctx.fill(CGRect(x: c.x + 1.6, y: c.y - 6, width: 3.4, height: 12))
        }

        ctx.restoreGState()
    }

    private static func ring(_ ctx: CGContext, _ c: CGPoint, _ r: CGFloat, _ color: CGColor, alpha: CGFloat, width: CGFloat) {
        ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        ctx.setStrokeColor(color.copy(alpha: color.alpha * max(0, alpha)) ?? color)
        ctx.setLineWidth(width)
        ctx.strokePath()
    }

    private static func cg(_ color: Color) -> CGColor {
        NSColor(color).usingColorSpace(.sRGB)?.cgColor ?? NSColor(color).cgColor
    }
}
