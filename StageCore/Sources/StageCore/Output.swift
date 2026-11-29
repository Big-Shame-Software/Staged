import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

/// Writes a frame to a PNG file (the headless commands and the stills use it).
public func writePNG(_ img: CGImage, to path: String) {
    let url = URL(fileURLWithPath: path) as CFURL
    guard let d = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(d, img, nil)
    CGImageDestinationFinalize(d)
}
