import SpriteKit

/// A sign on two posts, standing on the floor.
final class SignNode: SKNode {
    init(title: String, how: String) {
        super.init()
        let titleLabel = SKLabelNode(title, font: Theme.boldFont, size: 19, color: Theme.ink)
        let howLabel = SKLabelNode(how, font: Theme.font, size: 16, color: Theme.deepRed)
        let width = max(titleLabel.frame.width, howLabel.frame.width, 90) + 34
        let posts = SKShapeNode.stroke(Theme.ink, width: 4)
        let path = CGMutablePath()
        for x in [-width / 2 + 8, width / 2 - 8] { path.addLines(between: [pt(x, 0), pt(x, 184)]) }
        posts.path = path
        let paper = PaperArt.card(width: width.rounded(), height: 54)
        paper.position = pt(0, 149)
        titleLabel.position = pt(0, 153)
        howLabel.position = pt(0, 133)
        for (order, node) in [posts, paper, titleLabel, howLabel].enumerated() {
            node.zPosition = CGFloat(order) * 0.1
            addChild(node)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }
}

/// The sheet shown before the run and at the gate. (0, 0) is its center.
final class CardNode: SKNode {
    init(title: String, text: String, action: String, width: CGFloat) {
        super.init()
        let labels = [
            (title, Theme.boldFont, 48, Theme.ink, 24),
            (text, Theme.font, 21, Theme.ink, -14),
            (action, Theme.boldFont, 22, Theme.deepRed, -56)
        ] as [(String, String, CGFloat, UIColor, CGFloat)]
        addChild(PaperArt.card(width: width, height: 172))
        for (string, font, size, color, y) in labels {
            let label = SKLabelNode(string, font: font, size: size, color: color)
            let room = width - 36
            if label.frame.width > room { label.fontSize = size * room / label.frame.width }
            label.position = pt(0, y)
            label.zPosition = 1
            addChild(label)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }
}

private extension SKLabelNode {
    convenience init(_ text: String, font: String, size: CGFloat, color: UIColor) {
        self.init(fontNamed: font)
        self.text = text
        fontSize = size
        fontColor = color
    }
}
