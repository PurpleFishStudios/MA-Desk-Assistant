// Detect a blank launch surface. This is not a UI correctness test.
import AppKit
import Darwin
guard let image = NSBitmapImageRep(data: try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) else { exit(2) }
var colors = Set<Int>()
for x in stride(from: image.pixelsWide / 10, to: image.pixelsWide * 9 / 10, by: 5) {
    for y in stride(from: image.pixelsHigh / 6, to: image.pixelsHigh * 5 / 6, by: 5) {
        guard let c = image.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
        colors.insert(Int(c.redComponent * 15) * 256 + Int(c.greenComponent * 15) * 16 + Int(c.blueComponent * 15))
    }
}
exit(colors.count > 1 ? 0 : 1)
