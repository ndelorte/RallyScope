import CoreGraphics
import ImageIO
import Foundation

let args = CommandLine.arguments
guard args.count == 7, let x = Int(args[3]), let y = Int(args[4]), let w = Int(args[5]), let h = Int(args[6]) else {
    print("usage: crop_image <in.png> <out.png> x y w h")
    exit(1)
}
let inputURL = URL(fileURLWithPath: args[1])
let outputURL = URL(fileURLWithPath: args[2])
guard let source = CGImageSourceCreateWithURL(inputURL as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
    print("failed to read image")
    exit(1)
}
guard let cropped = image.cropping(to: CGRect(x: x, y: y, width: w, height: h)) else {
    print("crop failed")
    exit(1)
}
guard let dest = CGImageDestinationCreateWithURL(outputURL as CFURL, "public.png" as CFString, 1, nil) else {
    exit(1)
}
CGImageDestinationAddImage(dest, cropped, nil)
CGImageDestinationFinalize(dest)
print("wrote \(outputURL.path)")
