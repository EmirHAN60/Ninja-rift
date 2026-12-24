import UIKit

enum Theme {
    static let skyTop = UIColor(hex: 0xE9B98C)
    static let skyLow = UIColor(hex: 0xF6E6C6)
    static let sun = UIColor(hex: 0xD9472F)
    static let ridges = [UIColor(hex: 0xC9A08F), UIColor(hex: 0x8F7F8F), UIColor(hex: 0x5A5F7D)]
    static let face = UIColor(hex: 0x2F3C5C)
    static let faceDeep = UIColor(hex: 0x222B45)
    static let top = UIColor(hex: 0xF8EED8)
    static let grip = UIColor(hex: 0xE0B35A)
    static let ink = UIColor(hex: 0x17151C)
    static let red = UIColor(hex: 0xD1402F)
    static let deepRed = UIColor(hex: 0xB02C1D)
    static let torn = UIColor(hex: 0xFFF8E8)
    static let blade = UIColor(hex: 0xFFFDF5)
    static let straw = UIColor(hex: 0xD9AB5B)
    static let strawBand = UIColor(hex: 0x8A5A2B)
    static let wood = UIColor(hex: 0x5B3A22)
    static let cloak = UIColor(hex: 0xA62F2A)
    static let cloakFold = UIColor(hex: 0x6F1D22)
    static let tunic = UIColor(hex: 0x454064)
    static let armor = UIColor(hex: 0x5B2F45)
    static let inkRim = UIColor(hex: 0x6C6683)
    static let lanternLight = UIColor(hex: 0xFFD27A)
    static let lanternDark = UIColor(hex: 0x8F8696)
    static let robe = UIColor(hex: 0x2B2436)
    static let gold = UIColor(hex: 0xE0A83A)
    static let mane = UIColor(hex: 0xEFE6D6)
    static let paperEdge = UIColor(hex: 0xC9B48F)
    static let shadow = UIColor(hex: 0x190F1E)

    /// Each role has its own color of armor.
    static func guardArmor(_ role: EnemyRole) -> UIColor {
        switch role {
        case .sword: UIColor(hex: 0x7A4A3A)
        case .spear: UIColor(hex: 0x3F5A63)
        case .shield: UIColor(hex: 0x6B5A2F)
        case .archer, .oni: armor
        }
    }

    static let boldFont = "AvenirNextCondensed-Bold"
    static let font = "AvenirNextCondensed-DemiBold"
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1
        )
    }

    func faded(_ alpha: CGFloat) -> UIColor { withAlphaComponent(alpha) }
}
