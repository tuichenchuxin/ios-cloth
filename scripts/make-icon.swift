import AppKit
import CoreGraphics

// 「好运衣橱」的 App 图标：朱砂红底 + 金色四叶草，中心一枚奶白印章里画衣架。
//
// 用法：swift scripts/make-icon.swift <输出路径>
// 全矢量，改配色只改这里的十六进制。

let S: CGFloat = 1024
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
    data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8,
    bytesPerRow: 0, space: cs,
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
) else { fatalError("无法创建画布") }

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: a
    )
}

// MARK: - 背景：朱砂红

let bg = CGGradient(
    colorsSpace: cs,
    colors: [color(0xD9563F), color(0xA62F26)] as CFArray,
    locations: [0, 1]
)!
ctx.drawLinearGradient(
    bg,
    start: CGPoint(x: 0, y: S),
    end: CGPoint(x: S, y: 0),
    options: []
)

// 顶部暖光，避免整块死红
let glow = CGGradient(
    colorsSpace: cs,
    colors: [color(0xF08A6E, 0.55), color(0xF08A6E, 0)] as CFArray,
    locations: [0, 1]
)!
ctx.drawRadialGradient(
    glow,
    startCenter: CGPoint(x: S * 0.5, y: S * 0.78), startRadius: 0,
    endCenter: CGPoint(x: S * 0.5, y: S * 0.78), endRadius: S * 0.62,
    options: []
)

// 金色小点：像撒了一把碎金，远看只是氛围
let specks: [(CGFloat, CGFloat, CGFloat)] = [
    (150, 830, 8), (250, 900, 5), (120, 690, 5), (880, 840, 7),
    (800, 920, 4), (930, 700, 5), (190, 210, 5), (860, 200, 6),
    (760, 150, 4), (280, 150, 4)
]
for (x, y, r) in specks {
    ctx.addPath(CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil))
    ctx.setFillColor(color(0xF3C455, 0.45))
    ctx.fillPath()
}

// MARK: - 四叶草

let center = CGPoint(x: S * 0.5, y: S * 0.545)
let leafRadius: CGFloat = 134
let leafDistance: CGFloat = 186
let gold = color(0xF2BE4A)
let goldDeep = color(0xD79A2A)

// 茎（先画，被叶子压住根部）
ctx.setStrokeColor(gold)
ctx.setLineWidth(30)
ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: center.x, y: center.y - 40))
ctx.addCurve(
    to: CGPoint(x: center.x + 54, y: S * 0.145),
    control1: CGPoint(x: center.x + 10, y: S * 0.27),
    control2: CGPoint(x: center.x - 16, y: S * 0.19)
)
ctx.strokePath()

// 四片叶子：每片是圆 + 一条更深的外描边，做出一点厚度
for angle in stride(from: 45.0, to: 360.0, by: 90.0) {
    let radians = angle * .pi / 180
    let point = CGPoint(
        x: center.x + cos(radians) * leafDistance,
        y: center.y + sin(radians) * leafDistance
    )
    let rect = CGRect(
        x: point.x - leafRadius,
        y: point.y - leafRadius,
        width: leafRadius * 2,
        height: leafRadius * 2
    )
    ctx.addPath(CGPath(ellipseIn: rect, transform: nil))
    ctx.setFillColor(gold)
    ctx.fillPath()

    ctx.addPath(CGPath(ellipseIn: rect.insetBy(dx: -6, dy: -6), transform: nil))
    ctx.setStrokeColor(goldDeep.copy(alpha: 0.55)!)
    ctx.setLineWidth(10)
    ctx.strokePath()
}

// MARK: - 中心的印章：奶白圆 + 朱砂衣架

let discRadius: CGFloat = 132
let discRect = CGRect(
    x: center.x - discRadius,
    y: center.y - discRadius,
    width: discRadius * 2,
    height: discRadius * 2
)

// 阴影让印章浮起来
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 30, color: color(0x5C120C, 0.45))
ctx.addPath(CGPath(ellipseIn: discRect, transform: nil))
ctx.setFillColor(color(0xFFF8EC))
ctx.fillPath()
ctx.restoreGState()

ctx.addPath(CGPath(ellipseIn: discRect.insetBy(dx: 7, dy: 7), transform: nil))
ctx.setStrokeColor(color(0xF2BE4A, 0.55))
ctx.setLineWidth(6)
ctx.strokePath()

// 衣架：钩子 + 肩线 + 横杆
ctx.setStrokeColor(color(0xB93A2F))
ctx.setLineWidth(17)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

// 钩子
ctx.addArc(
    center: CGPoint(x: center.x, y: center.y + 26),
    radius: 30,
    startAngle: .pi * 0.15,
    endAngle: .pi * 1.55,
    clockwise: false
)
ctx.strokePath()

// 肩线：从钩子根部向两侧斜下，再折回横杆
let shoulderY = center.y - 10
let barY = center.y - 62
ctx.move(to: CGPoint(x: center.x, y: shoulderY))
ctx.addLine(to: CGPoint(x: center.x - 62, y: barY))
ctx.addLine(to: CGPoint(x: center.x + 62, y: barY))
ctx.closePath()
ctx.strokePath()

// MARK: - 输出

let image = ctx.makeImage()!
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
CGImageDestinationAddImage(destination, image, nil)
CGImageDestinationFinalize(destination)
print("wrote \(url.path)")
