// Draws the app icon: a clock on a light tile. Usage: swift icon.swift out.png
import AppKit
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(starting: NSColor(red: 0.36, green: 0.62, blue: 0.98, alpha: 1),
           ending: NSColor(red: 0.16, green: 0.34, blue: 0.82, alpha: 1))!.draw(in: tile, angle: -90)
NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: 252, y: 252, width: 520, height: 520)).fill()
let hands = NSBezierPath()
hands.move(to: NSPoint(x: 512, y: 690))
hands.line(to: NSPoint(x: 512, y: 512))
hands.line(to: NSPoint(x: 640, y: 438))
hands.lineWidth = 44
hands.lineCapStyle = .round
hands.lineJoinStyle = .round
NSColor(red: 0.12, green: 0.2, blue: 0.42, alpha: 1).setStroke()
hands.stroke()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
