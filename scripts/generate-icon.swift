#!/usr/bin/env swift
import AppKit
import CoreGraphics

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]

func drawTomatoIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let ctx = NSGraphicsContext.current!.cgContext
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    let scale = size / 512.0

    // Rounded rect background (squircle - macOS style)
    let bgPath = CGPath(roundedRect: rect.insetBy(dx: size * 0.06, dy: size * 0.06),
                         cornerWidth: size * 0.22, cornerHeight: size * 0.22, transform: nil)
    ctx.addPath(bgPath)
    ctx.clip()

    // Red gradient fill
    let gradientColors = [
        CGColor(red: 0.93, green: 0.33, blue: 0.23, alpha: 1.0),
        CGColor(red: 0.85, green: 0.22, blue: 0.15, alpha: 1.0),
        CGColor(red: 0.75, green: 0.15, blue: 0.10, alpha: 1.0),
    ]
    let locations: [CGFloat] = [0.0, 0.5, 1.0]
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: gradientColors as CFArray,
                               locations: locations)!
    ctx.drawLinearGradient(gradient,
                            start: CGPoint(x: rect.midX, y: rect.minY),
                            end: CGPoint(x: rect.midX, y: rect.maxY),
                            options: [])

    // Highlight sheen
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.15))
    let sheenPath = CGPath(ellipseIn: CGRect(x: rect.width * 0.2,
                                              y: rect.height * 0.65,
                                              width: rect.width * 0.45,
                                              height: rect.height * 0.3),
                           transform: nil)
    ctx.addPath(sheenPath)
    ctx.fillPath()

    // Green leaf
    ctx.setFillColor(CGColor(red: 0.30, green: 0.78, blue: 0.35, alpha: 1.0))
    let leafPath = CGMutablePath()
    let leafCenterX = rect.midX
    let leafBottomY = rect.height * 0.88
    leafPath.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    leafPath.addCurve(to: CGPoint(x: leafCenterX - 25 * scale, y: rect.height * 0.72),
                       control1: CGPoint(x: leafCenterX - 10 * scale, y: leafBottomY - 20 * scale),
                       control2: CGPoint(x: leafCenterX - 20 * scale, y: rect.height * 0.78))
    leafPath.addCurve(to: CGPoint(x: leafCenterX, y: leafBottomY),
                       control1: CGPoint(x: leafCenterX - 30 * scale, y: rect.height * 0.66),
                       control2: CGPoint(x: leafCenterX - 5 * scale, y: leafBottomY - 40 * scale))
    ctx.addPath(leafPath)
    ctx.fillPath()

    // Small leaf
    let smallLeafPath = CGMutablePath()
    smallLeafPath.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    smallLeafPath.addCurve(to: CGPoint(x: leafCenterX + 22 * scale, y: rect.height * 0.75),
                            control1: CGPoint(x: leafCenterX + 8 * scale, y: leafBottomY - 15 * scale),
                            control2: CGPoint(x: leafCenterX + 18 * scale, y: rect.height * 0.80))
    smallLeafPath.addCurve(to: CGPoint(x: leafCenterX, y: leafBottomY),
                            control1: CGPoint(x: leafCenterX + 28 * scale, y: rect.height * 0.70),
                            control2: CGPoint(x: leafCenterX + 4 * scale, y: leafBottomY - 35 * scale))
    ctx.addPath(smallLeafPath)
    ctx.fillPath()

    // Dark leaf center line
    ctx.setStrokeColor(CGColor(red: 0.25, green: 0.65, blue: 0.30, alpha: 0.6))
    ctx.setLineWidth(1.5 * scale)
    ctx.move(to: CGPoint(x: leafCenterX, y: leafBottomY))
    ctx.addLine(to: CGPoint(x: leafCenterX, y: rect.height * 0.70))
    ctx.strokePath()

    image.unlockFocus()
    return image
}

func exportIcon() {
    let outputDir = "/Users/huanggang/pomodoro-app/Resources/icon.iconset"
    try? FileManager.default.createDirectory(atPath: outputDir,
                                              withIntermediateDirectories: true)

    for (size, name) in sizes {
        let image = drawTomatoIcon(size: CGFloat(size))
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let pngData = bitmap.representation(using: .png, properties: [:]) else {
            print("Failed to generate \(name)")
            continue
        }
        let path = "\(outputDir)/\(name)"
        try! pngData.write(to: URL(fileURLWithPath: path))
        print("Created \(path)")
    }

    // Create .icns
    let icnsPath = "/Users/huanggang/pomodoro-app/Resources/Pomodoro.icns"
    let task = Process()
    task.launchPath = "/usr/bin/iconutil"
    task.arguments = ["-c", "icns", outputDir, "-o", icnsPath]
    task.launch()
    task.waitUntilExit()
    print("Created \(icnsPath)")

    // Clean up iconset
    try? FileManager.default.removeItem(atPath: outputDir)
}

exportIcon()
