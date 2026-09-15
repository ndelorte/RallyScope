// One-off script to generate RallyScope's provisional app icon.
// Run with: swiftc -sdk <macOS SDK> generate_icon.swift -o /tmp/gen_icon && /tmp/gen_icon <output.png>
import CoreGraphics
import ImageIO
import Foundation
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

let size = 1024
let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!

func color(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> CGColor {
    CGColor(red: r, green: g, blue: b, alpha: a)
}

// Deep court-navy to ink-green gradient background — sporty, not "AI purple".
let bgColors = [color(0.043, 0.098, 0.086), color(0.008, 0.031, 0.027)] as CFArray
let bgGradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0, 1])!
ctx.drawLinearGradient(
    bgGradient,
    start: CGPoint(x: 0, y: CGFloat(size)),
    end: CGPoint(x: CGFloat(size), y: 0),
    options: []
)

// Subtle court-line frame (baseline + sideline hint), low-opacity.
ctx.setStrokeColor(color(1, 1, 1, 0.10))
ctx.setLineWidth(10)
ctx.stroke(CGRect(x: 96, y: 96, width: CGFloat(size) - 192, height: CGFloat(size) - 192))

// Tennis-ball seam: two mirrored S-curves, bold white, rounded caps — the
// core mark. Drawn large and off-grid so it reads at small sizes.
let mark = CGMutablePath()
let cx = CGFloat(size) / 2
let cy = CGFloat(size) / 2
let r = CGFloat(size) * 0.40

mark.move(to: CGPoint(x: cx, y: cy - r))
mark.addCurve(
    to: CGPoint(x: cx, y: cy + r),
    control1: CGPoint(x: cx + r * 1.05, y: cy - r * 0.35),
    control2: CGPoint(x: cx - r * 1.05, y: cy + r * 0.35)
)

ctx.addPath(mark)
ctx.setStrokeColor(color(0.976, 0.984, 0.965))
ctx.setLineWidth(CGFloat(size) * 0.072)
ctx.setLineCap(.round)
ctx.strokePath()

// Optic-yellow accent ball on the seam, giving a clear focal point and a
// second, distinctive brand color beyond plain white/navy.
let ballRadius = CGFloat(size) * 0.10
let ballCenter = CGPoint(x: cx, y: cy - r * 0.05)
ctx.setFillColor(color(0.792, 0.945, 0.169))
ctx.fillEllipse(in: CGRect(
    x: ballCenter.x - ballRadius, y: ballCenter.y - ballRadius,
    width: ballRadius * 2, height: ballRadius * 2
))

let image = ctx.makeImage()!
let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"
let url = URL(fileURLWithPath: outputPath)
let dest = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(dest, image, nil)
CGImageDestinationFinalize(dest)
print("Wrote \(outputPath)")
