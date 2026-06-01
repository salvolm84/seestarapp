// Renders a 1024x1024 macOS app icon to the path given on the command line.
// Run: swift tools/make_icon.swift build/icon_1024.png
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    FileHandle.standardError.write("usage: make_icon.swift <out.png>\n".data(using: .utf8)!)
    exit(64)
}
let outURL = URL(fileURLWithPath: CommandLine.arguments[1])

let size: CGFloat = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil,
    width: Int(size), height: Int(size),
    bitsPerComponent: 8, bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

let rect = CGRect(x: 0, y: 0, width: size, height: size)

// Apple's "continuous" squircle radius is ~22.37% of side length.
let corner = size * 0.2237
let squircle = CGPath(roundedRect: rect, cornerWidth: corner, cornerHeight: corner, transform: nil)
ctx.addPath(squircle)
ctx.clip()

// Background: radial gradient from a bright indigo near-center to black at the corners.
let bg = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.20, green: 0.26, blue: 0.62, alpha: 1),
        CGColor(red: 0.07, green: 0.08, blue: 0.22, alpha: 1),
        CGColor(red: 0.01, green: 0.02, blue: 0.06, alpha: 1),
    ] as CFArray,
    locations: [0, 0.55, 1] as [CGFloat]
)!
ctx.drawRadialGradient(
    bg,
    startCenter: CGPoint(x: size * 0.46, y: size * 0.58),
    startRadius: 0,
    endCenter: CGPoint(x: size * 0.5, y: size * 0.5),
    endRadius: size * 0.78,
    options: [.drawsAfterEndLocation]
)

// Scatter background stars (small, slightly varied brightness).
struct Star { let x, y, r, a: CGFloat }
let bgStars: [Star] = [
    Star(x: 0.13, y: 0.78, r: 0.012, a: 0.70),
    Star(x: 0.20, y: 0.42, r: 0.008, a: 0.55),
    Star(x: 0.27, y: 0.86, r: 0.010, a: 0.60),
    Star(x: 0.32, y: 0.22, r: 0.015, a: 0.85),
    Star(x: 0.78, y: 0.84, r: 0.013, a: 0.75),
    Star(x: 0.84, y: 0.65, r: 0.010, a: 0.65),
    Star(x: 0.88, y: 0.30, r: 0.018, a: 0.95),
    Star(x: 0.70, y: 0.13, r: 0.012, a: 0.70),
    Star(x: 0.55, y: 0.18, r: 0.009, a: 0.55),
    Star(x: 0.12, y: 0.26, r: 0.010, a: 0.60),
    Star(x: 0.93, y: 0.12, r: 0.007, a: 0.45),
    Star(x: 0.06, y: 0.55, r: 0.009, a: 0.55),
]
for s in bgStars {
    let cx = size * s.x, cy = size * s.y, rr = size * s.r
    ctx.setFillColor(CGColor(red: 1, green: 0.97, blue: 0.85, alpha: s.a))
    ctx.fillEllipse(in: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2))
}

// Telescope objective: thick off-white ring centered slightly above center.
let lensCenter = CGPoint(x: size * 0.5, y: size * 0.52)
let lensR = size * 0.30
let ringWidth = size * 0.045

// Outer rim glow
let glow = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 0.35),
        CGColor(red: 0.55, green: 0.75, blue: 1.0, alpha: 0.0),
    ] as CFArray,
    locations: [0, 1] as [CGFloat]
)!
ctx.drawRadialGradient(
    glow,
    startCenter: lensCenter, startRadius: lensR * 0.9,
    endCenter: lensCenter, endRadius: lensR * 1.35,
    options: []
)

// Lens interior gradient (the night sky inside the eyepiece)
let lensInsidePath = CGPath(
    ellipseIn: CGRect(x: lensCenter.x - lensR + ringWidth/2,
                      y: lensCenter.y - lensR + ringWidth/2,
                      width: (lensR - ringWidth/2) * 2,
                      height: (lensR - ringWidth/2) * 2),
    transform: nil)
ctx.saveGState()
ctx.addPath(lensInsidePath)
ctx.clip()
let lensInside = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 0.07, green: 0.10, blue: 0.30, alpha: 1),
        CGColor(red: 0.01, green: 0.01, blue: 0.04, alpha: 1),
    ] as CFArray,
    locations: [0, 1] as [CGFloat]
)!
ctx.drawRadialGradient(
    lensInside,
    startCenter: CGPoint(x: lensCenter.x - lensR * 0.15, y: lensCenter.y + lensR * 0.20),
    startRadius: 0,
    endCenter: lensCenter, endRadius: lensR,
    options: []
)

// Stars inside the lens
let innerStars: [Star] = [
    Star(x: 0.42, y: 0.40, r: 0.010, a: 0.95),
    Star(x: 0.58, y: 0.45, r: 0.013, a: 1.00),
    Star(x: 0.36, y: 0.62, r: 0.008, a: 0.80),
    Star(x: 0.55, y: 0.66, r: 0.011, a: 0.90),
    Star(x: 0.48, y: 0.52, r: 0.007, a: 0.75),
    Star(x: 0.63, y: 0.58, r: 0.009, a: 0.85),
]
for s in innerStars {
    let cx = size * s.x, cy = size * s.y, rr = size * s.r
    ctx.setFillColor(CGColor(red: 1, green: 0.97, blue: 0.85, alpha: s.a))
    ctx.fillEllipse(in: CGRect(x: cx - rr, y: cy - rr, width: rr * 2, height: rr * 2))
}

// Crescent moon inside the lens (upper-right)
let moonCenter = CGPoint(x: size * 0.60, y: size * 0.62)
let moonR = size * 0.075
ctx.setFillColor(CGColor(red: 1, green: 0.94, blue: 0.78, alpha: 1))
ctx.fillEllipse(in: CGRect(x: moonCenter.x - moonR, y: moonCenter.y - moonR, width: moonR*2, height: moonR*2))
// Bite out the crescent
ctx.setBlendMode(.destinationOut)
ctx.fillEllipse(in: CGRect(x: moonCenter.x - moonR + moonR*0.55,
                           y: moonCenter.y - moonR + moonR*0.10,
                           width: moonR*2, height: moonR*2))
ctx.setBlendMode(.normal)
ctx.restoreGState()

// Telescope ring itself (drawn over the inside, on top of the rim glow)
ctx.setLineWidth(ringWidth)
let ringGradient = CGGradient(
    colorsSpace: colorSpace,
    colors: [
        CGColor(red: 1.00, green: 1.00, blue: 1.00, alpha: 1),
        CGColor(red: 0.78, green: 0.82, blue: 0.92, alpha: 1),
        CGColor(red: 0.55, green: 0.62, blue: 0.78, alpha: 1),
    ] as CFArray,
    locations: [0, 0.5, 1] as [CGFloat]
)!
ctx.saveGState()
let ringPath = CGMutablePath()
ringPath.addEllipse(in: CGRect(x: lensCenter.x - lensR, y: lensCenter.y - lensR,
                                width: lensR * 2, height: lensR * 2))
ctx.addPath(ringPath)
ctx.replacePathWithStrokedPath()
ctx.clip()
ctx.drawLinearGradient(
    ringGradient,
    start: CGPoint(x: lensCenter.x - lensR, y: lensCenter.y + lensR),
    end:   CGPoint(x: lensCenter.x + lensR, y: lensCenter.y - lensR),
    options: []
)
ctx.restoreGState()

// Output PNG
guard let cgImage = ctx.makeImage() else { exit(2) }
let bitmap = NSBitmapImageRep(cgImage: cgImage)
guard let pngData = bitmap.representation(using: .png, properties: [:]) else { exit(3) }
try pngData.write(to: outURL)
print("Wrote \(outURL.path)")
