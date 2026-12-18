#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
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
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let ctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
    NSGraphicsContext.current = ctx
    let cg = ctx.cgContext

    cg.clear(CGRect(x: 0, y: 0, width: size, height: size))

    // Apple HIG macOS icon inset (~9.5% margin for 1024 canvas -> 824x824 squircle)
    let inset = size * 0.095
    let squircleRect = CGRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let radius = squircleRect.width * 0.225
    let squirclePath = CGPath(roundedRect: squircleRect, cornerWidth: radius, cornerHeight: radius, transform: nil)

    // Subtle outer ambient shadow
    cg.saveGState()
    cg.setShadow(
        offset: CGSize(width: 0, height: -size * 0.018),
        blur: size * 0.04,
        color: CGColor(red: 0.15, green: 0.02, blue: 0.01, alpha: 0.35)
    )
    cg.setFillColor(CGColor(red: 238.0 / 255.0, green: 52.0 / 255.0, blue: 36.0 / 255.0, alpha: 1.0))
    cg.addPath(squirclePath)
    cg.fillPath()
    cg.restoreGState()

    // Clip to squircle for gradient & Liquid Glass specular layers
    cg.saveGState()
    cg.addPath(squirclePath)
    cg.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let baseColors = [
        CGColor(red: 252.0 / 255.0, green: 88.0 / 255.0, blue: 68.0 / 255.0, alpha: 1.0),
        CGColor(red: 238.0 / 255.0, green: 52.0 / 255.0, blue: 36.0 / 255.0, alpha: 1.0),
        CGColor(red: 192.0 / 255.0, green: 28.0 / 255.0, blue: 18.0 / 255.0, alpha: 1.0)
    ] as CFArray
    let locations: [CGFloat] = [0.0, 0.52, 1.0]
    if let baseGrad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: locations) {
        cg.drawLinearGradient(
            baseGrad,
            start: CGPoint(x: squircleRect.minX, y: squircleRect.maxY),
            end: CGPoint(x: squircleRect.maxX, y: squircleRect.minY),
            options: []
        )
    }

    // Liquid Glass top specular highlight sheen
    let sheenRect = CGRect(
        x: squircleRect.minX - squircleRect.width * 0.15,
        y: squircleRect.midY + squircleRect.height * 0.04,
        width: squircleRect.width * 1.3,
        height: squircleRect.height * 0.72
    )
    cg.saveGState()
    cg.addEllipse(in: sheenRect)
    cg.clip()
    let sheenColors = [
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.44),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.03)
    ] as CFArray
    if let sheenGrad = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0.0, 1.0]) {
        cg.drawLinearGradient(
            sheenGrad,
            start: CGPoint(x: squircleRect.midX, y: squircleRect.maxY),
            end: CGPoint(x: squircleRect.midX, y: squircleRect.midY),
            options: []
        )
    }
    cg.restoreGState()

    // Crisp inner Liquid Glass specular rim
    cg.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.42))
    cg.setLineWidth(max(1.0, size * 0.012))
    cg.addPath(squirclePath)
    cg.strokePath()

    // Crisp white «М» glyph
    let fontSize = squircleRect.width * 0.56
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center

    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.012)
    shadow.shadowBlurRadius = size * 0.025
    shadow.shadowColor = NSColor(calibratedWhite: 0.0, alpha: 0.25)

    let attrs: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: NSColor.white,
        .paragraphStyle: paragraph,
        .shadow: shadow
    ]
    let glyph = NSAttributedString(string: "М", attributes: attrs)
    let glyphSize = glyph.size()
    let drawRect = CGRect(
        x: squircleRect.midX - glyphSize.width / 2.0,
        y: squircleRect.midY - glyphSize.height / 2.0 - size * 0.01,
        width: glyphSize.width,
        height: glyphSize.height
    )
    glyph.draw(in: drawRect)

    cg.restoreGState()
    NSGraphicsContext.restoreGraphicsState()

    return rep.representation(using: .png, properties: [:])
}

let specs: [(name: String, px: Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for spec in specs {
    guard let png = renderIcon(pixelSize: spec.px) else {
        fputs("Failed to render \(spec.name)\n", stderr)
        exit(1)
    }
    let outURL = URL(fileURLWithPath: iconsetPath).appendingPathComponent(spec.name)
    try png.write(to: outURL)
}
