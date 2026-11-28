import UIKit

// MARK: - Brand

final class BrandMarkView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let inset: CGFloat = 0.5
        ctx.setStrokeColor(Theme.ink.cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(rect.insetBy(dx: inset, dy: inset))

        let dot: CGFloat = 3
        ctx.setFillColor(Theme.ink.withAlphaComponent(0.35).cgColor)
        for point in [
            CGPoint(x: 0, y: 0),
            CGPoint(x: rect.width, y: 0),
            CGPoint(x: 0, y: rect.height),
            CGPoint(x: rect.width, y: rect.height),
        ] {
            ctx.fill(CGRect(x: point.x - dot / 2, y: point.y - dot / 2, width: dot, height: dot))
        }

        let font = Theme.font(rect.height * 0.44, weight: .bold)
        let text = "8" as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: Theme.ink]
        let size = text.size(withAttributes: attributes)
        UIGraphicsPushContext(ctx)
        text.draw(at: CGPoint(x: (rect.width - size.width) / 2, y: (rect.height - size.height) / 2), withAttributes: attributes)
        UIGraphicsPopContext()
    }
}

// MARK: - Icon button

final class IconButton: UIButton {
    init(symbol: String) {
        super.init(frame: .zero)
        backgroundColor = .clear
        tintColor = Theme.muted
        layer.borderWidth = 1
        layer.borderColor = UIColor.clear.cgColor
        setImage(UIImage(systemName: symbol), for: .normal)
        imageView?.contentMode = .scaleAspectFit
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            layer.borderColor = (isHighlighted ? Theme.line : UIColor.clear).cgColor
            backgroundColor = isHighlighted ? UIColor(white: 1, alpha: 0.045) : .clear
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView?.frame = CGRect(x: (bounds.width - 16) / 2, y: (bounds.height - 16) / 2, width: 16, height: 16)
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 31, height: 31)
    }
}

final class ToolsView: UIView {
    let soundButton = IconButton(symbol: "speaker.wave.2")
    let rulesButton = IconButton(symbol: "questionmark")
    let resetButton = IconButton(symbol: "arrow.counterclockwise")

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(soundButton)
        addSubview(rulesButton)
        addSubview(resetButton)
        soundButton.accessibilityLabel = "声音"
        rulesButton.accessibilityLabel = "规则与操作"
        resetButton.accessibilityLabel = "重新开局"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setSoundEnabled(_ enabled: Bool) {
        soundButton.setImage(UIImage(systemName: enabled ? "speaker.wave.2" : "speaker.slash"), for: .normal)
        soundButton.accessibilityLabel = enabled ? "静音" : "开启声音"
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let buttonSize: CGFloat = 31
        let startX = max(0, bounds.width - buttonSize * 3)
        let buttons = [soundButton, rulesButton, resetButton]
        for (index, button) in buttons.enumerated() {
            button.frame = CGRect(
                x: startX + CGFloat(index) * buttonSize,
                y: (bounds.height - buttonSize) / 2,
                width: buttonSize,
                height: buttonSize
            )
        }
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 93, height: 31)
    }
}

// MARK: - Pips

final class PipsView: UIView {
    var numbers: [Int] = []
    var activeNumbers: Set<Int> = []
    var isEight = false
    var isEmpty = true
    var compact = false
    var onLightBackground = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        contentMode = .redraw
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }

        if isEmpty {
            let size: CGFloat = compact ? 7 : 9
            let gap: CGFloat = compact ? 3 : 3
            for index in 0..<7 {
                let x = CGFloat(index) * (size + gap)
                let circle = CGRect(x: x, y: (rect.height - size) / 2, width: size, height: size)
                ctx.setStrokeColor(onLightBackground ? UIColor(white: 0, alpha: 0.28).cgColor : Theme.line.cgColor)
                ctx.setLineWidth(1)
                ctx.strokeEllipse(in: circle)
            }
            return
        }

        if isEight {
            let size: CGFloat = compact ? 11 : 14
            let circle = CGRect(x: 0, y: (rect.height - size) / 2, width: size, height: size)
            ctx.setFillColor(UIColor(hex: 0x151515).cgColor)
            ctx.fillEllipse(in: circle)
            ctx.setStrokeColor(onLightBackground ? UIColor(white: 0, alpha: 0.42).cgColor : Theme.ink.withAlphaComponent(0.34).cgColor)
            ctx.setLineWidth(1)
            ctx.strokeEllipse(in: circle)
            drawCentered("8", in: circle, fontSize: size * 0.5, color: Theme.ink)
            return
        }

        let gap: CGFloat = compact ? 3 : 3
        let maximum: CGFloat = compact ? 11 : 14
        let available = (rect.width - gap * 6) / 7
        let size = max(6, min(maximum, available))
        let font = Theme.font(size * 0.5, weight: .bold)

        for (index, number) in numbers.enumerated() {
            let x = CGFloat(index) * (size + gap)
            let circle = CGRect(x: x, y: (rect.height - size) / 2, width: size, height: size)
            let color = BallPalette.color(number)
            let gone = !activeNumbers.contains(number)

            ctx.saveGState()
            ctx.setAlpha(gone ? 0.16 : 1)
            ctx.addEllipse(in: circle)
            ctx.clip()

            if BallPalette.isStripe(number) {
                ctx.setFillColor(UIColor(hex: 0xF1EEE3).cgColor)
                ctx.fill(circle)
                ctx.setFillColor(color.cgColor)
                ctx.fill(CGRect(x: circle.minX, y: circle.minY + size * 0.27, width: size, height: size * 0.46))
            } else {
                ctx.setFillColor(color.cgColor)
                ctx.fill(circle)
            }

            ctx.restoreGState()

            ctx.saveGState()
            ctx.setAlpha(gone ? 0.16 : 1)
            ctx.setStrokeColor(UIColor(white: 0, alpha: 0.28).cgColor)
            ctx.setLineWidth(1)
            ctx.strokeEllipse(in: circle)
            if size >= 10 {
                drawCentered(String(number), in: circle, font: font, color: UIColor(hex: 0x0B0B0B))
            }
            ctx.restoreGState()
        }
    }

    private func drawCentered(_ text: String, in rect: CGRect, fontSize: CGFloat, color: UIColor) {
        drawCentered(text, in: rect, font: Theme.font(fontSize, weight: .bold), color: color)
    }

    private func drawCentered(_ text: String, in rect: CGRect, font: UIFont, color: UIColor) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let size = (text as NSString).size(withAttributes: attributes)
        UIGraphicsPushContext(ctx)
        (text as NSString).draw(
            at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
            withAttributes: attributes
        )
        UIGraphicsPopContext()
    }
}

// MARK: - Player card

final class PlayerCardView: UIView {
    private let indexLabel = UILabel()
    private let nameLabel = UILabel()
    private let badgeLabel = InsetLabel()
    private let pipsView = PipsView()
    private let metaLabel = UILabel()
    private var active = false
    private var short = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.cardFill
        layer.borderWidth = 1
        layer.borderColor = Theme.line.cgColor

        indexLabel.text = "P1"
        indexLabel.textColor = Theme.dim
        nameLabel.text = "玩家一"
        nameLabel.textColor = Theme.ink
        badgeLabel.text = "待定"
        badgeLabel.textColor = Theme.ink
        badgeLabel.layer.borderWidth = 1
        badgeLabel.layer.borderColor = Theme.ink.withAlphaComponent(0.62).cgColor
        badgeLabel.insets = UIEdgeInsets(top: 2, left: 5, bottom: 2, right: 5)
        metaLabel.text = "球组未定"
        metaLabel.textColor = Theme.dim
        metaLabel.numberOfLines = 1

        addSubview(indexLabel)
        addSubview(nameLabel)
        addSubview(badgeLabel)
        addSubview(pipsView)
        addSubview(metaLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(engine: GameEngine, player: Int) {
        let group = engine.groups[player]
        let isActive = engine.phase == .over ? engine.winner == player : engine.current == player
        let onEight = group.map { engine.groupRemaining($0) == 0 } ?? false
        self.active = isActive
        self.short = bounds.height < 50

        indexLabel.text = "P\(player + 1)"
        nameLabel.text = BallPalette.playerName(player)

        if let group = group {
            if onEight {
                badgeLabel.text = "黑八"
                metaLabel.text = "目标 · 黑八"
                pipsView.isEmpty = false
                pipsView.isEight = true
                pipsView.numbers = []
                pipsView.activeNumbers = []
            } else {
                badgeLabel.text = BallPalette.groupName(group)
                let remaining = engine.groupRemaining(group)
                metaLabel.text = "剩余 \(remaining) 球"
                let nums = group == 0 ? Array(1...7) : Array(9...15)
                pipsView.isEmpty = false
                pipsView.isEight = false
                pipsView.numbers = nums
                pipsView.activeNumbers = Set(nums.filter { number in
                    engine.balls.first { $0.n == number }?.active == true
                })
            }
        } else {
            badgeLabel.text = "待定"
            metaLabel.text = "球组未定"
            pipsView.isEmpty = true
            pipsView.isEight = false
            pipsView.numbers = []
            pipsView.activeNumbers = []
        }

        if engine.phase == .over {
            metaLabel.text = player == engine.winner ? "本局胜出" : "本局结束"
        }

        applyAppearance()
        setNeedsLayout()
        pipsView.setNeedsDisplay()
    }

    private func applyAppearance() {
        backgroundColor = active ? Theme.ink : Theme.cardFill
        layer.borderColor = (active ? Theme.ink : Theme.line).cgColor

        let foreground = active ? Theme.black : Theme.ink
        indexLabel.textColor = active ? UIColor(white: 0, alpha: 0.48) : Theme.dim
        nameLabel.textColor = foreground
        badgeLabel.textColor = foreground
        badgeLabel.layer.borderColor = foreground.withAlphaComponent(active ? 0.72 : 0.62).cgColor
        metaLabel.textColor = active ? UIColor(white: 0, alpha: 0.56) : Theme.dim
        pipsView.onLightBackground = active
        pipsView.setNeedsDisplay()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        short = bounds.height < 50
        let padX: CGFloat = short ? 8 : 11
        let padY: CGFloat = short ? 5 : 8
        let topHeight: CGFloat = short ? 14 : 16

        indexLabel.frame = CGRect(x: padX, y: padY, width: 22, height: topHeight)
        indexLabel.font = Theme.font(short ? 6 : 7, weight: .regular)

        let badgeSize = badgeLabel.sizeThatFits(CGSize(width: 60, height: topHeight))
        let badgeWidth = min(64, badgeSize.width)
        badgeLabel.font = Theme.font(short ? 6 : 7, weight: .regular)
        badgeLabel.frame = CGRect(
            x: bounds.width - padX - badgeWidth,
            y: padY,
            width: badgeWidth,
            height: short ? 13 : 15
        )

        nameLabel.frame = CGRect(
            x: indexLabel.frame.maxX + 7,
            y: padY - 1,
            width: max(0, badgeLabel.frame.minX - padX - indexLabel.frame.maxX - 12),
            height: topHeight
        )
        nameLabel.font = Theme.font(short ? 10 : 12, weight: .semibold)

        if short {
            pipsView.isHidden = true
            metaLabel.frame = CGRect(x: padX, y: padY + 16, width: bounds.width - padX * 2, height: 10)
        } else {
            pipsView.isHidden = false
            let pipsY = padY + topHeight + 4
            let pipsHeight: CGFloat = 14
            pipsView.frame = CGRect(x: padX, y: pipsY, width: bounds.width - padX * 2, height: pipsHeight)
            pipsView.compact = bounds.height < 60
            metaLabel.frame = CGRect(
                x: padX,
                y: pipsView.frame.maxY + 4,
                width: bounds.width - padX * 2,
                height: 10
            )
        }
        metaLabel.font = Theme.font(short ? 6 : 7, weight: .regular)
    }
}

final class InsetLabel: UILabel {
    var insets = UIEdgeInsets.zero

    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: insets))
    }

    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(
            width: size.width + insets.left + insets.right,
            height: size.height + insets.top + insets.bottom
        )
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let fitted = super.sizeThatFits(CGSize(
            width: size.width - insets.left - insets.right,
            height: size.height - insets.top - insets.bottom
        ))
        return CGSize(
            width: fitted.width + insets.left + insets.right,
            height: fitted.height + insets.top + insets.bottom
        )
    }
}

// MARK: - Scoreboard

final class ScoreboardView: UIView {
    private let leftCard = PlayerCardView()
    private let rightCard = PlayerCardView()
    private let vsLabel = UILabel()
    var short = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        vsLabel.text = "VS"
        vsLabel.textColor = Theme.dim
        vsLabel.font = Theme.font(7, weight: .regular)
        vsLabel.textAlignment = .center
        addSubview(leftCard)
        addSubview(rightCard)
        addSubview(vsLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(engine: GameEngine, short: Bool) {
        self.short = short
        leftCard.update(engine: engine, player: 0)
        rightCard.update(engine: engine, player: 1)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let gap: CGFloat = short ? 6 : 9
        let vsWidth: CGFloat = short ? 14 : 18
        let cardWidth = max(0, (bounds.width - vsWidth - gap * 2) / 2)
        let cardHeight = bounds.height

        leftCard.frame = CGRect(x: 0, y: 0, width: cardWidth, height: cardHeight)
        vsLabel.frame = CGRect(x: cardWidth + gap, y: 0, width: vsWidth, height: cardHeight)
        rightCard.frame = CGRect(x: cardWidth + gap + vsWidth + gap, y: 0, width: cardWidth, height: cardHeight)
        vsLabel.font = Theme.font(short ? 6 : 7, weight: .regular)
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 414, height: 66)
    }
}

// MARK: - Top bar

final class TopBarView: UIView {
    let brandMark = BrandMarkView()
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let scoreboard = ScoreboardView()
    let tools = ToolsView()

    var compact = false
    var short = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        layer.borderWidth = 0

        titleLabel.text = "黑八"
        titleLabel.textColor = Theme.ink
        subtitleLabel.text = "NOIR EIGHT · LOCAL TWO PLAYER"
        subtitleLabel.textColor = Theme.dim

        addSubview(brandMark)
        addSubview(titleLabel)
        addSubview(subtitleLabel)
        addSubview(scoreboard)
        addSubview(tools)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(engine: GameEngine, soundEnabled: Bool) {
        tools.setSoundEnabled(soundEnabled)
        scoreboard.update(engine: engine, short: short)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutBrand()
    }

    private func layoutBrand() {
        let h = bounds.height
        let markSize: CGFloat = short ? 24 : (compact ? 27 : 34)
        let titleSize: CGFloat = short ? 12 : (compact ? 14 : 16)

        titleLabel.font = Theme.font(titleSize, weight: .semibold)
        titleLabel.attributedText = Theme.tracked(
            "黑八",
            font: Theme.font(titleSize, weight: .semibold),
            color: Theme.ink,
            kern: titleSize * 0.24
        )
        subtitleLabel.font = Theme.font(7, weight: .regular)
        subtitleLabel.attributedText = Theme.tracked(
            "NOIR EIGHT · LOCAL TWO PLAYER",
            font: Theme.font(7, weight: .regular),
            color: Theme.dim,
            kern: 1.6
        )
        subtitleLabel.isHidden = compact || short

        if compact && !short {
            brandMark.frame = CGRect(x: 0, y: 1, width: markSize, height: markSize)
            titleLabel.frame = CGRect(x: markSize + 8, y: 0, width: 110, height: 28)
            tools.frame = CGRect(x: bounds.width - 93, y: 0, width: 93, height: 31)
            scoreboard.short = false
            scoreboard.frame = CGRect(x: 0, y: 34, width: bounds.width, height: max(0, h - 34))
        } else {
            brandMark.frame = CGRect(x: 0, y: (h - markSize) / 2, width: markSize, height: markSize)
            titleLabel.frame = CGRect(x: markSize + 12, y: short ? (h - 14) / 2 : 10, width: 150, height: titleSize + 4)
            subtitleLabel.frame = CGRect(x: markSize + 12, y: 30, width: 230, height: 10)
            tools.frame = CGRect(x: bounds.width - 93, y: (h - 31) / 2, width: 93, height: 31)

            let leftReserve: CGFloat = 190
            let rightReserve: CGFloat = 100
            let available = max(0, bounds.width - leftReserve - rightReserve)
            let scoreWidth = min(414, available)
            scoreboard.short = short
            scoreboard.frame = CGRect(
                x: (bounds.width - scoreWidth) / 2,
                y: (h - min(h, 66)) / 2,
                width: scoreWidth,
                height: min(h, 66)
            )
        }

        titleLabel.textAlignment = .left
        subtitleLabel.textAlignment = .left
        setNeedsDisplay()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: compact && !short ? 98 : (short ? 46 : 58))
    }
}

// MARK: - Dock

final class DockView: UIView {
    private let dot = UIView()
    private let turnLabel = UILabel()
    private let hintLabel = UILabel()
    private let noteLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        layer.borderWidth = 0

        dot.backgroundColor = Theme.ink
        dot.layer.cornerRadius = 2.5
        dot.layer.shadowColor = UIColor.white.cgColor
        dot.layer.shadowOpacity = 0.08
        dot.layer.shadowRadius = 3
        dot.layer.shadowOffset = .zero

        turnLabel.textColor = Theme.ink
        hintLabel.textColor = Theme.dim
        hintLabel.numberOfLines = 1
        noteLabel.text = "DRAG · HOLD · RELEASE"
        noteLabel.textColor = Theme.dim
        noteLabel.textAlignment = .right

        [dot, turnLabel, hintLabel, noteLabel].forEach(addSubview)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(engine: GameEngine) {
        let group = engine.groups[engine.current]
        let onEight = group.map { engine.groupRemaining($0) == 0 } ?? false
        let player = BallPalette.playerName(engine.current)

        switch engine.phase {
        case .over:
            turnLabel.text = "\(BallPalette.playerName(engine.winner ?? 0)) 获胜"
            hintLabel.text = "点击「再来一局」继续"
            dot.alpha = 0.2
        case .rolling:
            turnLabel.text = "\(player) · 击球"
            hintLabel.text = "球在滚动，等待本杆结束"
            dot.alpha = 1
        case .inHand:
            turnLabel.text = "\(player) · 自由球"
            hintLabel.text = "拖动白球到台面空位后松开"
            dot.alpha = 1
        case .menu:
            turnLabel.text = "玩家一 · 开球"
            hintLabel.text = "拖动台面瞄准 · 按住台面蓄力，松开击球"
            dot.alpha = 1
        case .aim:
            if let group = group {
                if onEight {
                    turnLabel.text = "\(player) · 黑八"
                } else {
                    turnLabel.text = "\(player) · \(BallPalette.groupName(group))"
                }
            } else {
                turnLabel.text = "\(player) · 开台"
            }

            if engine.isCharging {
                hintLabel.text = "蓄力中 · 拖动调整 · 松开击球"
            } else if engine.isBreak {
                hintLabel.text = "开球 · 拖动瞄准 · 按住台面蓄力"
            } else if group == nil {
                hintLabel.text = "开台 · 拖动瞄准 · 按住台面蓄力"
            } else if onEight {
                hintLabel.text = "目标黑八 · 拖动瞄准 · 按住台面蓄力"
            } else {
                hintLabel.text = "目标 \(BallPalette.groupRange(group!)) · 拖动瞄准 · 按住台面蓄力"
            }
            dot.alpha = 1
        }

        turnLabel.font = Theme.font(bounds.height < 40 ? 9 : 11, weight: .semibold)
        hintLabel.font = Theme.font(bounds.height < 40 ? 8 : 10, weight: .regular)
        noteLabel.font = Theme.font(7, weight: .regular)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let short = bounds.height < 40
        let labelSize: CGFloat = short ? 9 : 11
        let hintSize: CGFloat = short ? 8 : 10

        turnLabel.font = Theme.font(labelSize, weight: .semibold)
        hintLabel.font = Theme.font(hintSize, weight: .regular)
        noteLabel.font = Theme.font(short ? 6 : 7, weight: .regular)

        dot.frame = CGRect(x: 0, y: short ? 6 : 5, width: 5, height: 5)
        turnLabel.frame = CGRect(x: 14, y: 0, width: bounds.width - 150, height: short ? 13 : 16)
        hintLabel.frame = CGRect(x: 14, y: short ? 13 : 17, width: bounds.width - 130, height: 14)
        noteLabel.isHidden = bounds.width < 600
        noteLabel.frame = CGRect(x: bounds.width - 130, y: bounds.height - 12, width: 130, height: 10)
    }
}
