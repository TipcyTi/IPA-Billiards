import UIKit

// MARK: - Start button

final class StartButton: UIControl {
    private let titleLabel = UILabel()
    private let arrowLabel = UILabel()
    private var titleText = ""

    var title: String {
        get { titleText }
        set {
            titleText = newValue
            updateTitle()
            accessibilityLabel = newValue
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        layer.borderWidth = 1
        layer.borderColor = Theme.ink.cgColor

        titleLabel.textColor = Theme.ink
        titleLabel.font = Theme.font(11, weight: .semibold)
        arrowLabel.text = "→"
        arrowLabel.textColor = Theme.ink
        arrowLabel.font = Theme.font(14, weight: .regular)
        arrowLabel.textAlignment = .right

        addSubview(titleLabel)
        addSubview(arrowLabel)
        isAccessibilityElement = true
        accessibilityTraits = .button
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isHighlighted: Bool {
        didSet {
            backgroundColor = isHighlighted ? Theme.ink : .clear
            arrowLabel.textColor = isHighlighted ? Theme.black : Theme.ink
            updateTitle()
        }
    }

    private func updateTitle() {
        titleLabel.attributedText = Theme.tracked(
            titleText,
            font: Theme.font(11, weight: .semibold),
            color: isHighlighted ? Theme.black : Theme.ink,
            kern: 2.2
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        titleLabel.frame = CGRect(x: 17, y: 0, width: max(0, bounds.width - 60), height: bounds.height)
        arrowLabel.frame = CGRect(x: bounds.width - 38, y: 0, width: 21, height: bounds.height)
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: 370, height: 46)
    }
}

// MARK: - Help row

final class HelpItemView: UIView {
    private let numberLabel = UILabel()
    private let textLabel = UILabel()
    var vertical: Bool

    init(number: String, text: String, vertical: Bool) {
        self.vertical = vertical
        super.init(frame: .zero)
        numberLabel.textColor = Theme.dim
        numberLabel.attributedText = Theme.tracked(
            number,
            font: Theme.font(7, weight: .regular),
            color: Theme.dim,
            kern: 1.4
        )

        textLabel.text = text
        textLabel.font = Theme.font(10, weight: .regular)
        textLabel.textColor = Theme.muted
        textLabel.numberOfLines = 1

        addSubview(numberLabel)
        addSubview(textLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if vertical {
            numberLabel.frame = CGRect(x: 0, y: 0, width: 20, height: 18)
            textLabel.frame = CGRect(x: 22, y: 0, width: max(0, bounds.width - 22), height: 18)
        } else {
            numberLabel.frame = CGRect(x: 0, y: 0, width: 20, height: 10)
            textLabel.frame = CGRect(x: 0, y: 13, width: bounds.width, height: 14)
        }
    }
}

final class HelpView: UIView {
    private let items: [HelpItemView]

    init() {
        items = [
            HelpItemView(number: "01", text: "拖动台面瞄准", vertical: false),
            HelpItemView(number: "02", text: "边瞄边蓄力", vertical: false),
            HelpItemView(number: "03", text: "松开击球", vertical: false),
        ]
        super.init(frame: .zero)
        backgroundColor = .clear
        for item in items {
            addSubview(item)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func height(for width: CGFloat) -> CGFloat {
        width < 430 ? 66 : 31
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let vertical = bounds.width < 430
        for item in items {
            item.vertical = vertical
        }
        if vertical {
            let rowHeight: CGFloat = 20
            for (index, item) in items.enumerated() {
                item.frame = CGRect(
                    x: 0,
                    y: CGFloat(index) * (rowHeight + 3),
                    width: bounds.width,
                    height: rowHeight
                )
            }
        } else {
            let gap: CGFloat = 14
            let itemWidth = (bounds.width - gap * 2) / 3
            for (index, item) in items.enumerated() {
                item.frame = CGRect(
                    x: CGFloat(index) * (itemWidth + gap),
                    y: 0,
                    width: itemWidth,
                    height: 30
                )
            }
        }
    }
}

// MARK: - Intro / result overlay

final class IntroOverlayView: UIView {
    private let background = OverlayBackgroundView()
    private let content = UIView()
    private let kickerLine = UIView()
    private let kickerLabel = UILabel()
    private let heroLabel = UILabel()
    private let copyLabel = UILabel()
    private let noteDot = UIView()
    private let noteLabel = UILabel()
    private let startButton = StartButton()
    private let helpView = HelpView()

    private var isResult = false
    private var heroSize: CGFloat = 96
    private var kickerText = ""

    var onStart: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isHidden = true

        kickerLine.backgroundColor = Theme.lineStrong
        kickerLabel.textColor = Theme.muted
        heroLabel.textColor = Theme.ink
        heroLabel.numberOfLines = 1
        heroLabel.lineBreakMode = .byClipping
        heroLabel.clipsToBounds = false
        copyLabel.textColor = Theme.muted
        copyLabel.numberOfLines = 0
        noteDot.layer.borderWidth = 1
        noteDot.layer.borderColor = Theme.dim.cgColor
        noteDot.layer.cornerRadius = 2.5
        noteLabel.textColor = Theme.dim

        [kickerLine, kickerLabel, heroLabel, copyLabel, noteDot, noteLabel, startButton, helpView].forEach { content.addSubview($0) }
        addSubview(background)
        addSubview(content)
        startButton.addTarget(self, action: #selector(startTapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func startTapped() {
        onStart?()
    }

    func showIntro(animated: Bool) {
        isResult = false
        setContent(
            kicker: "LOCAL TWO-PLAYER · STANDARD 8-BALL",
            hero: "黑八",
            outlineLast: true,
            copy: "一张球桌，两位球员。全色与花色，黑八定胜负。\n按住台面蓄力、松开击球；犯规后对手获得自由球。",
            note: "原生渲染 · 无需联网 · 触屏操作",
            button: "开始比赛"
        )
        show(animated: animated)
    }

    func showResult(winner: Int, reason: String) {
        isResult = true
        let group = winner == 0 ? "PLAYER 01" : "PLAYER 02"
        let copy = NSMutableAttributedString()
        copy.append(Theme.tracked(
            "\(BallPalette.playerName(winner)) 获胜。",
            font: Theme.font(12, weight: .medium),
            color: Theme.ink,
            kern: 0.66
        ))
        copy.append(NSAttributedString(string: "\n"))
        copy.append(Theme.tracked(
            reason,
            font: Theme.font(12, weight: .regular),
            color: Theme.muted,
            kern: 0.66,
            lineSpacing: 6
        ))
        setContent(
            kicker: "\(group) WINS · 8-BALL",
            hero: "胜",
            outlineLast: false,
            outlineAll: true,
            attributedCopy: copy,
            note: "本局结束 · 点击下方按钮再来一局",
            button: "再来一局"
        )
        show(animated: true)
    }

    private func setContent(
        kicker: String,
        hero: String,
        outlineLast: Bool,
        outlineAll: Bool = false,
        copy: String? = nil,
        attributedCopy: NSAttributedString? = nil,
        note: String,
        button: String
    ) {
        kickerText = kicker
        kickerLabel.attributedText = Theme.tracked(
            kicker,
            font: Theme.font(8, weight: .regular),
            color: Theme.muted,
            kern: 2.08
        )
        heroLabel.attributedText = makeHero(hero, outlineLast: outlineLast, outlineAll: outlineAll)
        if let attributedCopy = attributedCopy {
            copyLabel.attributedText = attributedCopy
        } else {
            copyLabel.attributedText = Theme.tracked(
                copy ?? "",
                font: Theme.font(12, weight: .regular),
                color: Theme.muted,
                kern: 0.66,
                lineSpacing: 6
            )
        }
        noteLabel.attributedText = Theme.tracked(
            note,
            font: Theme.font(8, weight: .regular),
            color: Theme.dim,
            kern: 1.36
        )
        startButton.title = button
        setNeedsLayout()
    }

    private func makeHero(_ text: String, outlineLast: Bool, outlineAll: Bool) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = 0.8
        let attributes: [NSAttributedString.Key: Any] = [
            .font: Theme.font(heroSize, weight: .heavy),
            .foregroundColor: Theme.ink,
            .kern: -heroSize * 0.09,
            .paragraphStyle: paragraph,
        ]
        let attributed = NSMutableAttributedString(string: text, attributes: attributes)
        guard outlineAll || outlineLast else { return attributed }
        let range = outlineAll
            ? NSRange(location: 0, length: (text as NSString).length)
            : NSRange(location: (text as NSString).length - 1, length: 1)
        attributed.addAttributes([
            .foregroundColor: UIColor.clear,
            .strokeColor: Theme.ink,
            .strokeWidth: 1.6 / heroSize * 100,
        ], range: range)
        return attributed
    }

    private func show(animated: Bool) {
        isHidden = false
        alpha = 0
        let updates = {
            self.alpha = 1
        }
        if animated {
            UIView.animate(withDuration: 0.42, delay: 0, options: [.curveEaseOut], animations: updates)
        } else {
            updates()
        }
    }

    func hide(animated: Bool = true) {
        guard !isHidden else { return }
        let updates = {
            self.alpha = 0
        }
        let completion: (Bool) -> Void = { _ in
            self.isHidden = true
            self.alpha = 1
        }
        if animated {
            UIView.animate(
                withDuration: 0.36,
                delay: 0,
                options: [.curveEaseIn],
                animations: updates,
                completion: completion
            )
        } else {
            updates()
            completion(true)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        background.frame = bounds

        let short = bounds.height < 560 && bounds.width > bounds.height
        helpView.isHidden = isResult || short
        let margin: CGFloat = short ? 30 : max(24, min(76, bounds.width * 0.06))
        let width = min(664, bounds.width - margin * 2)
        let x = (bounds.width - width) / 2

        heroSize = short
            ? min(112, max(70, bounds.height * 0.14))
            : min(188, max(96, bounds.width * 0.16))

        let copyFont = Theme.font(short ? 11 : 12, weight: .regular)
        let startHeight: CGFloat = short ? 40 : 46
        let helpHeight = helpView.height(for: width)

        kickerLabel.attributedText = Theme.tracked(
            kickerText,
            font: Theme.font(8, weight: .regular),
            color: Theme.muted,
            kern: 2.08
        )
        copyLabel.font = copyFont

        let kickerHeight: CGFloat = 11
        heroLabel.attributedText = makeHero(
            heroLabel.attributedText?.string ?? "黑八",
            outlineLast: !isResult,
            outlineAll: isResult
        )
        let heroFit = heroLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
        let heroHeight = max(ceil(heroSize * 0.86), ceil(heroFit.height))
        let copyHeight = ceil(copyLabel.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
        let noteHeight: CGFloat = 11

        var total = kickerHeight + 24 + heroHeight + 24 + copyHeight + 14 + noteHeight + 28 + startHeight
        if !helpView.isHidden {
            total += 32 + helpHeight
        }

        var y = max(24, (bounds.height - total) / 2)
        content.frame = CGRect(x: x, y: y, width: width, height: total)

        kickerLine.frame = CGRect(x: 0, y: 0, width: 42, height: 1)
        kickerLabel.frame = CGRect(x: 54, y: -1, width: max(0, width - 54), height: kickerHeight)
        y += kickerHeight + 24

        heroLabel.frame = CGRect(x: 0, y: y, width: width, height: heroHeight)
        y += heroHeight + 24

        copyLabel.font = copyFont
        copyLabel.frame = CGRect(x: 0, y: y, width: width, height: copyHeight)
        y += copyHeight + 14

        noteDot.frame = CGRect(x: 0, y: 3, width: 5, height: 5)
        noteLabel.frame = CGRect(x: 15, y: 0, width: width - 15, height: noteHeight)
        y += noteHeight + 28

        startButton.frame = CGRect(x: 0, y: y, width: min(370, width), height: startHeight)
        y += startHeight

        if !helpView.isHidden {
            y += 32
            helpView.frame = CGRect(x: 0, y: y, width: width, height: helpHeight)
            helpView.layer.sublayers?.filter { $0.name == "helpBorder" }.forEach { $0.removeFromSuperlayer() }
            let border = CAShapeLayer()
            border.name = "helpBorder"
            border.path = UIBezierPath(rect: CGRect(x: 0, y: 0, width: width, height: 1)).cgPath
            border.fillColor = Theme.line.cgColor
            helpView.layer.addSublayer(border)
        }
    }
}

private final class OverlayBackgroundView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = Theme.black
        isOpaque = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let colors = [UIColor(hex: 0x181818), UIColor(hex: 0x080808), UIColor(hex: 0x030303)]
        if let gradient = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: colors.map { $0.cgColor } as CFArray,
            locations: [0, 0.46, 1]
        ) {
            let center = CGPoint(x: rect.width * 0.76, y: rect.height * 0.14)
            ctx.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: max(rect.width, rect.height) * 0.9,
                options: []
            )
        }

        let inset = max(10, min(28, rect.width * 0.028))
        ctx.setStrokeColor(Theme.ink.withAlphaComponent(0.075).cgColor)
        ctx.setLineWidth(1)
        ctx.stroke(rect.insetBy(dx: inset, dy: inset))
    }
}

// MARK: - Modal

final class ModalButton: UIButton {
    private let primary: Bool
    private let action: () -> Void

    init(title: String, primary: Bool, action: @escaping () -> Void) {
        self.primary = primary
        self.action = action
        super.init(frame: .zero)
        setTitle(title, for: .normal)
        titleLabel?.font = Theme.font(10, weight: .regular)
        setTitleColor(primary ? Theme.black : Theme.muted, for: .normal)
        backgroundColor = primary ? Theme.ink : .clear
        layer.borderWidth = 1
        layer.borderColor = (primary ? Theme.ink : Theme.lineStrong).cgColor
        contentEdgeInsets = UIEdgeInsets(top: 0, left: 15, bottom: 0, right: 15)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func tapped() {
        action()
    }

    override var isHighlighted: Bool {
        didSet {
            if primary {
                backgroundColor = isHighlighted ? .clear : Theme.ink
                setTitleColor(isHighlighted ? Theme.ink : Theme.black, for: .normal)
                layer.borderColor = Theme.ink.cgColor
            } else {
                backgroundColor = isHighlighted ? UIColor(white: 1, alpha: 0.045) : .clear
                setTitleColor(isHighlighted ? Theme.ink : Theme.muted, for: .normal)
                layer.borderColor = (isHighlighted ? Theme.ink : Theme.lineStrong).cgColor
            }
        }
    }
}

final class ModalView: UIView {
    private let dim = UIView()
    private let panel = UIView()
    private let closeButton = UIButton(type: .system)
    private let kickerLabel = UILabel()
    private let titleLabel = UILabel()
    private let scroll = UIScrollView()
    private let bodyLabel = UILabel()
    private let actions = UIView()
    private var buttons: [ModalButton] = []

    var onClose: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
        dim.backgroundColor = Theme.scrim
        panel.backgroundColor = UIColor(hex: 0x090909)
        panel.layer.borderWidth = 1
        panel.layer.borderColor = Theme.lineStrong.cgColor

        closeButton.setTitle("×", for: .normal)
        closeButton.setTitleColor(Theme.dim, for: .normal)
        closeButton.titleLabel?.font = Theme.font(18, weight: .regular)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

        kickerLabel.textColor = Theme.dim
        titleLabel.textColor = Theme.ink
        titleLabel.numberOfLines = 1

        scroll.showsVerticalScrollIndicator = true
        scroll.alwaysBounceVertical = true
        bodyLabel.numberOfLines = 0
        bodyLabel.textColor = Theme.muted
        bodyLabel.font = Theme.font(12, weight: .regular)
        scroll.addSubview(bodyLabel)

        [kickerLabel, titleLabel, closeButton, scroll, actions].forEach { panel.addSubview($0) }
        addSubview(dim)
        addSubview(panel)

        let tap = UITapGestureRecognizer(target: self, action: #selector(dimTapped(_:)))
        dim.addGestureRecognizer(tap)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(title: String, kicker: String, body: NSAttributedString, buttons: [(String, Bool, () -> Void)]) {
        kickerLabel.attributedText = Theme.tracked(
            kicker,
            font: Theme.font(7, weight: .regular),
            color: Theme.dim,
            kern: 1.68
        )
        titleLabel.text = title
        titleLabel.font = Theme.font(19, weight: .semibold)
        bodyLabel.attributedText = body

        self.buttons.forEach { $0.removeFromSuperview() }
        self.buttons.removeAll()
        for item in buttons {
            let button = ModalButton(title: item.0, primary: item.1, action: item.2)
            actions.addSubview(button)
            self.buttons.append(button)
        }

        isHidden = false
        alpha = 0
        setNeedsLayout()
        layoutIfNeeded()
        UIView.animate(withDuration: 0.22, animations: { self.alpha = 1 })
    }

    func hide() {
        guard !isHidden else { return }
        UIView.animate(withDuration: 0.2, animations: {
            self.alpha = 0
        }, completion: { _ in
            self.isHidden = true
            self.alpha = 1
            self.onClose?()
        })
    }

    @objc private func closeTapped() {
        hide()
    }

    @objc private func dimTapped(_ recognizer: UITapGestureRecognizer) {
        let point = recognizer.location(in: panel)
        if !panel.bounds.contains(point) {
            hide()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        dim.frame = bounds

        let panelWidth: CGFloat = min(520, bounds.width - 44)
        let padding: CGFloat = bounds.width < 430 ? 22 : 34
        let contentWidth = max(0, panelWidth - padding * 2)
        let maxHeight = bounds.height * 0.84

        let bodySize = bodyLabel.sizeThatFits(CGSize(width: contentWidth, height: .greatestFiniteMagnitude))
        let headerHeight: CGFloat = 10 + 8 + 26 + 18
        let buttonHeight: CGFloat = 36
        let footerHeight: CGFloat = 24 + buttonHeight
        let desiredBodyHeight = min(bodySize.height, max(80, maxHeight - padding * 2 - headerHeight - footerHeight))
        let panelHeight = min(maxHeight, padding * 2 + headerHeight + desiredBodyHeight + footerHeight)

        panel.frame = CGRect(
            x: (bounds.width - panelWidth) / 2,
            y: max(22, (bounds.height - panelHeight) / 2),
            width: panelWidth,
            height: panelHeight
        )

        closeButton.frame = CGRect(x: panelWidth - 42, y: 12, width: 30, height: 30)
        kickerLabel.frame = CGRect(x: padding, y: padding, width: contentWidth - 26, height: 10)
        titleLabel.frame = CGRect(x: padding, y: padding + 10 + 8, width: contentWidth - 26, height: 26)

        let bodyY = padding + headerHeight
        scroll.frame = CGRect(x: padding, y: bodyY, width: contentWidth, height: desiredBodyHeight)
        bodyLabel.frame = CGRect(x: 0, y: 0, width: contentWidth, height: max(bodySize.height, desiredBodyHeight))
        scroll.contentSize = CGSize(width: contentWidth, height: bodyLabel.frame.height)

        let actionsY = panelHeight - padding - buttonHeight
        actions.frame = CGRect(x: padding, y: actionsY, width: contentWidth, height: buttonHeight)
        var x = contentWidth
        for button in buttons.reversed() {
            let width = max(92, button.sizeThatFits(CGSize(width: 220, height: buttonHeight)).width + 30)
            x -= width
            button.frame = CGRect(x: x, y: 0, width: width, height: buttonHeight)
            x -= 9
        }
    }
}

// MARK: - Toast

final class ToastView: UIView {
    private let label = UILabel()
    private var hideWorkItem: DispatchWorkItem?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isHidden = true
        alpha = 0
        transform = CGAffineTransform(translationX: 0, y: -7)
        backgroundColor = UIColor(hex: 0x040404, alpha: 0.9)
        layer.borderWidth = 1
        layer.borderColor = Theme.ink.withAlphaComponent(0.28).cgColor
        isUserInteractionEnabled = false

        label.textColor = Theme.ink
        label.font = Theme.font(10, weight: .regular)
        label.numberOfLines = 1
        label.lineBreakMode = .byTruncatingTail
        addSubview(label)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show(_ text: String, duration: TimeInterval) {
        hideWorkItem?.cancel()
        label.attributedText = Theme.tracked(
            text,
            font: Theme.font(10, weight: .regular),
            color: Theme.ink,
            kern: 1.0
        )
        invalidateIntrinsicContentSize()
        setNeedsLayout()
        isHidden = false
        UIView.animate(withDuration: 0.22, animations: {
            self.alpha = 1
            self.transform = .identity
        })

        let workItem = DispatchWorkItem { [weak self] in
            self?.hideToast()
        }
        hideWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + duration, execute: workItem)
    }

    private func hideToast() {
        UIView.animate(withDuration: 0.22, animations: {
            self.alpha = 0
            self.transform = CGAffineTransform(translationX: 0, y: -7)
        }, completion: { _ in
            self.isHidden = true
            self.transform = .identity
        })
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        label.frame = bounds.insetBy(dx: 13, dy: 7)
    }

    override var intrinsicContentSize: CGSize {
        let size = label.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: 30))
        return CGSize(width: size.width + 26, height: size.height + 14)
    }
}
