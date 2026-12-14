import AppKit

let size: CGFloat = 1024
let img = NSImage(size: NSSize(width: size, height: size))
img.lockFocus()

let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
NSGradient(colors: [NSColor(calibratedRed: 0.42, green: 0.55, blue: 1.0, alpha: 1),
                    NSColor(calibratedRed: 0.52, green: 0.32, blue: 0.95, alpha: 1)])!.draw(in: tile, angle: -60)

let pad = NSBezierPath(roundedRect: NSRect(x: 235, y: 300, width: 554, height: 424), xRadius: 78, yRadius: 78)
NSColor.white.withAlphaComponent(0.93).setFill()
pad.fill()

NSGraphicsContext.saveGraphicsState()
pad.addClip()
NSColor(calibratedRed: 0.20, green: 0.50, blue: 1.0, alpha: 0.9).setFill()
NSRect(x: 695, y: 300, width: 94, height: 424).fill()
NSGraphicsContext.restoreGraphicsState()

NSColor.white.setFill()
NSBezierPath(ovalIn: NSRect(x: 702, y: 470, width: 80, height: 80)).fill()

img.unlockFocus()
let rep = NSBitmapImageRep(data: img.tiffRepresentation!)!
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
