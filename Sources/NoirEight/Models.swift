import CoreGraphics
import UIKit

enum GamePhase {
    case menu
    case aim
    case rolling
    case inHand
    case over
}

enum ChargeSource {
    case canvas
    case key
}

enum DragKind {
    case hand
    case aimCharge
}

enum GameConstants {
    static let tableWidth: CGFloat = 1000
    static let tableHeight: CGFloat = 500
    static let ballRadius: CGFloat = 11.2
    static let rail: CGFloat = 54
    static let surfaceWidth = tableWidth + rail * 2
    static let surfaceHeight = tableHeight + rail * 2

    static let headX: CGFloat = tableWidth * 0.25
    static let footX: CGFloat = tableWidth * 0.74
    static let headSpot = CGPoint(x: 230, y: tableHeight / 2)

    static let step: TimeInterval = 1.0 / 300.0
    static let ballRestitution: CGFloat = 0.95
    static let cushionRestitution: CGFloat = 0.72
    static let rollFriction: CGFloat = 230
    static let minShot: CGFloat = 260
    static let maxShot: CGFloat = 1680
    static let chargeTime: TimeInterval = 1.050
    static let chargeDelay: TimeInterval = 0.120
    static let minCharge: CGFloat = 0.14

    static let cornerMouth: CGFloat = 43
    static let sideMouth: CGFloat = 38

    static let pockets: [Pocket] = [
        Pocket(x: 0, y: 0, r: 31, isCorner: true),
        Pocket(x: tableWidth / 2, y: 0, r: 30, isCorner: false),
        Pocket(x: tableWidth, y: 0, r: 31, isCorner: true),
        Pocket(x: 0, y: tableHeight, r: 31, isCorner: true),
        Pocket(x: tableWidth / 2, y: tableHeight, r: 30, isCorner: false),
        Pocket(x: tableWidth, y: tableHeight, r: 31, isCorner: true),
    ]
}

struct Pocket {
    let x: CGFloat
    let y: CGFloat
    let r: CGFloat
    let isCorner: Bool

    var point: CGPoint { CGPoint(x: x, y: y) }
}

final class Ball {
    let n: Int
    var x: CGFloat
    var y: CGFloat
    var vx: CGFloat = 0
    var vy: CGFloat = 0
    var active = true

    var isCue: Bool { n == 0 }

    init(n: Int, x: CGFloat, y: CGFloat) {
        self.n = n
        self.x = x
        self.y = y
    }

    var point: CGPoint { CGPoint(x: x, y: y) }
}

final class Shot {
    var firstContact: Int?
    var contact = false
    var rail = false
    var potted: [Int] = []
    var cuePotted = false
    let player: Int
    let group: Int?
    let open: Bool
    let onEight: Bool
    let isBreak: Bool

    init(player: Int, group: Int?, open: Bool, onEight: Bool, isBreak: Bool) {
        self.player = player
        self.group = group
        self.open = open
        self.onEight = onEight
        self.isBreak = isBreak
    }
}

struct SinkAnimation {
    let n: Int
    let isCue: Bool
    let fromX: CGFloat
    let fromY: CGFloat
    let pocket: Pocket
    var t: TimeInterval = 0
    let duration: TimeInterval = 0.34
}

struct HandState {
    var lastValid: CGPoint
    var invalid: Bool = false
}

enum SoundEffect {
    case click(CGFloat)
    case strike(CGFloat)
    case cushion(CGFloat)
    case pot
    case foul
    case win
}

enum BallPalette {
    static let colors: [Int: UIColor] = [
        0: UIColor(hex: 0xF1EEE3),
        1: UIColor(hex: 0xD8B23F),
        2: UIColor(hex: 0x3A6CB3),
        3: UIColor(hex: 0xC4473D),
        4: UIColor(hex: 0x75519B),
        5: UIColor(hex: 0xD57936),
        6: UIColor(hex: 0x367C58),
        7: UIColor(hex: 0x8C3F47),
        8: UIColor(hex: 0x161616),
        9: UIColor(hex: 0xD8B23F),
        10: UIColor(hex: 0x3A6CB3),
        11: UIColor(hex: 0xC4473D),
        12: UIColor(hex: 0x75519B),
        13: UIColor(hex: 0xD57936),
        14: UIColor(hex: 0x367C58),
        15: UIColor(hex: 0x8C3F47),
    ]

    static func color(_ number: Int) -> UIColor {
        colors[number] ?? colors[0]!
    }

    static func isStripe(_ number: Int) -> Bool {
        number >= 9 && number <= 15
    }

    static func group(of number: Int) -> Int {
        if (1...7).contains(number) { return 0 }
        if (9...15).contains(number) { return 1 }
        return -1
    }

    static func groupName(_ group: Int) -> String {
        group == 0 ? "全色" : "花色"
    }

    static func groupRange(_ group: Int) -> String {
        group == 0 ? "1–7" : "9–15"
    }

    static func playerName(_ player: Int) -> String {
        player == 0 ? "玩家一" : "玩家二"
    }
}
