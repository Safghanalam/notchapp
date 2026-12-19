import AppKit
import ImageIO
import UniformTypeIdentifiers

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: make-icon.swift <output-icns-path>\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let sizes = [16, 32, 64, 128, 256, 512, 1024]

func renderIconImage(pixelSize: Int) -> CGImage? {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )
    guard let bitmap = rep, let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        return nil
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context

    let s = CGFloat(pixelSize)
    let pad = s * 0.08
    let bgRect = NSRect(x: pad, y: pad, width: s - pad * 2, height: s - pad * 2)
    let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: s * 0.22, yRadius: s * 0.22)

    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.14, green: 0.16, blue: 0.22, alpha: 1),
        NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.06, alpha: 1)
    ])!
    gradient.draw(in: bgPath, angle: -90)

    // Subtle glass sheen border
    NSColor.white.withAlphaComponent(0.18).setStroke()
    bgPath.lineWidth = max(1, s * 0.014)
    bgPath.stroke()

    // Glowing liquid-glass top shelf behind the notch
    let shelfW = s * 0.64
    let shelfH = s * 0.30
    let shelfRect = NSRect(x: (s - shelfW) / 2, y: s * 0.43, width: shelfW, height: shelfH)
    let shelfPath = NSBezierPath(roundedRect: shelfRect, xRadius: s * 0.08, yRadius: s * 0.08)
    let shelfGrad = NSGradient(colors: [
        NSColor(calibratedRed: 0.38, green: 0.62, blue: 1.0, alpha: 0.55),
        NSColor(calibratedRed: 0.68, green: 0.46, blue: 0.98, alpha: 0.35)
    ])!
    shelfGrad.draw(in: shelfPath, angle: -45)
    NSColor.white.withAlphaComponent(0.45).setStroke()
    shelfPath.lineWidth = max(1, s * 0.012)
    shelfPath.stroke()

    // Obsidian notch cutout centered at top
    let notchW = s * 0.34
    let notchH = s * 0.16
    let notchRect = NSRect(x: (s - notchW) / 2, y: s * 0.72, width: notchW, height: notchH)
    let notchPath = NSBezierPath(roundedRect: notchRect, xRadius: s * 0.045, yRadius: s * 0.045)
    NSColor.black.setFill()
    notchPath.fill()

    // Three subtle accent bars inside the shelf
    let barColors: [NSColor] = [
        NSColor.white.withAlphaComponent(0.9),
        NSColor.white.withAlphaComponent(0.75),
        NSColor.white.withAlphaComponent(0.55)
    ]
    let barW = s * 0.055
    let barGap = s * 0.032
    let startX = (s - (barW * 3 + barGap * 2)) / 2
    let heights: [CGFloat] = [0.09, 0.14, 0.07]
    for i in 0..<3 {
        let bh = s * heights[i]
        let rect = NSRect(x: startX + CGFloat(i) * (barW + barGap), y: s * 0.51, width: barW, height: bh)
        barColors[i].setFill()
        NSBezierPath(roundedRect: rect, xRadius: barW / 2, yRadius: barW / 2).fill()
    }

    NSGraphicsContext.restoreGraphicsState()
    return bitmap.cgImage
}

guard let dest = CGImageDestinationCreateWithURL(outputURL as CFURL, UTType.icns.identifier as CFString, sizes.count, nil) else {
    fputs("Failed to create ICNS destination\n", stderr)
    exit(1)
}

for size in sizes {
    if let cg = renderIconImage(pixelSize: size) {
        CGImageDestinationAddImage(dest, cg, nil)
    }
}

guard CGImageDestinationFinalize(dest) else {
    fputs("Failed to finalize ICNS\n", stderr)
    exit(1)
}

