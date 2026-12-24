import SpriteKit

extension CGPath {
    static func open(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        return path
    }

    static func closed(_ points: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }
}

extension SKShapeNode {
    /// A line whose path is set later.
    static func stroke(_ color: UIColor, width: CGFloat) -> SKShapeNode {
        let node = SKShapeNode()
        node.strokeColor = color
        node.lineWidth = width
        node.lineCap = .round
        node.lineJoin = .round
        node.fillColor = .clear
        return node
    }

    /// A filled area whose path is set later.
    static func area(_ color: UIColor, edge: UIColor? = nil, width: CGFloat = 0) -> SKShapeNode {
        let node = SKShapeNode()
        node.fillColor = color
        node.strokeColor = edge ?? .clear
        node.lineWidth = edge == nil ? 0 : width
        node.lineJoin = .round
        return node
    }
}
