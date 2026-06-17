#!/usr/bin/env swift
import AppKit
import CoreGraphics

let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"), (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"), (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"), (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"), (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"), (1024, "icon_512x512@2x.png"),
]

func drawIcon(size: CGFloat) -> NSImage {
    let img = NSImage(size: NSSize(width: size, height: size))
    img.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { img.unlockFocus(); return img }
    let r = CGRect(x: 0, y: 0, width: size, height: size)
    let s = size / 512.0  // scale factor

    // --- Tomato body (red rounded squircle) ---
    let bodyInset = size * 0.06
    let body = CGPath(roundedRect: r.insetBy(dx: bodyInset, dy: bodyInset),
                       cornerWidth: size * 0.22, cornerHeight: size * 0.22, transform: nil)
    ctx.addPath(body); ctx.clip()

    let tomatoColors = [
        CGColor(red: 0.93, green: 0.30, blue: 0.20, alpha: 1),
        CGColor(red: 0.80, green: 0.20, blue: 0.12, alpha: 1),
        CGColor(red: 0.68, green: 0.12, blue: 0.08, alpha: 1),
    ]
    let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: tomatoColors as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: r.midX, y: r.minY),
                           end: CGPoint(x: r.midX, y: r.maxY), options: [])

    // Highlight
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.12))
    ctx.addEllipse(in: CGRect(x: r.midX - 80*s, y: r.maxY - 150*s, width: 140*s, height: 90*s))
    ctx.fillPath()

    // --- Clock face (white circle on tomato body) ---
    let clockR = size * 0.22
    let clockCenter = CGPoint(x: r.midX, y: r.midY + 15*s)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
    ctx.addEllipse(in: CGRect(x: clockCenter.x - clockR, y: clockCenter.y - clockR,
                               width: clockR*2, height: clockR*2))
    ctx.fillPath()

    // Clock border
    ctx.setStrokeColor(CGColor(red: 0.3, green: 0.3, blue: 0.3, alpha: 0.25))
    ctx.setLineWidth(3*s)
    ctx.addEllipse(in: CGRect(x: clockCenter.x - clockR, y: clockCenter.y - clockR,
                               width: clockR*2, height: clockR*2))
    ctx.strokePath()

    // Tick marks
    let innerR = clockR * 0.82
    let outerR = clockR * 0.95
    ctx.setStrokeColor(CGColor(red: 0.25, green: 0.25, blue: 0.25, alpha: 0.7))
    ctx.setLineWidth(3*s); ctx.setLineCap(.round)
    for i in 0..<12 {
        let a = CGFloat(i) * .pi / 6 - .pi / 2
        let isHour = i % 3 == 0
        let ir = isHour ? innerR * 0.88 : innerR * 0.94
        let p1 = CGPoint(x: clockCenter.x + cos(a)*ir, y: clockCenter.y + sin(a)*ir)
        let p2 = CGPoint(x: clockCenter.x + cos(a)*outerR, y: clockCenter.y + sin(a)*outerR)
        ctx.move(to: p1); ctx.addLine(to: p2); ctx.strokePath()
    }

    // Hour hand (pointing to ~10)
    let hAngle: CGFloat = -.pi / 3  // 10 o'clock
    ctx.setStrokeColor(CGColor(red: 0.2, green: 0.2, blue: 0.2, alpha: 0.85))
    ctx.setLineWidth(5*s); ctx.setLineCap(.round)
    ctx.move(to: clockCenter)
    ctx.addLine(to: CGPoint(x: clockCenter.x + cos(hAngle)*innerR*0.55,
                             y: clockCenter.y + sin(hAngle)*innerR*0.55))
    ctx.strokePath()

    // Minute hand (pointing to ~2)
    let mAngle: CGFloat = .pi / 6   // 2 o'clock
    ctx.setLineWidth(3.5*s)
    ctx.move(to: clockCenter)
    ctx.addLine(to: CGPoint(x: clockCenter.x + cos(mAngle)*innerR*0.75,
                             y: clockCenter.y + sin(mAngle)*innerR*0.75))
    ctx.strokePath()

    // Center dot
    ctx.setFillColor(CGColor(red: 0.8, green: 0.2, blue: 0.15, alpha: 1))
    ctx.addEllipse(in: CGRect(x: clockCenter.x - 5*s, y: clockCenter.y - 5*s,
                               width: 10*s, height: 10*s))
    ctx.fillPath()

    // --- Green leaf on top ---
    ctx.setFillColor(CGColor(red: 0.28, green: 0.76, blue: 0.32, alpha: 1))
    let leafPath = CGMutablePath()
    let top = r.maxY - 10*s
    leafPath.move(to: CGPoint(x: r.midX, y: top))
    leafPath.addCurve(to: CGPoint(x: r.midX - 30*s, y: top - 60*s),
                       control1: CGPoint(x: r.midX - 12*s, y: top - 20*s),
                       control2: CGPoint(x: r.midX - 25*s, y: top - 40*s))
    leafPath.addCurve(to: CGPoint(x: r.midX, y: top),
                       control1: CGPoint(x: r.midX - 35*s, y: top - 75*s),
                       control2: CGPoint(x: r.midX - 6*s, y: top - 45*s))
    ctx.addPath(leafPath); ctx.fillPath()

    let leaf2 = CGMutablePath()
    leaf2.move(to: CGPoint(x: r.midX, y: top))
    leaf2.addCurve(to: CGPoint(x: r.midX + 26*s, y: top - 55*s),
                    control1: CGPoint(x: r.midX + 10*s, y: top - 18*s),
                    control2: CGPoint(x: r.midX + 22*s, y: top - 38*s))
    leaf2.addCurve(to: CGPoint(x: r.midX, y: top),
                    control1: CGPoint(x: r.midX + 32*s, y: top - 70*s),
                    control2: CGPoint(x: r.midX + 5*s, y: top - 40*s))
    ctx.addPath(leaf2); ctx.fillPath()

    // Leaf stem
    ctx.setStrokeColor(CGColor(red: 0.2, green: 0.55, blue: 0.25, alpha: 0.7))
    ctx.setLineWidth(2*s)
    ctx.move(to: CGPoint(x: r.midX, y: top))
    ctx.addLine(to: CGPoint(x: r.midX, y: top - 25*s))
    ctx.strokePath()

    img.unlockFocus()
    return img
}

// Generate
let outDir = "/Users/huanggang/pomodoro-app/Resources/icon.iconset"
try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

for (sz, name) in sizes {
    let image = drawIcon(size: CGFloat(sz))
    guard let tiff = image.tiffRepresentation,
          let bmp = NSBitmapImageRep(data: tiff),
          let png = bmp.representation(using: .png, properties: [:]) else { continue }
    try! png.write(to: URL(fileURLWithPath: "\(outDir)/\(name)"))
    print("Created \(name)")
}

let icnsPath = "/Users/huanggang/pomodoro-app/Resources/Pomodoro.icns"
let task = Process()
task.launchPath = "/usr/bin/iconutil"
task.arguments = ["-c", "icns", outDir, "-o", icnsPath]
task.launch(); task.waitUntilExit()
print("Created Pomodoro.icns")
try? FileManager.default.removeItem(atPath: outDir)
