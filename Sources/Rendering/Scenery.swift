import UIKit

/// What stands on the paper hills. Every stage has its own.
enum Scenery {
    /// `place` gives the foot of something at `x`, sunk a little into the hill.
    static func draw(_ tone: StageTone, layer: Int, in context: CGContext, at place: (_ x: CGFloat, _ sink: CGFloat) -> CGPoint) {
        let color = tone.ridges[layer]
        switch (tone.scenery, layer) {
        case (.valley, 1):
            pagoda(context, foot: place(520, 14), 1, color)
        case (.valley, 2):
            for (x, size) in [(260, 1.1), (330, 0.8), (1130, 1.2)] as [(CGFloat, CGFloat)] { pine(context, foot: place(x, 8), size, color) }
            PaperArt.torii(context, foot: place(760, 10), width: 74, height: 66, color)
        case (.bridges, 0):
            let birds = [(300, 70, 1.1), (352, 92, 0.8), (408, 60, 0.9), (1120, 84, 1), (1178, 66, 0.75)] as [(CGFloat, CGFloat, CGFloat)]
            for (x, y, size) in birds { crane(context, at: pt(x, y), size, tips: tone.ridges[2]) }
        case (.bridges, 1):
            bridge(context, foot: place(420, 4), width: 150, color)
            bridge(context, foot: place(1180, 4), width: 190, color)
        case (.bridges, 2):
            bridge(context, foot: place(820, 2), width: 230, color)
            pine(context, foot: place(210, 8), 1, color)
            pine(context, foot: place(1420, 8), 0.9, color)
        case (.bamboo, 1):
            for x in [180, 214, 262, 890, 930, 986] as [CGFloat] { bamboo(context, foot: place(x, 20), height: 190, width: 5, color) }
        case (.bamboo, 2):
            for x in [470, 512, 566, 1240, 1290, 1322] as [CGFloat] { bamboo(context, foot: place(x, 20), height: 230, width: 8, color) }
        case (.tower, 1):
            pagoda(context, foot: place(300, 14), 1.5, color)
            pagoda(context, foot: place(1050, 14), 1.15, color)
        case (.tower, 2):
            garland(context, from: 180, to: 560, y: PaperArt.stripSize.height - 300, color)
            garland(context, from: 900, to: 1330, y: PaperArt.stripSize.height - 330, color)
            pagoda(context, foot: place(740, 14), 0.9, color)
        case (.oni, 1):
            bareTree(context, foot: place(330, 8), 1.3, color)
            bareTree(context, foot: place(1240, 8), 1.1, color)
        case (.oni, 2):
            PaperArt.torii(context, foot: place(600, 10), width: 90, height: 84, color)
            PaperArt.torii(context, foot: place(720, 10), width: 70, height: 64, color)
            bareTree(context, foot: place(150, 8), 1, color)
            bareTree(context, foot: place(1080, 8), 1.2, color)
        default:
            break
        }
    }

    private static func pagoda(_ context: CGContext, foot: CGPoint, _ size: CGFloat, _ color: UIColor) {
        context.setFillColor(color.cgColor)
        for floor in 0..<4 {
            let half = (46 - CGFloat(floor) * 8) * size
            let top = foot.y - CGFloat(floor + 1) * 26 * size
            context.fill(CGRect(x: foot.x - half * 0.55, y: top, width: half * 1.1, height: 28 * size))
            context.move(to: pt(foot.x - half * 1.15, top + 5 * size))
            context.addQuadCurve(to: pt(foot.x - half * 0.35, top - 10 * size), control: pt(foot.x - half * 0.5, top))
            context.addLine(to: pt(foot.x + half * 0.35, top - 10 * size))
            context.addQuadCurve(to: pt(foot.x + half * 1.15, top + 5 * size), control: pt(foot.x + half * 0.5, top))
            context.fillPath()
        }
        context.fill(CGRect(x: foot.x - 1.5 * size, y: foot.y - 142 * size, width: 3 * size, height: 36 * size))
    }

    private static func pine(_ context: CGContext, foot: CGPoint, _ size: CGFloat, _ color: UIColor) {
        context.setFillColor(color.cgColor)
        context.fill(CGRect(x: foot.x - 3 * size, y: foot.y - 70 * size, width: 6 * size, height: 76 * size))
        for (dx, dy, half) in [(-14, -48, 30), (16, -62, 28), (-6, -82, 32), (4, -100, 20)] as [(CGFloat, CGFloat, CGFloat)] {
            context.fillEllipse(in: CGRect(
                x: foot.x + (dx - half) * size, y: foot.y + (dy - 9) * size, width: half * 2 * size, height: 18 * size
            ))
        }
    }

    /// In flight: two wings, a long neck and dark wing tips.
    private static func crane(_ context: CGContext, at place: CGPoint, _ size: CGFloat, tips: UIColor) {
        func shape(_ points: [(CGFloat, CGFloat)], _ color: UIColor) {
            PaperArt.fill(context, points.map { pt(place.x + $0.0 * size, place.y + $0.1 * size) }, color)
        }
        shape([(-22, 3), (-4, -3), (10, -2), (30, -9), (12, 3), (-6, 6)], Theme.torn)
        shape([(-6, 0), (-16, -26), (6, -3)], Theme.torn)
        shape([(0, 0), (8, -22), (12, -2)], Theme.torn)
        shape([(-16, -26), (-11.5, -14), (-8, -16)], tips)
        shape([(8, -22), (6, -13), (9.6, -13)], tips)
    }

    /// Arched, with railing posts.
    private static func bridge(_ context: CGContext, foot: CGPoint, width: CGFloat, _ color: UIColor) {
        let x = foot.x, y = foot.y, half = width / 2, rise = width * 0.24
        context.setFillColor(color.cgColor)
        context.move(to: pt(x - half, y))
        context.addQuadCurve(to: pt(x + half, y), control: pt(x, y - rise * 2))
        context.addLine(to: pt(x + half - 12, y + 6))
        context.addQuadCurve(to: pt(x - half + 12, y + 6), control: pt(x, y - rise * 1.5))
        context.fillPath()
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(3)
        for post in 1..<8 {
            let share = CGFloat(post) / 8, top = y - 4 * rise * share * (1 - share)
            context.move(to: pt(x - half + width * share, top + 2))
            context.addLine(to: pt(x - half + width * share, top - 17))
        }
        context.move(to: pt(x - half + 8, y - 20))
        context.addQuadCurve(to: pt(x + half - 8, y - 20), control: pt(x, y - rise * 2 - 15))
        context.strokePath()
    }

    private static func bamboo(_ context: CGContext, foot: CGPoint, height: CGFloat, width: CGFloat, _ color: UIColor) {
        context.setFillColor(color.cgColor)
        for part in 0..<6 {
            let step = CGFloat(part)
            context.fill(CGRect(
                x: foot.x - width / 2 + step * 0.8, y: foot.y - height / 6 * (step + 1) + 2, width: width, height: height / 6 - 2
            ))
        }
        for (share, way) in [(0.55, 1), (0.7, -1), (0.85, 1), (0.98, -1), (1, 1)] as [(CGFloat, CGFloat)] {
            let x = foot.x + 4, y = foot.y - height * share
            context.move(to: pt(x, y))
            context.addQuadCurve(to: pt(x + way * 44, y + 8), control: pt(x + way * 20, y - 12))
            context.addQuadCurve(to: pt(x, y + 5), control: pt(x + way * 18, y))
            context.fillPath()
        }
    }

    /// Paper lanterns on a sagging line.
    private static func garland(_ context: CGContext, from: CGFloat, to: CGFloat, y: CGFloat, _ color: UIColor) {
        func place(_ share: CGFloat) -> CGPoint { pt(from + (to - from) * share, y + 46 * sin(share * .pi)) }
        context.setFillColor(color.cgColor)
        for x in [from, to] { context.fill(CGRect(x: x - 3, y: y - 6, width: 6, height: 330)) }
        PaperArt.line(context, (0...20).map { place(CGFloat($0) / 20) }, color, width: 2)
        for index in 1..<7 {
            let top = place(CGFloat(index) / 7)
            PaperArt.fillCircle(context, pt(top.x, top.y + 17), 24, UIColor(hex: 0xFFC45C).faded(0.28))
            context.setFillColor((index % 2 == 1 ? Theme.lanternLight : UIColor(hex: 0xF08A4B)).cgColor)
            context.fillEllipse(in: CGRect(x: top.x - 9, y: top.y + 5, width: 18, height: 24))
            context.setFillColor(color.cgColor)
            for dy in [3, 28] as [CGFloat] { context.fill(CGRect(x: top.x - 5, y: top.y + dy, width: 10, height: 3)) }
        }
    }

    private static func bareTree(_ context: CGContext, foot: CGPoint, _ size: CGFloat, _ color: UIColor) {
        let branches: [(CGFloat, [CGPoint])] = [
            (9, [pt(0, 4), pt(-4, -40), pt(6, -78)]), (6, [pt(-3, -38), pt(-26, -66), pt(-30, -98)]),
            (5, [pt(4, -70), pt(28, -98), pt(34, -128)]), (4, [pt(5, -76), pt(-6, -108), pt(-2, -138)]),
            (3, [pt(-26, -66), pt(-48, -76)]), (3, [pt(28, -98), pt(52, -104)]), (2.5, [pt(-6, -108), pt(-24, -126)])
        ]
        for (width, points) in branches {
            PaperArt.line(context, points.map { pt(foot.x + $0.x * size, foot.y + $0.y * size) }, color, width: width * size)
        }
    }
}
