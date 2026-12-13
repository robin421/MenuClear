#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Renders MenuClear Approved Logo 3 (Glacial Cascade) cleanly into macOS AppIcon.appiconset
guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate-appicon.swift <Assets.xcassets path>\n", stderr)
    exit(1)
}

let assetsPath = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let iconsetPath = assetsPath.appendingPathComponent("AppIcon.appiconset", isDirectory: true)
let fm = FileManager.default
try fm.createDirectory(at: iconsetPath, withIntermediateDirectories: true)

func renderGlacialCascadePNG(pixelSize: Int, to url: URL) throws {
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

    // macOS standard icon inset (~9.5% margin inside 1024px canvas)
    let inset = s * 0.095
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let radius = rect.width * 0.228
    let bgPath = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Soft glacial drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.016),
        blur: s * 0.032,
        color: CGColor(red: 0.008, green: 0.28, blue: 0.56, alpha: 0.26)
    )
    ctx.addPath(bgPath)
    ctx.setFillColor(CGColor(red: 0.88, green: 0.96, blue: 1.0, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Soft glacial ice-blue base tile gradient (#F2FCFF -> #CDEEFF)
    ctx.saveGState()
    ctx.addPath(bgPath)
    ctx.clip()
    let baseColors = [
        CGColor(red: 0.949, green: 0.988, blue: 1.0, alpha: 1.0),
        CGColor(red: 0.804, green: 0.933, blue: 1.0, alpha: 1.0)
    ] as CFArray
    if let grad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0, 1]) {
        ctx.drawLinearGradient(
            grad,
            start: CGPoint(x: rect.midX, y: rect.minY),
            end: CGPoint(x: rect.midX, y: rect.maxY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Subtle crisp ice border
    ctx.addPath(bgPath)
    ctx.setStrokeColor(CGColor(red: 0.047, green: 0.588, blue: 0.925, alpha: 0.22))
    ctx.setLineWidth(max(1, rect.width * 0.02))
    ctx.strokePath()

    // Helper for 64x64 normalized coordinate mapping into `rect`
    func r(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
        let u = rect.width / 64.0
        return CGRect(x: rect.minX + x * u, y: rect.minY + y * u, width: w * u, height: h * u)
    }
    let u = rect.width / 64.0

    // 1. Back tucked translucent cyan pane
    let backRect = r(10, 18, 24, 28)
    let backPath = CGPath(roundedRect: backRect, cornerWidth: 9 * u, cornerHeight: 9 * u, transform: nil)
    ctx.addPath(backPath)
    ctx.setFillColor(CGColor(red: 0.047, green: 0.588, blue: 0.925, alpha: 0.24))
    ctx.fillPath()

    // 2. Middle frosted cyan pane
    let midRect = r(17, 15, 26, 34)
    let midPath = CGPath(roundedRect: midRect, cornerWidth: 10 * u, cornerHeight: 10 * u, transform: nil)
    ctx.addPath(midPath)
    ctx.setFillColor(CGColor(red: 0.047, green: 0.588, blue: 0.925, alpha: 0.46))
    ctx.fillPath()

    // 3. Front crystal glacial cyan-blue glass pane (#38D6EE -> #0C96EC -> #025CC4)
    let frontRect = r(24, 12, 30, 40)
    let frontPath = CGPath(roundedRect: frontRect, cornerWidth: 11 * u, cornerHeight: 11 * u, transform: nil)

    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: -1.5 * u, height: -2.2 * u),
        blur: 5.5 * u,
        color: CGColor(red: 0.008, green: 0.361, blue: 0.769, alpha: 0.28)
    )
    ctx.addPath(frontPath)
    ctx.setFillColor(CGColor(red: 0.047, green: 0.588, blue: 0.925, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(frontPath)
    ctx.clip()
    let frontColors = [
        CGColor(red: 0.220, green: 0.839, blue: 0.933, alpha: 1.0),
        CGColor(red: 0.047, green: 0.588, blue: 0.925, alpha: 1.0),
        CGColor(red: 0.008, green: 0.361, blue: 0.769, alpha: 1.0)
    ] as CFArray
    if let fGrad = CGGradient(colorsSpace: colorSpace, colors: frontColors, locations: [0, 0.52, 1]) {
        ctx.drawLinearGradient(
            fGrad,
            start: CGPoint(x: frontRect.minX, y: frontRect.minY),
            end: CGPoint(x: frontRect.maxX, y: frontRect.maxY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Specular glass highlight rim on front pane
    ctx.addPath(frontPath)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.65))
    ctx.setLineWidth(max(0.8, 1.3 * u))
    ctx.strokePath()

    // Crisp white optical fold chevron
    let chevron = CGMutablePath()
    chevron.move(to: CGPoint(x: rect.minX + 41.5 * u, y: rect.minY + 26 * u))
    chevron.addLine(to: CGPoint(x: rect.minX + 35 * u, y: rect.minY + 32 * u))
    chevron.addLine(to: CGPoint(x: rect.minX + 41.5 * u, y: rect.minY + 38 * u))
    ctx.addPath(chevron)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.98))
    ctx.setLineWidth(max(1.5, 3.3 * u))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.strokePath()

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
    try renderGlacialCascadePNG(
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
print("Generated Glacial Cascade AppIcon.appiconset at \(iconsetPath.path)")
