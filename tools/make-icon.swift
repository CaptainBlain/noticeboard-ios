// Renders the app icon: a vermilion note pinned to warm paper.
// Run with: swift tools/make-icon.swift App/Assets.xcassets/AppIcon.appiconset/icon-1024.png
import AppKit

let size = 1024
let output = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon-1024.png"
let space = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { exit(1) }

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

// Paper background with a soft vertical gradient.
let background = CGGradient(colorsSpace: space, colors: [rgb(0xF8F3EA), rgb(0xEADFCB)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(background, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])

// Back note, slightly rotated.
func note(rect: CGRect, angle: CGFloat, colors: [CGColor]) {
    ctx.saveGState()
    ctx.translateBy(x: rect.midX, y: rect.midY)
    ctx.rotate(by: angle * .pi / 180)
    let r = CGRect(x: -rect.width / 2, y: -rect.height / 2, width: rect.width, height: rect.height)
    ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 40, color: rgb(0x000000, 0.22))
    let path = CGPath(roundedRect: r, cornerWidth: 56, cornerHeight: 56, transform: nil)
    ctx.addPath(path)
    ctx.setFillColor(colors[0])
    ctx.fillPath()
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.addPath(path)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: r.minX, y: r.maxY), end: CGPoint(x: r.maxX, y: r.minY), options: [])
    // Lines of "text" on the note.
    ctx.setFillColor(rgb(0xFFFFFF, 0.9))
    ctx.fill(CGRect(x: r.minX + 70, y: r.maxY - 200, width: r.width * 0.62, height: 46))
    ctx.setFillColor(rgb(0xFFFFFF, 0.55))
    ctx.fill(CGRect(x: r.minX + 70, y: r.maxY - 280, width: r.width * 0.45, height: 30))
    ctx.fill(CGRect(x: r.minX + 70, y: r.maxY - 330, width: r.width * 0.52, height: 30))
    ctx.restoreGState()
}

note(rect: CGRect(x: 250, y: 200, width: 480, height: 600), angle: 9, colors: [rgb(0x2F7F7A), rgb(0x1F5652)])
note(rect: CGRect(x: 290, y: 170, width: 480, height: 600), angle: -6, colors: [rgb(0xD5543A), rgb(0x9E3220)])

// Pin.
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 20, color: rgb(0x000000, 0.3))
ctx.setFillColor(rgb(0x1E1A16))
ctx.fillEllipse(in: CGRect(x: 478, y: 690, width: 92, height: 92))
ctx.setShadow(offset: .zero, blur: 0, color: nil)
ctx.setFillColor(rgb(0xFFFFFF, 0.35))
ctx.fillEllipse(in: CGRect(x: 498, y: 730, width: 30, height: 30))

guard let image = ctx.makeImage() else { exit(1) }
let rep = NSBitmapImageRep(cgImage: image)
guard let png = rep.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: URL(fileURLWithPath: output))
print("Wrote \(output)")
