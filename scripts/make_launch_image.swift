// Draws the launch screen image: the icon's mark as the intro's first frame, on a transparent
// background. iOS shows it centred on the LaunchBackground colour before any app code runs
// (Info.plist › UILaunchScreen); the intro then starts from exactly this picture.
//
// Run from the CH3 folder after changing MyCH3App/MyCH3App/Views/Launch/IconMark.swift:
//   swiftc -parse-as-library -o "$TMPDIR/make_launch_image" scripts/make_launch_image.swift \
//     MyCH3App/MyCH3App/Views/Launch/IconMark.swift && "$TMPDIR/make_launch_image"
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct MakeLaunchImage {
    static func main() throws {
        let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let imageSet = here.appendingPathComponent("MyCH3App/MyCH3App/Assets.xcassets/LaunchMark.imageset")
        try FileManager.default.createDirectory(at: imageSet, withIntermediateDirectories: true)

        // iPhones use 2x and 3x screens only.
        for scale in [2, 3] {
            let pixels = Int(IconMark.pointSize) * scale
            try draw(pixels: pixels, to: imageSet.appendingPathComponent("LaunchMark@\(scale)x.png"))
            print("LaunchMark@\(scale)x.png: \(pixels) × \(pixels) px")
        }
        let contents = """
        {
          "images" : [
            { "filename" : "LaunchMark@2x.png", "idiom" : "universal", "scale" : "2x" },
            { "filename" : "LaunchMark@3x.png", "idiom" : "universal", "scale" : "3x" }
          ],
          "info" : { "author" : "xcode", "version" : 1 }
        }

        """
        try contents.write(to: imageSet.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
    }

    static func draw(pixels: Int, to url: URL) throws {
        let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileWriteUnknown)
        }
        // The grid's y grows downward, CoreGraphics' grows upward: flip, then scale the grid to the pixels.
        ctx.translateBy(x: 0, y: CGFloat(pixels))
        ctx.scaleBy(x: CGFloat(pixels) / IconMark.grid, y: -CGFloat(pixels) / IconMark.grid)

        // The intro's first frame: triangle, empty track, knob at 0:00. Same order as the intro draws.
        let parts: [(CGPath, UInt32)] = [
            (IconMark.triangle(), IconMark.orange),
            (IconMark.fullTrack(), IconMark.track),
            (IconMark.bar(to: IconMark.startEnd), IconMark.buffered),
            (IconMark.bar(to: IconMark.startEnd), IconMark.played),
            (IconMark.knob(at: IconMark.startEnd), IconMark.played),
        ]
        for (path, hex) in parts {
            ctx.setFillColor(CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                     blue: CGFloat(hex & 0xFF) / 255, alpha: 1))
            ctx.addPath(path)
            ctx.fillPath()
        }
        guard let image = ctx.makeImage(),
              let file = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(file, image, nil)
        guard CGImageDestinationFinalize(file) else { throw CocoaError(.fileWriteUnknown) }
    }
}
