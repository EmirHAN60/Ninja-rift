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

/// A small tag with the number of hits. Its bar shows how long the combo still lasts. (0, 0) is its top left corner.
final class ComboNode: SKNode {
    private let count = SKLabelNode("", font: Theme.boldFont, size: 32, color: Theme.red)
    private let word = SKLabelNode(L10n.hits, font: Theme.font, size: 18, color: Theme.ink)
    private let bar = SKSpriteNode(color: Theme.red, size: CGSize(width: 88, height: 4))

    override init() {
        super.init()
        let paper = PaperArt.card(width: 104, height: 46)
        paper.position = pt(52, -23)
        addChild(paper)
        for label in [count, word] {
            label.horizontalAlignmentMode = .left
            label.zPosition = 1
            addChild(label)
        }
        count.position = pt(12, -31)
        bar.anchorPoint = CGPoint(x: 0, y: 0.5)
        bar.position = pt(8, -39)
        bar.zPosition = 1
        addChild(bar)
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func show(_ player: PlayerController) {
        isHidden = player.combo < 2
        guard !isHidden else { return }
        let text = String(player.combo)
        if count.text != text { count.text = text }
        word.position = pt(18 + count.frame.width, -30)
        bar.xScale = max(0.001, CGFloat(min(1, player.comboTime / player.config.combo.timeout)))
    }
}

/// Hearts and score at the top, and the name of the stage for the first moments, or the distance of Endless mode. (0, 0) is the middle of its top edge.
final class StatusNode: SKNode {
    private let hearts: [SKSpriteNode]
    private let score = SKLabelNode("0", font: Theme.boldFont, size: 24, color: Theme.ink)
    private let banner = SKNode()
    private let runTag = SKNode()
    private let runLabel = SKLabelNode("", font: Theme.font, size: 18, color: Theme.ink)

    /// Without a name it shows the distance.
    init(name: String?, hearts count: Int) {
        hearts = (0..<count).map { _ in PaperArt.heart() }
        super.init()
        let paper = PaperArt.card(width: 184, height: 36)
        paper.position = pt(0, -18)
        addChild(paper)
        for (index, heart) in hearts.enumerated() {
            heart.position = pt(-70 + CGFloat(index) * 24, -18)
            heart.zPosition = 1
            addChild(heart)
        }
        score.horizontalAlignmentMode = .right
        score.position = pt(80, -26)
        score.zPosition = 1
        addChild(score)
        runTag.position = pt(0, -56)
        runTag.addChild(PaperArt.card(width: 210, height: 25))
        runLabel.position = pt(0, -6)
        runLabel.zPosition = 1
        runTag.addChild(runLabel)
        runTag.isHidden = true
        addChild(runTag)
        guard let name else { return }
        let label = SKLabelNode(name, font: Theme.boldFont, size: 34, color: Theme.ink)
        label.position = pt(0, -12)
        label.zPosition = 1
        banner.position = pt(0, -77)
        banner.addChild(PaperArt.card(width: (label.frame.width + 48).rounded(), height: 50))
        banner.addChild(label)
        addChild(banner)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func show(_ player: PlayerController) {
        for (index, heart) in hearts.enumerated() { heart.alpha = index < player.hearts ? 1 : 0.2 }
        let text = String(player.level.isEndless ? player.runScore : player.points)
        if score.text != text { score.text = text }
        if player.level.isEndless {
            runTag.isHidden = false
            let left = player.postGuards
            let text = left > 0 ? L10n.postTag(left) : L10n.runTag(player.metres, depth: player.wave)
            if runLabel.text != text { runLabel.text = text }
        }
        banner.alpha = player.oni?.phase == .standing ? 0 : max(0, min(1, (2.4 - CGFloat(player.time)) / 0.5))
    }
}

/// What is left of the Oni, in its three parts. (0, 0) is the middle of its top edge.
final class OniBarNode: SKNode {
    private static let width: CGFloat = 104
    private let bars: [SKSpriteNode]

    override init() {
        bars = (0..<3).map { _ in SKSpriteNode(color: Theme.red, size: CGSize(width: Self.width - 4, height: 11)) }
        super.init()
        for (index, bar) in bars.enumerated() {
            let left = (CGFloat(index) - 1.5) * (Self.width + 6) + 3
            let frame = SKSpriteNode(color: Theme.torn, size: CGSize(width: Self.width, height: 15))
            let back = SKSpriteNode(color: Theme.ink, size: CGSize(width: Self.width - 4, height: 11))
            frame.position = pt(left + Self.width / 2, -7.5)
            back.position = frame.position
            back.zPosition = 0.1
            bar.anchorPoint = CGPoint(x: 0, y: 0.5)
            bar.position = pt(left + 2, -7.5)
            bar.zPosition = 0.2
            [frame, back, bar].forEach(addChild)
        }
        isHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Created in code") }

    func show(_ player: PlayerController) {
        guard let oni = player.oni, oni.phase == .standing else {
            isHidden = true
            return
        }
        isHidden = false
        let part = player.config.oni.part
        for (index, bar) in bars.enumerated() {
            let share = CGFloat(oni.hits - part * index) / CGFloat(part)
            bar.isHidden = share <= 0
            bar.xScale = max(0.001, min(1, share))
            bar.color = oni.move == .open ? Theme.gold : Theme.red
        }
    }
}

private extension SKLabelNode {
    convenience init(_ text: String, font: String, size: CGFloat, color: UIColor) {
        self.init(fontNamed: font)
        self.text = text
        fontSize = size
        fontColor = color
    }
}
