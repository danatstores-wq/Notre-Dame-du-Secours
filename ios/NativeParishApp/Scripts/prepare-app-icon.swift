import AppKit
import CoreGraphics
import Foundation
import ImageIO

guard CommandLine.arguments.count == 3 else {
    fputs("Usage: prepare-app-icon.swift <source-image> <output-png>\n", stderr)
    exit(2)
}

let sourceURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])

guard let source = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
      let sourceImage = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    fputs("Could not open source parish icon at \(sourceURL.path)\n", stderr)
    exit(1)
}

let size = 1024
let colorSpace = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil,
    width: size,
    height: size,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: colorSpace,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else {
    fputs("Could not create the 1024x1024 Core Graphics bitmap.\n", stderr)
    exit(1)
}

let canvas = CGRect(x: 0, y: 0, width: size, height: size)
// Flatten transparency onto the parish navy background.
context.setFillColor(
    red: 11.0 / 255.0,
    green: 29.0 / 255.0,
    blue: 58.0 / 255.0,
    alpha: 1
)
context.fill(canvas)
context.interpolationQuality = .high
context.draw(sourceImage, in: canvas)

guard let renderedImage = context.makeImage() else {
    fputs("Could not render the App Store icon.\n", stderr)
    exit(1)
}

let bitmap = NSBitmapImageRep(cgImage: renderedImage)
guard let png = bitmap.representation(using: .png, properties: [:]) else {
    fputs("Could not encode the App Store icon as PNG.\n", stderr)
    exit(1)
}

try FileManager.default.createDirectory(
    at: outputURL.deletingLastPathComponent(),
    withIntermediateDirectories: true
)
try png.write(to: outputURL, options: .atomic)
print("Prepared opaque 1024x1024 App Store icon at \(outputURL.path)")
