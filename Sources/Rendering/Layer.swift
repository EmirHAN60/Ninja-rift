import CoreGraphics

/// Drawing order. The view ignores the order in which nodes were added.
enum Layer {
    static let sky: CGFloat = 0
    static let ridge: CGFloat = 1
    static let mist: CGFloat = 5
    static let tear: CGFloat = 10
    static let solid: CGFloat = 30
    static let ink: CGFloat = 35
    static let sign: CGFloat = 40
    static let lantern: CGFloat = 42
    static let gate: CGFloat = 45
    static let fold: CGFloat = 50
    /// The ultimate darkens everything below.
    static let dark: CGFloat = 53
    static let target: CGFloat = 55
    static let arrow: CGFloat = 58
    static let inkArc: CGFloat = 59
    static let ninja: CGFloat = 60
    static let storm: CGFloat = 70
    static let blots: CGFloat = 80
    static let popups: CGFloat = 85
    static let veil: CGFloat = 90
    static let buttons: CGFloat = 100
}
