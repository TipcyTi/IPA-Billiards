import CoreGraphics
import UIKit

private struct RayHit {
    enum Kind {
        case none
        case ball
        case cushion
    }

    var kind: Kind = .none
    var ball: Ball?
    var x: CGFloat = 0
    var y: CGFloat = 0
    var t: CGFloat = 0
    var nx: CGFloat = 0
    var ny: CGFloat = 0
    var ghostX: CGFloat = 0
    var ghostY: CGFloat = 0
}

/// Core Graphics renderer for the table, balls, cue and aiming aids.
final class GameView: UIView {
    unowned let engine: GameEngine
    var now: TimeInterval = 0

    private lazy var clothImage: UIImage = makeClothImage()
    private let r = GameConstants.ballRadius
    private let rail = GameConstants.rail
    private let tableWidth = GameConstants.tableWidth
    private let tableHeight = GameConstants.tableHeight
    private let surfaceWidth = GameConstants.surfaceWidth
    private let surfaceHeight = GameConstants.surfaceHeight

    init(engine: GameEngine) {
        self.engine = engine
        super.init(frame: .zero)
        isOpaque = true
        backgroundColor = Theme.black
        contentMode = .redraw
        isMultipleTouchEnabled = false
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.62
        layer.shadowRadius = 30
        layer.shadowOffset = CGSize(width: 0, height: 20)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.shadowPath = UIBezierPath(rect: bounds).cgPath
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), bounds.width > 1, bounds.height > 1 else { return }

        ctx.setFillColor(Theme.black.cgColor)
        ctx.fill(bounds)

        let scale = min(bounds.width / surfaceWidth, bounds.height / surfaceHeight)
        let offsetX = (bounds.width - surfaceWidth * scale) / 2
        let offsetY = (bounds.height - surfaceHeight * scale) / 2

        ctx.saveGState()
        ctx.translateBy(x: offsetX, y: offsetY)
        ctx.scaleBy(x: scale, y: scale)

        drawFrame(ctx)
        drawFelt(ctx)
        drawDiamonds(ctx)
        drawPockets(ctx)

        ctx.saveGState()
        ctx.translateBy(x: rail, y: rail)
        drawMarks(ctx)
        drawBalls(ctx)
        drawSinkAnims(ctx)

        if engine.phase == .aim {
            drawCueStick(ctx)
            drawAim(ctx)
            drawChargeRing(ctx)
        } else if engine.phase == .inHand {
            drawHandGuide(ctx)
        }

        ctx.restoreGState()
        ctx.restoreGState()
    }

    // MARK: - Table

    private func drawFrame(_ ctx: CGContext) {
        let colors = [
            UIColor(hex: 0x1B1B1B),
            UIColor(hex: 0x101010),
            UIColor(hex: 0x0A0A0A),
            UIColor(hex: 0x161616),
        ]
        if let gradient = makeGradient(colors, [0, 0.34, 0.7, 1]) {
            ctx.saveGState()
            ctx.addRect(CGRect(x: 0, y: 0, width: surfaceWidth, height: surfaceHeight))
            ctx.clip()
            ctx.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: surfaceWidth, y: surfaceHeight),
                options: []
            )
            ctx.restoreGState()
        }

        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.1).cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(CGRect(x: 1.5, y: 1.5, width: surfaceWidth - 3, height: surfaceHeight - 3))

        ctx.setStrokeColor(UIColor(white: 0, alpha: 0.85).cgColor)
        ctx.setLineWidth(5)
        ctx.stroke(CGRect(x: rail - 2.5, y: rail - 2.5, width: tableWidth + 5, height: tableHeight + 5))

        ctx.setStrokeColor(UIColor(white: 1, alpha: 0.07).cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(CGRect(x: rail - 7.5, y: rail - 7.5, width: tableWidth + 15, height: tableHeight + 15))
    }

    private func drawFelt(_ ctx: CGContext) {
        let feltRect = CGRect(x: rail, y: rail, width: tableWidth, height: tableHeight)
        ctx.setFillColor(Theme.green.cgColor)
        ctx.fill(feltRect)

        ctx.saveGState()
        ctx.clip(to: feltRect)
        ctx.setFillColor(UIColor(patternImage: clothImage).cgColor)
        ctx.fill(feltRect)
        ctx.restoreGState()

        let center = CGPoint(x: rail + tableWidth / 2, y: rail + tableHeight / 2)
        let colors = [
            UIColor(white: 0, alpha: 0),
            UIColor(white: 0, alpha: 0.08),
            UIColor(white: 0, alpha: 0.5),
        ]
        if let vignette = makeGradient(colors, [0, 0.62, 1]) {
            ctx.drawRadialGradient(
                vignette,
                startCenter: center,
                startRadius: min(tableWidth, tableHeight) * 0.16,
                endCenter: center,
                endRadius: tableWidth * 0.68,
                options: []
            )
        }

        ctx.setStrokeColor(UIColor(white: 0, alpha: 0.32).cgColor)
        ctx.setLineWidth(3)
        ctx.stroke(CGRect(x: rail + 1.5, y: rail + 1.5, width: tableWidth - 3, height: tableHeight - 3))
    }

    private func drawMarks(_ ctx: CGContext) {
        ctx.saveGState()

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.11).cgColor)
        ctx.setLineWidth(1)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: GameConstants.headX, y: 0))
        ctx.addLine(to: CGPoint(x: GameConstants.headX, y: tableHeight))
        ctx.strokePath()

        ctx.setFillColor(Theme.ink.withAlphaComponent(0.28).cgColor)
        ctx.fillEllipse(in: CGRect(x: GameConstants.footX - 2.1, y: tableHeight / 2 - 2.1, width: 4.2, height: 4.2))

        ctx.setFillColor(Theme.ink.withAlphaComponent(0.16).cgColor)
        ctx.fillEllipse(in: CGRect(x: GameConstants.headX - 1.7, y: tableHeight / 2 - 1.7, width: 3.4, height: 3.4))

        ctx.restoreGState()
    }

    private func drawDiamonds(_ ctx: CGContext) {
        for index in 1...7 where index != 4 {
            let x = rail + tableWidth * CGFloat(index) / 8
            diamond(ctx, x: x, y: rail * 0.48)
            diamond(ctx, x: x, y: rail + tableHeight + rail * 0.52)
        }
        for index in 1...3 {
            let y = rail + tableHeight * CGFloat(index) / 4
            diamond(ctx, x: rail * 0.48, y: y)
            diamond(ctx, x: rail + tableWidth + rail * 0.52, y: y)
        }
    }

    private func diamond(_ ctx: CGContext, x: CGFloat, y: CGFloat, size: CGFloat = 2.7) {
        ctx.beginPath()
        ctx.move(to: CGPoint(x: x, y: y - size))
        ctx.addLine(to: CGPoint(x: x + size, y: y))
        ctx.addLine(to: CGPoint(x: x, y: y + size))
        ctx.addLine(to: CGPoint(x: x - size, y: y))
        ctx.closePath()
        ctx.setFillColor(Theme.ink.withAlphaComponent(0.42).cgColor)
        ctx.fillPath()
    }

    private func drawPockets(_ ctx: CGContext) {
        for pocket in GameConstants.pockets {
            let x = rail + pocket.x
            let y = rail + pocket.y
            let radius = pocket.isCorner ? CGFloat(30) : CGFloat(29)

            ctx.setFillColor(UIColor(white: 0, alpha: 0.65).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - radius - 1.5, y: y - radius - 1.5, width: (radius + 1.5) * 2, height: (radius + 1.5) * 2))

            let colors = [UIColor(hex: 0x020202), UIColor(hex: 0x050505), UIColor(hex: 0x111111)]
            if let hole = makeGradient(colors, [0, 0.72, 1]) {
                ctx.drawRadialGradient(
                    hole,
                    startCenter: CGPoint(x: x - 2, y: y - 9),
                    startRadius: 2,
                    endCenter: CGPoint(x: x, y: y),
                    endRadius: radius,
                    options: []
                )
            }

            ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.16).cgColor)
            ctx.setLineWidth(1)
            ctx.strokeEllipse(in: CGRect(x: x - radius - 1.2, y: y - radius - 1.2, width: (radius + 1.2) * 2, height: (radius + 1.2) * 2))
        }
    }

    // MARK: - Balls

    private func drawBalls(_ ctx: CGContext) {
        for ball in engine.balls where ball.active {
            paintBall(ctx, number: ball.n, x: ball.x, y: ball.y, radius: r, alpha: 1)
        }
    }

    private func drawSinkAnims(_ ctx: CGContext) {
        for anim in engine.sinkAnims {
            let progress = min(max(anim.t / anim.duration, 0), 1)
            let eased = 1 - pow(1 - progress, 3)
            let x = anim.fromX + (anim.pocket.x - anim.fromX) * CGFloat(eased)
            let y = anim.fromY + (anim.pocket.y - anim.fromY) * CGFloat(eased)
            let radius = r * (1 - 0.58 * CGFloat(eased))
            paintBall(ctx, number: anim.n, x: x, y: y, radius: radius, alpha: 1 - CGFloat(eased) * 0.86)
        }
    }

    private func paintBall(_ ctx: CGContext, number: Int, x: CGFloat, y: CGFloat, radius: CGFloat, alpha: CGFloat) {
        let color = BallPalette.color(number)
        let stripe = BallPalette.isStripe(number)
        let isCue = number == 0

        ctx.saveGState()
        ctx.setAlpha(alpha)

        if alpha > 0.6 {
            ctx.setFillColor(UIColor(white: 0, alpha: 0.34).cgColor)
            ctx.fillEllipse(in: CGRect(
                x: x + 2.2 - radius * 1.05,
                y: y + 3.2 - radius * 0.84,
                width: radius * 2.1,
                height: radius * 1.68
            ))
        }

        let ballRect = CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)

        if stripe {
            ctx.setFillColor(UIColor(hex: 0xF1EEE3).cgColor)
            ctx.fillEllipse(in: ballRect)

            ctx.saveGState()
            ctx.addEllipse(in: ballRect)
            ctx.clip()
            ctx.setFillColor(color.cgColor)
            ctx.fill(CGRect(x: x - radius, y: y - radius * 0.56, width: radius * 2, height: radius * 1.12))
            ctx.restoreGState()
        } else {
            ctx.setFillColor((isCue ? UIColor(hex: 0xF1EEE3) : color).cgColor)
            ctx.fillEllipse(in: ballRect)
        }

        let shadeColors = [
            UIColor(white: 1, alpha: 0.16),
            UIColor(white: 1, alpha: 0),
            UIColor(white: 0, alpha: 0.28),
        ]
        if let shade = makeGradient(shadeColors, [0, 0.42, 1]) {
            ctx.drawRadialGradient(
                shade,
                startCenter: CGPoint(x: x - radius * 0.32, y: y - radius * 0.38),
                startRadius: radius * 0.18,
                endCenter: CGPoint(x: x, y: y),
                endRadius: radius,
                options: []
            )
        }

        if !isCue {
            let disc = radius * (number >= 10 ? 0.48 : 0.5)
            ctx.setFillColor(UIColor(hex: 0xF2EFE4).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - disc, y: y - disc, width: disc * 2, height: disc * 2))

            let fontSize = radius * (number >= 10 ? 0.55 : 0.68)
            let font = Theme.font(fontSize, weight: .bold)
            drawCenteredText(String(number), at: CGPoint(x: x, y: y + radius * 0.02), font: font, color: UIColor(hex: 0x0D0D0D), ctx: ctx)
        }

        let glossColors = [
            UIColor(white: 1, alpha: 0.38),
            UIColor(white: 1, alpha: 0.1),
            UIColor(white: 1, alpha: 0),
        ]
        if let gloss = makeGradient(glossColors, [0, 0.28, 1]) {
            ctx.drawRadialGradient(
                gloss,
                startCenter: CGPoint(x: x - radius * 0.36, y: y - radius * 0.42),
                startRadius: radius * 0.03,
                endCenter: CGPoint(x: x - radius * 0.28, y: y - radius * 0.3),
                endRadius: radius * 0.82,
                options: []
            )
        }

        ctx.setStrokeColor(UIColor(white: 0, alpha: 0.42).cgColor)
        ctx.setLineWidth(0.7)
        ctx.strokeEllipse(in: ballRect)

        ctx.restoreGState()
    }

    // MARK: - Aiming

    private func castRay(origin: CGPoint, direction: CGPoint) -> RayHit {
        var hit = RayHit()
        var bestT = CGFloat.infinity
        var bestBall: Ball?
        var cushionT = CGFloat.infinity
        var normalX: CGFloat = 0
        var normalY: CGFloat = 0

        for ball in engine.balls where ball.active && !ball.isCue {
            let ox = ball.x - origin.x
            let oy = ball.y - origin.y
            let projection = ox * direction.x + oy * direction.y
            if projection <= 0 { continue }

            let perpSq = ox * ox + oy * oy - projection * projection
            let hitRadius = r * 2
            if perpSq > hitRadius * hitRadius { continue }

            let offset = sqrt(max(0, hitRadius * hitRadius - perpSq))
            var t = projection - offset
            if t < 0 { t = projection + offset }
            if t >= 0 && t < bestT {
                bestT = t
                bestBall = ball
            }
        }

        if direction.x > 0.00001 {
            let t = (tableWidth - r - origin.x) / direction.x
            if t > 0 && t < cushionT { cushionT = t; normalX = -1; normalY = 0 }
        } else if direction.x < -0.00001 {
            let t = (r - origin.x) / direction.x
            if t > 0 && t < cushionT { cushionT = t; normalX = 1; normalY = 0 }
        }

        if direction.y > 0.00001 {
            let t = (tableHeight - r - origin.y) / direction.y
            if t > 0 && t < cushionT { cushionT = t; normalX = 0; normalY = -1 }
        } else if direction.y < -0.00001 {
            let t = (r - origin.y) / direction.y
            if t > 0 && t < cushionT { cushionT = t; normalX = 0; normalY = 1 }
        }

        if let ball = bestBall, bestT <= cushionT {
            hit.kind = .ball
            hit.ball = ball
            hit.t = bestT
            hit.x = origin.x + direction.x * bestT
            hit.y = origin.y + direction.y * bestT
            hit.ghostX = hit.x
            hit.ghostY = hit.y
            return hit
        }

        if cushionT < CGFloat.infinity {
            hit.kind = .cushion
            hit.t = cushionT
            hit.x = origin.x + direction.x * cushionT
            hit.y = origin.y + direction.y * cushionT
            hit.nx = normalX
            hit.ny = normalY
            return hit
        }

        hit.kind = .none
        hit.x = origin.x
        hit.y = origin.y
        return hit
    }

    private func drawAim(_ ctx: CGContext) {
        guard engine.phase == .aim, let cue = engine.cue, cue.active else { return }

        let direction = CGPoint(x: cos(engine.aim), y: sin(engine.aim))
        let hit = castRay(origin: CGPoint(x: cue.x, y: cue.y), direction: direction)

        ctx.saveGState()
        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.72).cgColor)
        ctx.setLineWidth(1.25)
        let phase = -CGFloat((now * 1000 * 0.018).truncatingRemainder(dividingBy: 13))
        ctx.setLineDash(phase: phase, lengths: [6, 7])
        ctx.beginPath()
        ctx.move(to: CGPoint(x: cue.x + direction.x * (r + 2), y: cue.y + direction.y * (r + 2)))
        ctx.addLine(to: CGPoint(x: hit.x, y: hit.y))
        ctx.strokePath()

        if hit.kind == .ball, let ball = hit.ball {
            let normalX = ball.x - hit.ghostX
            let normalY = ball.y - hit.ghostY
            let length = sqrt(normalX * normalX + normalY * normalY)
            let ux = length > 0 ? normalX / length : 0
            let uy = length > 0 ? normalY / length : 0

            ctx.setLineDash(phase: 0, lengths: [3, 3])
            ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.58).cgColor)
            ctx.setLineWidth(1)
            ctx.strokeEllipse(in: CGRect(x: hit.ghostX - r, y: hit.ghostY - r, width: r * 2, height: r * 2))

            ctx.setLineDash(phase: 0, lengths: [])
            ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(1.7)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: ball.x + ux * (r + 1), y: ball.y + uy * (r + 1)))
            ctx.addLine(to: CGPoint(x: ball.x + ux * (r + 54), y: ball.y + uy * (r + 54)))
            ctx.strokePath()

            ctx.setFillColor(Theme.ink.withAlphaComponent(0.9).cgColor)
            ctx.fillEllipse(in: CGRect(
                x: ball.x + ux * (r + 55) - 1.8,
                y: ball.y + uy * (r + 55) - 1.8,
                width: 3.6,
                height: 3.6
            ))
        } else if hit.kind == .cushion {
            let dot = direction.x * hit.nx + direction.y * hit.ny
            let reflectedX = direction.x - 2 * dot * hit.nx
            let reflectedY = direction.y - 2 * dot * hit.ny

            ctx.setLineDash(phase: 0, lengths: [3, 5])
            ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.34).cgColor)
            ctx.setLineWidth(1)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: hit.x, y: hit.y))
            ctx.addLine(to: CGPoint(x: hit.x + reflectedX * 62, y: hit.y + reflectedY * 62))
            ctx.strokePath()

            ctx.setLineDash(phase: 0, lengths: [])
            ctx.setFillColor(Theme.ink.withAlphaComponent(0.8).cgColor)
            ctx.fillEllipse(in: CGRect(x: hit.x - 1.6, y: hit.y - 1.6, width: 3.2, height: 3.2))
        }

        ctx.restoreGState()
    }

    private func drawCueStick(_ ctx: CGContext) {
        guard engine.phase == .aim, let cue = engine.cue, cue.active else { return }

        let dx = cos(engine.aim)
        let dy = sin(engine.aim)
        let pull = 7 + engine.power * 110
        let near = r * 2 + pull

        let dirX = -dx
        let dirY = -dy
        let minX = -rail + 26
        let maxX = tableWidth + rail - 26
        let minY = -rail + 26
        let maxY = tableHeight + rail - 26

        var room = CGFloat.infinity
        if dirX > 0.00001 {
            room = min(room, (maxX - cue.x) / dirX)
        } else if dirX < -0.00001 {
            room = min(room, (minX - cue.x) / dirX)
        }
        if dirY > 0.00001 {
            room = min(room, (maxY - cue.y) / dirY)
        } else if dirY < -0.00001 {
            room = min(room, (minY - cue.y) / dirY)
        }

        let far = min(near + 255, room - 4)
        if far < near + 26 { return }
        let mid = min(near + 150, far - 22)

        let x1 = cue.x - dx * near
        let y1 = cue.y - dy * near
        let x2 = cue.x - dx * mid
        let y2 = cue.y - dy * mid
        let x3 = cue.x - dx * far
        let y3 = cue.y - dy * far

        ctx.saveGState()
        ctx.setLineCap(.round)

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.82).cgColor)
        ctx.setLineWidth(3.1)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: x1, y: y1))
        ctx.addLine(to: CGPoint(x: x2, y: y2))
        ctx.strokePath()

        ctx.setStrokeColor(UIColor(white: 0.03, alpha: 0.94).cgColor)
        ctx.setLineWidth(5.2)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: x2, y: y2))
        ctx.addLine(to: CGPoint(x: x3, y: y3))
        ctx.strokePath()

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.42).cgColor)
        ctx.setLineWidth(0.9)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: x2, y: y2))
        ctx.addLine(to: CGPoint(x: x3, y: y3))
        ctx.strokePath()

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.88).cgColor)
        ctx.setLineWidth(5.2)
        ctx.beginPath()
        ctx.move(to: CGPoint(x: x3, y: y3))
        ctx.addLine(to: CGPoint(x: x3 - dx * 10, y: y3 - dy * 10))
        ctx.strokePath()

        ctx.setFillColor(Theme.ink.withAlphaComponent(0.95).cgColor)
        ctx.fillEllipse(in: CGRect(x: x1 - 1.5, y: y1 - 1.5, width: 3, height: 3))

        ctx.restoreGState()
    }

    private func drawChargeRing(_ ctx: CGContext) {
        guard engine.isCharging, engine.power >= 0.002, let cue = engine.cue, cue.active else { return }

        let power = min(max(engine.power, 0), 1)
        let radius = r + 7
        let start = -CGFloat.pi / 2
        let end = start + CGFloat.pi * 2 * power
        let full = power > 0.985
        let pulse = full ? 0.72 + 0.28 * CGFloat(sin(now * 1000 / 85)) : 0.92

        ctx.saveGState()

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.16).cgColor)
        ctx.setLineWidth(1)
        ctx.strokeEllipse(in: CGRect(x: cue.x - radius, y: cue.y - radius, width: radius * 2, height: radius * 2))

        ctx.setStrokeColor(Theme.ink.withAlphaComponent(pulse).cgColor)
        ctx.setLineWidth(1.8)
        ctx.setLineCap(.round)
        ctx.beginPath()
        ctx.addArc(center: CGPoint(x: cue.x, y: cue.y), radius: radius, startAngle: start, endAngle: end, clockwise: false)
        ctx.strokePath()

        ctx.setFillColor(Theme.ink.withAlphaComponent(0.92).cgColor)
        let tip = CGPoint(x: cue.x + cos(end) * radius, y: cue.y + sin(end) * radius)
        ctx.fillEllipse(in: CGRect(x: tip.x - 1.6, y: tip.y - 1.6, width: 3.2, height: 3.2))

        ctx.restoreGState()
    }

    private func drawHandGuide(_ ctx: CGContext) {
        guard engine.phase == .inHand, let cue = engine.cue else { return }
        let invalid = engine.hand?.invalid ?? false

        ctx.saveGState()
        ctx.setLineDash(phase: 0, lengths: [4, 5])
        ctx.setStrokeColor(Theme.ink.withAlphaComponent(invalid ? 0.88 : 0.5).cgColor)
        ctx.setLineWidth(1.1)
        ctx.strokeEllipse(in: CGRect(x: cue.x - r - 6, y: cue.y - r - 6, width: (r + 6) * 2, height: (r + 6) * 2))

        if invalid {
            ctx.setLineDash(phase: 0, lengths: [])
            ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.9).cgColor)
            ctx.setLineWidth(1.4)
            ctx.beginPath()
            ctx.move(to: CGPoint(x: cue.x - 5, y: cue.y - 5))
            ctx.addLine(to: CGPoint(x: cue.x + 5, y: cue.y + 5))
            ctx.move(to: CGPoint(x: cue.x + 5, y: cue.y - 5))
            ctx.addLine(to: CGPoint(x: cue.x - 5, y: cue.y + 5))
            ctx.strokePath()
        }

        ctx.restoreGState()
    }

    // MARK: - Helpers

    private func makeGradient(_ colors: [UIColor], _ locations: [CGFloat]) -> CGGradient? {
        let cgColors = colors.map { $0.cgColor } as CFArray
        return CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cgColors, locations: locations)
    }

    private func drawCenteredText(
        _ text: String,
        at point: CGPoint,
        font: UIFont,
        color: UIColor,
        ctx: CGContext
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
        ]
        let size = (text as NSString).size(withAttributes: attributes)
        UIGraphicsPushContext(ctx)
        (text as NSString).draw(
            at: CGPoint(x: point.x - size.width / 2, y: point.y - size.height / 2),
            withAttributes: attributes
        )
        UIGraphicsPopContext()
    }

    private func makeClothImage() -> UIImage {
        let size = CGSize(width: 256, height: 256)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let ctx = context.cgContext
            ctx.setFillColor(UIColor.clear.cgColor)
            ctx.fill(CGRect(origin: .zero, size: size))

            for _ in 0..<2300 {
                let x = CGFloat.random(in: 0..<size.width)
                let y = CGFloat.random(in: 0..<size.height)
                let light = Bool.random()
                let alpha = light
                    ? 0.012 + CGFloat.random(in: 0...0.022)
                    : 0.012 + CGFloat.random(in: 0...0.030)
                ctx.setFillColor((light ? UIColor.white : UIColor.black).withAlphaComponent(alpha).cgColor)
                let w = 0.7 + CGFloat.random(in: 0...1.2)
                let h = 0.7 + CGFloat.random(in: 0...1.2)
                ctx.fill(CGRect(x: x, y: y, width: w, height: h))
            }

            ctx.setStrokeColor(UIColor.white.withAlphaComponent(0.012).cgColor)
            ctx.setLineWidth(0.5)
            var y: CGFloat = 0
            while y < size.height {
                ctx.beginPath()
                ctx.move(to: CGPoint(x: 0, y: y))
                ctx.addLine(to: CGPoint(x: size.width, y: y + 0.4))
                ctx.strokePath()
                y += 3
            }
        }
    }

    // MARK: - Touch input

    var onInteraction: (() -> Void)?
    private weak var activeTouch: UITouch?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !engine.paused, activeTouch == nil, let touch = touches.first else { return }
        guard engine.phase == .aim || engine.phase == .inHand else { return }

        onInteraction?()
        activeTouch = touch
        let point = gamePoint(for: touch)

        if engine.phase == .inHand {
            engine.beginHandDrag()
            engine.updateHandDrag(to: point)
        } else {
            engine.setAim(from: point)
            engine.startCharge(source: .canvas)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(where: { $0 === touch }) else { return }
        guard !engine.paused else { return }
        let point = gamePoint(for: touch)

        if engine.phase == .inHand {
            engine.updateHandDrag(to: point)
        } else if engine.phase == .aim {
            engine.setAim(from: point)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(where: { $0 === touch }) else { return }
        activeTouch = nil

        if engine.phase == .inHand {
            engine.finishHandDrag()
        } else if engine.phase == .aim {
            engine.releaseCharge()
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = activeTouch, touches.contains(where: { $0 === touch }) else { return }
        activeTouch = nil

        if engine.phase == .inHand {
            engine.cancelHandDrag()
        } else if engine.phase == .aim {
            engine.cancelCharge()
        }
    }

    private func gamePoint(for touch: UITouch) -> CGPoint {
        let point = touch.location(in: self)
        let scale = min(bounds.width / surfaceWidth, bounds.height / surfaceHeight)
        guard scale > 0 else { return .zero }
        let offsetX = (bounds.width - surfaceWidth * scale) / 2
        let offsetY = (bounds.height - surfaceHeight * scale) / 2
        return CGPoint(
            x: (point.x - offsetX) / scale - rail,
            y: (point.y - offsetY) / scale - rail
        )
    }
}
