// Pano uygulama simgesini çizer: swift make_icon.swift <çıktı.png>
import AppKit

let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon_1024.png"

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

// 1) macOS ızgarasına göre gövde (824×824, köşe ~185) + gölge
let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let bodyPath = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
color(0x3B6CFF).setFill()
bodyPath.fill()
ctx.restoreGState()

ctx.saveGState()
bodyPath.addClip()
NSGradient(colors: [color(0x6E5BFF), color(0x3A7BFF), color(0x22B8F0)],
           atLocations: [0, 0.55, 1], colorSpace: .sRGB)!.draw(in: body, angle: 70)
// üst parlama
NSGradient(colors: [NSColor.white.withAlphaComponent(0.28), NSColor.white.withAlphaComponent(0)])!
    .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
ctx.restoreGState()

// 2) Arkadaki kart (geçmiş hissi)
func card(_ rect: NSRect, alpha: CGFloat, rotate: CGFloat) {
    ctx.saveGState()
    ctx.translateBy(x: rect.midX, y: rect.midY)
    ctx.rotate(by: rotate * .pi / 180)
    ctx.translateBy(x: -rect.midX, y: -rect.midY)
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.25).cgColor)
    NSColor.white.withAlphaComponent(alpha).setFill()
    NSBezierPath(roundedRect: rect, xRadius: 56, yRadius: 56).fill()
    ctx.restoreGState()
}
card(NSRect(x: 318, y: 232, width: 420, height: 520), alpha: 0.45, rotate: -9)

// 3) Ana pano tahtası
let board = NSRect(x: 292, y: 200, width: 440, height: 560)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: NSColor.black.withAlphaComponent(0.3).cgColor)
let boardPath = NSBezierPath(roundedRect: board, xRadius: 60, yRadius: 60)
NSGradient(colors: [color(0xFFFFFF), color(0xEEF2FA)])!.draw(in: boardPath, angle: -90)
ctx.restoreGState()

// 4) Klips
let clip = NSRect(x: 412, y: 710, width: 200, height: 96)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 12, color: NSColor.black.withAlphaComponent(0.3).cgColor)
NSGradient(colors: [color(0x5A6478), color(0x323A4A)])!.draw(in: NSBezierPath(roundedRect: clip, xRadius: 30, yRadius: 30), angle: -90)
ctx.restoreGState()
color(0xFFFFFF, 0.9).setFill()
NSBezierPath(ovalIn: NSRect(x: 492, y: 770, width: 40, height: 22)).fill()

// 5) İçerik: metin satırları
let lineColor = color(0x3A7BFF, 0.85)
let lines: [(CGFloat, CGFloat)] = [(640, 300), (590, 240), (540, 280)]
for (y, w) in lines {
    lineColor.setFill()
    NSBezierPath(roundedRect: NSRect(x: 352, y: y, width: w, height: 28), xRadius: 14, yRadius: 14).fill()
}

// 6) İçerik: görsel küçük resmi (dağ + güneş)
let photo = NSRect(x: 352, y: 268, width: 320, height: 220)
ctx.saveGState()
let photoPath = NSBezierPath(roundedRect: photo, xRadius: 30, yRadius: 30)
photoPath.addClip()
NSGradient(colors: [color(0xBFE3FF), color(0x8CC8FF)])!.draw(in: photo, angle: -90)
color(0xFFC94A).setFill()
NSBezierPath(ovalIn: NSRect(x: 572, y: 400, width: 56, height: 56)).fill()
let back = NSBezierPath()
back.move(to: NSPoint(x: 352, y: 268)); back.line(to: NSPoint(x: 470, y: 420))
back.line(to: NSPoint(x: 560, y: 320)); back.line(to: NSPoint(x: 600, y: 268)); back.close()
color(0x4A9A6E).setFill(); back.fill()
let front = NSBezierPath()
front.move(to: NSPoint(x: 470, y: 268)); front.line(to: NSPoint(x: 580, y: 380))
front.line(to: NSPoint(x: 672, y: 290)); front.line(to: NSPoint(x: 672, y: 268)); front.close()
color(0x2F7D57).setFill(); front.fill()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print("yazıldı: \(out)")
