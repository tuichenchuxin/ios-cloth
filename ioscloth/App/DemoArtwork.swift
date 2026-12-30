import UIKit

/// 演示用的衣服平铺插画，只给 `-uitest-seed-demo`（截图/看排版）用。
///
/// 现画而不是往包里塞图片：演示数据不该占安装包体积，正常使用也永远不会走到这里。
/// 画布 800×800 方图，和真实拍照裁剪后的比例一致。
enum DemoArtwork {
    enum Kind {
        case shirt, trench, sweater, coat, jeans, widePants, sneaker, boots, dress, tote
    }

    private static let side: CGFloat = 800

    static func image(for kind: Kind) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
            let cg = context.cgContext
            drawBackground(cg)
            switch kind {
            case .shirt: drawShirt(cg)
            case .trench: drawTrench(cg)
            case .sweater: drawSweater(cg)
            case .coat: drawCoat(cg)
            case .jeans: drawJeans(cg)
            case .widePants: drawWidePants(cg)
            case .sneaker: drawSneaker(cg)
            case .boots: drawBoots(cg)
            case .dress: drawDress(cg)
            case .tote: drawTote(cg)
            }
        }
    }

    // MARK: - 基础工具

    private static func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * side, y: y * side)
    }

    private static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: alpha)
    }

    private static func drawBackground(_ cg: CGContext) {
        cg.setFillColor(color(0xF6EBD8).cgColor)
        cg.fill(CGRect(x: 0, y: 0, width: side, height: side))
        // 中间一团柔和的亮色，平铺照片才不像贴在纯色板上
        cg.setFillColor(color(0xFBEFE3, 0.75).cgColor)
        cg.fillEllipse(in: CGRect(x: 90, y: 90, width: 620, height: 620))
    }

    private static func fill(_ path: UIBezierPath, _ fill: UIColor, stroke: UIColor? = nil, width: CGFloat = 6) {
        fill.setFill()
        path.fill()
        if let stroke {
            stroke.setStroke()
            path.lineWidth = width
            path.lineJoinStyle = .round
            path.stroke()
        }
    }

    private static func stroke(_ path: UIBezierPath, _ color: UIColor, width: CGFloat = 6) {
        color.setStroke()
        path.lineWidth = width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private static func line(from: CGPoint, to: CGPoint) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: from)
        path.addLine(to: to)
        return path
    }

    /// 上衣类共用的衣身：肩、袖、下摆。返回路径，各部位只改配色和细节。
    ///
    /// `longSleeves` 用一套更长的袖子（毛衣、大衣用），
    /// 否则毛衣也会画得像短袖。
    private static func topBody(hem: CGFloat, longSleeves: Bool = false) -> UIBezierPath {
        let cuffOuterX: CGFloat = longSleeves ? 0.10 : 0.06
        let cuffOuterY: CGFloat = longSleeves ? 0.68 : 0.46
        let cuffInnerX: CGFloat = longSleeves ? 0.21 : 0.16
        let cuffInnerY: CGFloat = longSleeves ? 0.73 : 0.55

        let path = UIBezierPath()
        path.move(to: point(0.32, 0.16))
        path.addLine(to: point(0.15, 0.25))
        path.addLine(to: point(cuffOuterX, cuffOuterY))
        path.addLine(to: point(cuffInnerX, cuffInnerY))
        path.addLine(to: point(0.28, 0.43))
        path.addLine(to: point(0.30, hem))
        path.addLine(to: point(0.70, hem))
        path.addLine(to: point(0.72, 0.43))
        path.addLine(to: point(1 - cuffInnerX, cuffInnerY))
        path.addLine(to: point(1 - cuffOuterX, cuffOuterY))
        path.addLine(to: point(0.85, 0.25))
        path.addLine(to: point(0.68, 0.16))
        path.addLine(to: point(0.60, 0.16))
        path.addQuadCurve(to: point(0.50, 0.28), controlPoint: point(0.57, 0.27))
        path.addQuadCurve(to: point(0.40, 0.16), controlPoint: point(0.43, 0.27))
        path.close()
        return path
    }

    /// 长外套的衣身：长袖、长下摆，和短上衣明显区分开。
    private static func longCoatBody(hem: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: point(0.32, 0.14))
        path.addLine(to: point(0.15, 0.21))
        path.addLine(to: point(0.11, 0.70))
        path.addLine(to: point(0.24, 0.73))
        path.addLine(to: point(0.28, 0.40))
        path.addLine(to: point(0.28, hem))
        path.addLine(to: point(0.72, hem))
        path.addLine(to: point(0.72, 0.40))
        path.addLine(to: point(0.76, 0.73))
        path.addLine(to: point(0.89, 0.70))
        path.addLine(to: point(0.85, 0.21))
        path.addLine(to: point(0.68, 0.14))
        path.addLine(to: point(0.60, 0.14))
        path.addQuadCurve(to: point(0.50, 0.26), controlPoint: point(0.57, 0.25))
        path.addQuadCurve(to: point(0.40, 0.14), controlPoint: point(0.43, 0.25))
        path.close()
        return path
    }

    // MARK: - 各件衣服

    private static func drawShirt(_ cg: CGContext) {
        fill(topBody(hem: 0.86), color(0xFCFAF5), stroke: color(0xD8CBB7))
        // 门襟 + 扣子
        stroke(line(from: point(0.50, 0.30), to: point(0.50, 0.85)), color(0xE1D6C4), width: 4)
        for i in 0..<5 {
            let y = 0.38 + CGFloat(i) * 0.09
            fill(UIBezierPath(ovalIn: CGRect(x: 0.50 * side - 7, y: y * side - 7, width: 14, height: 14)),
                 color(0xD8CBB7))
        }
        // 领子
        let collar = UIBezierPath()
        collar.move(to: point(0.40, 0.16))
        collar.addLine(to: point(0.46, 0.25))
        collar.addLine(to: point(0.50, 0.30))
        collar.addLine(to: point(0.54, 0.25))
        collar.addLine(to: point(0.60, 0.16))
        stroke(collar, color(0xCFC0A9), width: 4)
        // 袖口
        stroke(line(from: point(0.075, 0.47), to: point(0.155, 0.54)), color(0xE1D6C4), width: 4)
        stroke(line(from: point(0.845, 0.54), to: point(0.925, 0.47)), color(0xE1D6C4), width: 4)
    }

    private static func drawTrench(_ cg: CGContext) {
        fill(longCoatBody(hem: 0.93), color(0x33455E), stroke: color(0x233146))
        // 翻领
        let lapel = UIBezierPath()
        lapel.move(to: point(0.40, 0.14))
        lapel.addLine(to: point(0.50, 0.42))
        lapel.addLine(to: point(0.42, 0.35))
        lapel.addLine(to: point(0.35, 0.22))
        lapel.close()
        fill(lapel, color(0x415470))
        let lapelRight = UIBezierPath()
        lapelRight.move(to: point(0.60, 0.14))
        lapelRight.addLine(to: point(0.50, 0.42))
        lapelRight.addLine(to: point(0.58, 0.35))
        lapelRight.addLine(to: point(0.65, 0.22))
        lapelRight.close()
        fill(lapelRight, color(0x415470))
        // 腰带
        fill(UIBezierPath(roundedRect: CGRect(x: 0.28 * side, y: 0.51 * side, width: 0.44 * side, height: 0.055 * side),
                          cornerRadius: 6), color(0x233146))
        fill(UIBezierPath(roundedRect: CGRect(x: 0.45 * side, y: 0.495 * side, width: 0.10 * side, height: 0.085 * side),
                          cornerRadius: 6), color(0x1C2838))
        // 扣子
        for i in 0..<3 {
            let y = 0.64 + CGFloat(i) * 0.09
            fill(UIBezierPath(ovalIn: CGRect(x: 0.50 * side - 7, y: y * side - 7, width: 14, height: 14)),
                 color(0x93A2B8))
        }
        // 袖口
        stroke(line(from: point(0.12, 0.68), to: point(0.23, 0.70)), color(0x233146), width: 4)
        stroke(line(from: point(0.77, 0.70), to: point(0.88, 0.68)), color(0x233146), width: 4)
    }

    private static func drawSweater(_ cg: CGContext) {
        fill(topBody(hem: 0.86, longSleeves: true), color(0xDEC9A7), stroke: color(0xC0A67E))
        // 高领
        fill(UIBezierPath(roundedRect: CGRect(x: 0.41 * side, y: 0.09 * side, width: 0.18 * side, height: 0.14 * side),
                          cornerRadius: 18), color(0xD6BE98), stroke: color(0xC0A67E), width: 5)
        // 罗纹下摆
        let hem = UIBezierPath()
        hem.move(to: point(0.30, 0.79))
        hem.addLine(to: point(0.70, 0.79))
        stroke(hem, color(0xC0A67E), width: 5)
        var x: CGFloat = 0.33
        while x <= 0.67 {
            stroke(line(from: point(x, 0.80), to: point(x, 0.85)), color(0xCBB48D, 0.7), width: 3)
            x += 0.045
        }
        // 麻花针织纹
        var tx: CGFloat = 0.38
        while tx <= 0.62 {
            let braid = UIBezierPath()
            braid.move(to: point(tx, 0.34))
            braid.addCurve(to: point(tx, 0.74),
                           controlPoint1: point(tx - 0.03, 0.47),
                           controlPoint2: point(tx + 0.03, 0.61))
            stroke(braid, color(0xCBB48D, 0.65), width: 3)
            tx += 0.06
        }
    }

    private static func drawCoat(_ cg: CGContext) {
        fill(longCoatBody(hem: 0.94), color(0x2F2F34), stroke: color(0x1D1D21))
        let lapel = UIBezierPath()
        lapel.move(to: point(0.40, 0.14))
        lapel.addLine(to: point(0.50, 0.44))
        lapel.addLine(to: point(0.43, 0.36))
        lapel.addLine(to: point(0.34, 0.22))
        lapel.close()
        fill(lapel, color(0x3D3D44))
        let lapelRight = UIBezierPath()
        lapelRight.move(to: point(0.60, 0.14))
        lapelRight.addLine(to: point(0.50, 0.44))
        lapelRight.addLine(to: point(0.57, 0.36))
        lapelRight.addLine(to: point(0.66, 0.22))
        lapelRight.close()
        fill(lapelRight, color(0x3D3D44))
        // 双排扣
        for row in 0..<3 {
            let y = 0.56 + CGFloat(row) * 0.10
            for dx in [-0.055, 0.055] as [CGFloat] {
                fill(UIBezierPath(ovalIn: CGRect(x: (0.5 + dx) * side - 7, y: y * side - 7, width: 14, height: 14)),
                     color(0xB9A77E))
            }
        }
        // 口袋
        stroke(line(from: point(0.32, 0.70), to: point(0.43, 0.70)), color(0x4A4A52), width: 5)
        stroke(line(from: point(0.57, 0.70), to: point(0.68, 0.70)), color(0x4A4A52), width: 5)
        // 袖口
        stroke(line(from: point(0.12, 0.68), to: point(0.23, 0.70)), color(0x46464E), width: 4)
        stroke(line(from: point(0.77, 0.70), to: point(0.88, 0.68)), color(0x46464E), width: 4)
    }

    private static func drawJeans(_ cg: CGContext) {
        let body = UIBezierPath()
        body.move(to: point(0.30, 0.16))
        body.addLine(to: point(0.70, 0.16))
        body.addLine(to: point(0.68, 0.90))
        body.addLine(to: point(0.53, 0.90))
        body.addLine(to: point(0.50, 0.50))
        body.addLine(to: point(0.47, 0.90))
        body.addLine(to: point(0.32, 0.90))
        body.close()
        fill(body, color(0x5C7FA8), stroke: color(0x45688F))
        // 腰头
        fill(UIBezierPath(roundedRect: CGRect(x: 0.30 * side, y: 0.16 * side, width: 0.40 * side, height: 0.06 * side),
                          cornerRadius: 4), color(0x4E6E97))
        // 门襟
        stroke(line(from: point(0.50, 0.22), to: point(0.50, 0.46)), color(0x3F5F86), width: 5)
        // 明线
        let stitching = color(0xBFD3EA, 0.85)
        stroke(line(from: point(0.33, 0.24), to: point(0.345, 0.88)), stitching, width: 3)
        stroke(line(from: point(0.67, 0.24), to: point(0.655, 0.88)), stitching, width: 3)
        stroke(line(from: point(0.53, 0.24), to: point(0.53, 0.88)), stitching, width: 3)
        stroke(line(from: point(0.47, 0.24), to: point(0.47, 0.88)), stitching, width: 3)
        // 口袋
        stroke(UIBezierPath(roundedRect: CGRect(x: 0.34 * side, y: 0.24 * side, width: 0.09 * side, height: 0.07 * side),
                            cornerRadius: 12), color(0x45688F), width: 4)
        stroke(UIBezierPath(roundedRect: CGRect(x: 0.57 * side, y: 0.24 * side, width: 0.09 * side, height: 0.07 * side),
                            cornerRadius: 12), color(0x45688F), width: 4)
    }

    private static func drawWidePants(_ cg: CGContext) {
        let body = UIBezierPath()
        body.move(to: point(0.30, 0.16))
        body.addLine(to: point(0.70, 0.16))
        body.addLine(to: point(0.78, 0.90))
        body.addLine(to: point(0.55, 0.90))
        body.addLine(to: point(0.50, 0.52))
        body.addLine(to: point(0.45, 0.90))
        body.addLine(to: point(0.22, 0.90))
        body.close()
        fill(body, color(0xA5A099), stroke: color(0x89837B))
        // 腰头 + 褶
        fill(UIBezierPath(roundedRect: CGRect(x: 0.30 * side, y: 0.16 * side, width: 0.40 * side, height: 0.06 * side),
                          cornerRadius: 4), color(0x948E86))
        stroke(line(from: point(0.50, 0.22), to: point(0.50, 0.50)), color(0x89837B), width: 5)
        stroke(line(from: point(0.42, 0.30), to: point(0.38, 0.86)), color(0x948E86, 0.8), width: 4)
        stroke(line(from: point(0.58, 0.30), to: point(0.62, 0.86)), color(0x948E86, 0.8), width: 4)
    }

    private static func drawSneaker(_ cg: CGContext) {
        let sole = UIBezierPath(roundedRect: CGRect(x: 0.12 * side, y: 0.66 * side, width: 0.76 * side, height: 0.09 * side),
                                cornerRadius: 22)
        fill(sole, color(0xE9E2D5), stroke: color(0xCFC5B2))
        let upper = UIBezierPath()
        upper.move(to: point(0.14, 0.67))
        upper.addQuadCurve(to: point(0.34, 0.46), controlPoint: point(0.17, 0.52))
        upper.addQuadCurve(to: point(0.56, 0.34), controlPoint: point(0.44, 0.34))
        upper.addQuadCurve(to: point(0.80, 0.42), controlPoint: point(0.72, 0.36))
        upper.addQuadCurve(to: point(0.88, 0.67), controlPoint: point(0.87, 0.54))
        upper.close()
        fill(upper, color(0xF8F4EC), stroke: color(0xD5CBB7))
        // 鞋带
        for i in 0..<4 {
            let x = 0.42 + CGFloat(i) * 0.075
            stroke(line(from: point(x, 0.47 - CGFloat(i) * 0.015), to: point(x + 0.045, 0.55 - CGFloat(i) * 0.02)),
                   color(0xB9AE9A), width: 6)
        }
        // 后跟提拉环
        stroke(line(from: point(0.79, 0.40), to: point(0.83, 0.36)), color(0xC98F86), width: 8)
    }

    private static func drawBoots(_ cg: CGContext) {
        // 靴筒
        fill(UIBezierPath(roundedRect: CGRect(x: 0.32 * side, y: 0.20 * side, width: 0.24 * side, height: 0.44 * side),
                          cornerRadius: 12), color(0x2B2B30), stroke: color(0x1B1B1F))
        // 脚面
        let foot = UIBezierPath()
        foot.move(to: point(0.32, 0.60))
        foot.addQuadCurve(to: point(0.84, 0.70), controlPoint: point(0.66, 0.62))
        foot.addQuadCurve(to: point(0.86, 0.76), controlPoint: point(0.86, 0.72))
        foot.addLine(to: point(0.32, 0.78))
        foot.close()
        fill(foot, color(0x2D2D32), stroke: color(0x1B1B1F))
        // 鞋底 + 鞋跟
        fill(UIBezierPath(roundedRect: CGRect(x: 0.30 * side, y: 0.76 * side, width: 0.58 * side, height: 0.055 * side),
                          cornerRadius: 8), color(0x151518))
        fill(UIBezierPath(roundedRect: CGRect(x: 0.30 * side, y: 0.80 * side, width: 0.14 * side, height: 0.05 * side),
                          cornerRadius: 6), color(0x151518))
        // 靴筒顶部的浅色边
        stroke(line(from: point(0.34, 0.24), to: point(0.54, 0.24)), color(0x4C4C55), width: 5)
    }

    private static func drawDress(_ cg: CGContext) {
        let body = UIBezierPath()
        body.move(to: point(0.38, 0.16))
        body.addLine(to: point(0.62, 0.16))
        body.addLine(to: point(0.66, 0.36))
        body.addLine(to: point(0.60, 0.42))
        body.addQuadCurve(to: point(0.82, 0.88), controlPoint: point(0.74, 0.68))
        body.addLine(to: point(0.18, 0.88))
        body.addQuadCurve(to: point(0.40, 0.42), controlPoint: point(0.26, 0.68))
        body.addLine(to: point(0.34, 0.36))
        body.close()
        fill(body, color(0xE9B5AD), stroke: color(0xC98C84))
        // 袖子
        for (x, flip) in [(0.38, -1.0), (0.62, 1.0)] as [(CGFloat, CGFloat)] {
            let sleeve = UIBezierPath()
            sleeve.move(to: point(x, 0.17))
            sleeve.addLine(to: point(x + flip * 0.10, 0.24))
            sleeve.addLine(to: point(x + flip * 0.085, 0.34))
            sleeve.addLine(to: point(x - flip * 0.01, 0.30))
            sleeve.close()
            fill(sleeve, color(0xE3A29A), stroke: color(0xC98C84))
        }
        // 碎花：固定的花点位置，每次画出来一样
        for (x, y) in [(0.36, 0.50), (0.50, 0.56), (0.64, 0.60), (0.42, 0.68), (0.58, 0.72),
                       (0.30, 0.78), (0.70, 0.80), (0.48, 0.82), (0.44, 0.42), (0.56, 0.44)] {
            fill(UIBezierPath(ovalIn: CGRect(x: x * side - 9, y: y * side - 9, width: 18, height: 18)),
                 color(0xC97F79, 0.85))
        }
        // 腰带
        stroke(line(from: point(0.40, 0.42), to: point(0.60, 0.42)), color(0xB9746E), width: 6)
    }

    private static func drawTote(_ cg: CGContext) {
        // 提手
        for x in [0.36, 0.58] as [CGFloat] {
            let handle = UIBezierPath()
            handle.move(to: point(x, 0.40))
            handle.addCurve(to: point(x + 0.10, 0.40),
                            controlPoint1: point(x, 0.16),
                            controlPoint2: point(x + 0.10, 0.16))
            stroke(handle, color(0x8A5B36), width: 14)
        }
        let body = UIBezierPath()
        body.move(to: point(0.26, 0.40))
        body.addLine(to: point(0.74, 0.40))
        body.addLine(to: point(0.80, 0.82))
        body.addLine(to: point(0.20, 0.82))
        body.close()
        fill(body, color(0xA9744B), stroke: color(0x8A5B36))
        // 包口线
        stroke(line(from: point(0.264, 0.47), to: point(0.736, 0.47)), color(0x8A5B36), width: 5)
    }
}
