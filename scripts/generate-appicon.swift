#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders MenuClear Approved Logo C (Precision Sweep) cleanly into macOS AppIcon.appiconset
guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-appicon.swift <Assets.xcassets path>\n", stderr)
    exit(1)
}

let assetsPath = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let iconsetPath = assetsPath.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
let fm = FileManager.default
try fm.createDirectory(at: iconsetPath, withIntermediateDirectories: true)

func renderPrecisionSweepPNG(pixelSize: Int, to url: URL) throws {
    let s = CGFloat(pixelSize)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: pixelSize,
        height: pixelSize,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { fatalError("Cannot create CGContext") }

    // Flip to top-left origin so geometry matches SwiftUI / SVG exactly
    ctx.translateBy(x: 0, y: s)
    ctx.scaleBy(x: 1, y: -1)

    // macOS standard icon inset (~9.5% margin inside 1024px canvas so Finder squircle sits gracefully)
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.228
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Drop shadow behind icon tile
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.018), blur: s * 0.035, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.34))
    ctx.addPath(bgPath)
    ctx.setFillColor(CGColor(red: 0.11, green: 0.12, blue: 0.14, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    // Machined dark titanium gradient fill
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let bgColors = [
        CGColor(red: 0.172, green: 0.184, blue: 0.212, alpha: 1.0),
        CGColor(red: 0.075, green: 0.082, blue: 0.098, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.minX, y: rect.minY),
            end: CGPoint(x: rect.maxX, y: rect.maxY),
            options: []
        )
    }

    // Subtle specular coral aura behind blade
    let glowColors = [
        CGColor(red: 0.941, green: 0.392, blue: 0.286, alpha: 0.22),
        CGColor(red: 0.941, green: 0.392, blue: 0.286, alpha: 0.0)
    ] as CFArray
    if let glow = CGGradient(colorsSpace: colorSpace, colors: glowColors, locations: [0, 1]) {
        ctx.drawRadialGradient(
            glow,
            startCenter: CGPoint(x: rect.midX + rect.width * 0.06, y: rect.midY),
            startRadius: 0,
            endCenter: CGPoint(x: rect.midX + rect.width * 0.06, y: rect.midY),
            endRadius: rect.width * 0.44,
            options: []
        )
    }
    ctx.restoreGState()

    // Crisp rim stroke
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.18))
    ctx.setLineWidth(max(1, rect.width * 0.02))
    ctx.strokePath()

    // Architectural capsule menu bar track
    let trackW = rect.width * 0.69
    let trackH = rect.height * 0.31
    let trackRect = CGRect(
        x: rect.midX - trackW / 2,
        y: rect.midY - trackH / 2,
        width: trackW,
        height: trackH
    )
    let trackPath = CGPath(roundedRect: trackRect, cornerWidth: trackH / 2, cornerHeight: trackH / 2, transform: nil)
    ctx.addPath(trackPath)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.065))
    ctx.fillPath()
    ctx.addPath(trackPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.17))
    ctx.setLineWidth(max(0.8, rect.width * 0.018))
    ctx.strokePath()

    // Left receding dots
    let dotR = rect.width * 0.035
    let d1 = CGPoint(x: rect.minX + rect.width * 0.28, y: rect.midY)
    let d2 = CGPoint(x: rect.minX + rect.width * 0.39, y: rect.midY)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.24))
    ctx.fillEllipse(in: CGRect(x: d1.x - dotR, y: d1.y - dotR, width: dotR * 2, height: dotR * 2))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.42))
    ctx.fillEllipse(in: CGRect(x: d2.x - dotR, y: d2.y - dotR, width: dotR * 2, height: dotR * 2))

    // Luminous Braun Signal Coral diagonal sweep blade with silky rounded caps
    ctx.saveGState()
    let rawBlade = CGMutablePath()
    rawBlade.move(to: CGPoint(x: rect.minX + rect.width * 0.555, y: rect.minY + rect.height * 0.215))
    rawBlade.addLine(to: CGPoint(x: rect.minX + rect.width * 0.460, y: rect.minY + rect.height * 0.785))
    let strokedBlade = rawBlade.copy(
        strokingWithWidth: max(1.5, rect.width * 0.056),
        lineCap: .round,
        lineJoin: .round,
        miterLimit: 10
    )
    ctx.addPath(strokedBlade)
    ctx.clip()
    let bladeColors = [
        CGColor(red: 1.0, green: 0.471, blue: 0.353, alpha: 1.0),
        CGColor(red: 0.820, green: 0.239, blue: 0.141, alpha: 1.0)
    ] as CFArray
    if let bGrad = CGGradient(colorsSpace: colorSpace, colors: bladeColors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            bGrad,
            start: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.20),
            end: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.80),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Serene coral precision status dot on right
    let rightDotR = rect.width * 0.054
    let d3 = CGPoint(x: rect.minX + rect.width * 0.705, y: rect.midY)
    ctx.setFillColor(CGColor(red: 1.0, green: 0.471, blue: 0.353, alpha: 1.0))
    ctx.fillEllipse(in: CGRect(x: d3.x - rightDotR, y: d3.y - rightDotR, width: rightDotR * 2, height: rightDotR * 2))

    guard let cgImage = ctx.makeImage() else { fatalError("Cannot create CGImage") }
    let rep = NSBitmapImageRep(cgImage: cgImage)
    guard let pngData = rep.representation(using: .png, properties: [:]) else { fatalError("Cannot encode PNG") }
    try pngData.write(to: url)
}

let specs: [(size: Int, scale: Int, filename: String)] = [
    (16, 1, "icon_16x16.png"),
    (16, 2, "icon_16x16@2x.png"),
    (32, 1, "icon_32x32.png"),
    (32, 2, "icon_32x32@2x.png"),
    (128, 1, "icon_128x128.png"),
    (128, 2, "icon_128x128@2x.png"),
    (256, 1, "icon_256x256.png"),
    (256, 2, "icon_256x256@2x.png"),
    (512, 1, "icon_512x512.png"),
    (512, 2, "icon_512x512@2x.png")
]

for spec in specs {
    try renderPrecisionSweepPNG(
        pixelSize: spec.size * spec.scale,
        to: iconsetPath.appendingPathComponent(spec.filename)
    )
}

let assetsContents = """
{
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try assetsContents.write(to: assetsPath.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

let imagesJSON = specs.map { spec in
    """
        {
          "filename" : "\(spec.filename)",
          "idiom" : "mac",
          "scale" : "\(spec.scale)x",
          "size" : "\(spec.size)x\(spec.size)"
        }
    """
}.joined(separator: ",\n")

let iconsetContents = """
{
  "images" : [
\(imagesJSON)
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try iconsetContents.write(to: iconsetPath.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("Generated AppIcon.appiconset at \(iconsetPath.path)")
