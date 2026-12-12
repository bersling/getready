// Draws the app icon and the launch screen's sun: a smiling sun on the
// morning-blue background of the start screen.
//   cd ios && swift make-icon.swift
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ hex: UInt32, _ a: Double = 1) -> CGColor {
	CGColor(colorSpace: space, components: [Double((hex >> 16) & 255) / 255, Double((hex >> 8) & 255) / 255,
	                                        Double(hex & 255) / 255, a])!
}

// The sun, centred at c with disc radius r (rays reach out to about 1.55 r).
func drawSun(_ ctx: CGContext, c: CGPoint, r: Double) {
	// rays: rounded strokes around the disc
	ctx.saveGState()
	ctx.setLineCap(.round)
	ctx.setStrokeColor(rgb(0xFFB020))
	ctx.setLineWidth(r * 0.20)
	for i in 0..<12 {
		let a = Double(i) * .pi / 6 + .pi / 12
		let inner = r * 1.22, outer = r * (i % 2 == 0 ? 1.55 : 1.45)
		ctx.move(to: CGPoint(x: c.x + cos(a) * inner, y: c.y + sin(a) * inner))
		ctx.addLine(to: CGPoint(x: c.x + cos(a) * outer, y: c.y + sin(a) * outer))
	}
	ctx.strokePath()
	ctx.restoreGState()

	// disc: warm gradient, lighter at the top left
	ctx.saveGState()
	ctx.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
	ctx.clip()
	let disc = CGGradient(colorsSpace: space, colors: [rgb(0xFFE45C), rgb(0xFFB52E)] as CFArray, locations: [0, 1])!
	ctx.drawRadialGradient(disc, startCenter: CGPoint(x: c.x - r * 0.35, y: c.y + r * 0.4), startRadius: 0,
	                       endCenter: c, endRadius: r * 1.05, options: [.drawsAfterEndLocation])
	ctx.restoreGState()

	// face
	let ink = rgb(0x6B3A00)
	ctx.setFillColor(ink)
	for dx in [-0.36, 0.36] {
		ctx.fillEllipse(in: CGRect(x: c.x + r * dx - r * 0.09, y: c.y + r * 0.10, width: r * 0.18, height: r * 0.24))
	}
	ctx.setFillColor(rgb(0xFF7A59, 0.45))
	for dx in [-0.58, 0.58] {
		ctx.fillEllipse(in: CGRect(x: c.x + r * dx - r * 0.15, y: c.y - r * 0.22, width: r * 0.30, height: r * 0.18))
	}
	ctx.setStrokeColor(ink)
	ctx.setLineWidth(r * 0.09)
	ctx.setLineCap(.round)
	ctx.addArc(center: CGPoint(x: c.x, y: c.y - r * 0.02), radius: r * 0.38,
	           startAngle: .pi * 1.18, endAngle: .pi * 1.82, clockwise: false)
	ctx.strokePath()
}

func write(_ image: CGImage, _ path: String) {
	let url = URL(fileURLWithPath: path)
	let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
	CGImageDestinationAddImage(dest, image, nil)
	CGImageDestinationFinalize(dest)
	print("wrote \(path)")
}

// App icon: 1024 px, no transparency.
do {
	let size = 1024.0
	let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
	                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
	let sky = CGGradient(colorsSpace: space, colors: [rgb(0xCFEAFF), rgb(0xFFF1D6)] as CFArray, locations: [0, 1])!
	ctx.drawLinearGradient(sky, start: CGPoint(x: 0, y: size), end: CGPoint(x: 0, y: 0), options: [])
	drawSun(ctx, c: CGPoint(x: size / 2, y: size / 2), r: size * 0.27)
	write(ctx.makeImage()!, "GetReady/Assets.xcassets/AppIcon.appiconset/icon.png")
}

// Launch screen: the sun alone, 200 pt, on the launch colour.
for scale in [1, 2, 3] {
	let size = 200.0 * Double(scale)
	let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
	                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
	drawSun(ctx, c: CGPoint(x: size / 2, y: size / 2), r: size * 0.31)
	write(ctx.makeImage()!, "GetReady/Assets.xcassets/LaunchSun.imageset/sun@\(scale)x.png")
}
