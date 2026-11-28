import UIKit

enum Theme {
    static let black = UIColor(hex: 0x050505)
    static let panel = UIColor(hex: 0x0B0B0B)
    static let ink = UIColor(hex: 0xF2F0E9)
    static let muted = ink.withAlphaComponent(0.58)
    static let dim = ink.withAlphaComponent(0.38)
    static let line = ink.withAlphaComponent(0.16)
    static let lineStrong = ink.withAlphaComponent(0.30)
    static let green = UIColor(hex: 0x0D5741)
    static let cardFill = UIColor(white: 1.0, alpha: 0.018)
    static let scrim = UIColor(white: 0.0, alpha: 0.76)

    static func font(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: size, weight: weight)
    }

    static func tracked(
        _ text: String,
        font: UIFont,
        color: UIColor,
        kern: CGFloat,
        lineSpacing: CGFloat = 0,
        alignment: NSTextAlignment = .left
    ) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = lineSpacing
        paragraph.alignment = alignment
        return NSAttributedString(string: text, attributes: [
            .font: font,
            .foregroundColor: color,
            .kern: kern,
            .paragraphStyle: paragraph,
        ])
    }
}

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1.0) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }
}
