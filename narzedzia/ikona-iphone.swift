import AppKit
// Ikona iPhone'a: pełny kwadrat bez przezroczystości (narożniki dorysowuje iOS).
// Ten sam kolor i motyw co na Macu, rysowany własnymi kształtami.
let s = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: s, pixelsHigh: s, bitsPerSample: 8, samplesPerPixel: 4,
                           hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let pom = NSColor(srgbRed: 0.84, green: 0.42, blue: 0.20, alpha: 1)
pom.setFill(); NSRect(x: 0, y: 0, width: s, height: s).fill()
NSGraphicsContext.current!.cgContext.translateBy(x: -14, y: 0) // środek grupy kartek na środku ikony
// tylna kartka, lekko przesunięta i obrócona
let ctx = NSGraphicsContext.current!.cgContext
ctx.saveGState()
ctx.translateBy(x: 560, y: 500); ctx.rotate(by: -0.10); ctx.translateBy(x: -560, y: -500)
NSColor(white: 1, alpha: 0.55).setFill()
NSBezierPath(roundedRect: NSRect(x: 360, y: 225, width: 380, height: 540), xRadius: 64, yRadius: 64).fill()
ctx.restoreGState()
// przednia kartka
NSColor.white.setFill()
NSBezierPath(roundedRect: NSRect(x: 290, y: 255, width: 400, height: 560), xRadius: 64, yRadius: 64).fill()
// linie tekstu
pom.setFill()
for (i, w) in [250, 250, 210, 140].enumerated() {
    NSBezierPath(roundedRect: NSRect(x: 365, y: 665 - i * 92, width: w, height: 40), xRadius: 20, yRadius: 20).fill()
}
NSGraphicsContext.current = nil
// bez kanału alfa, tak jak wymaga App Store i iOS
let jpg = rep.representation(using: .jpeg, properties: [.compressionFactor: 1.0])!
let flat = NSBitmapImageRep(data: jpg)!
try! flat.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
