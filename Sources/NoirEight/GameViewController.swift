import QuartzCore
import UIKit

final class GameViewController: UIViewController {
    private let engine: GameEngine
    private let sound = SoundEngine()
    private let gameView: GameView
    private let stageView: StageView
    private let topBar = TopBarView()
    private let dock = DockView()
    private let toast = ToastView()
    private let intro = IntroOverlayView()
    private let modal = ModalView()

    private var stack: UIStackView!
    private var topBarHeight: NSLayoutConstraint!
    private var dockHeight: NSLayoutConstraint!
    private var toastTop: NSLayoutConstraint!
    private var displayLink: CADisplayLink?
    private var lastTimestamp: CFTimeInterval = 0
    private var hasPresentedIntro = false
    private var resultWorkItem: DispatchWorkItem?

    init() {
        let engine = GameEngine()
        let gameView = GameView(engine: engine)
        self.engine = engine
        self.gameView = gameView
        self.stageView = StageView(gameView: gameView)
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        displayLink?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .allButUpsideDown }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Theme.black
        view.isOpaque = true

        wireEngine()
        buildInterface()
        configureCallbacks()

        engine.setupGame()
        refreshHUD()

        displayLink = makeDisplayLink()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(willEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startDisplayLink()
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-smoke") {
            hasPresentedIntro = true
            engine.gameStarted = true
            engine.setupGame()
            intro.isHidden = true
            refreshHUD()
            return
        }
        #endif
        guard !hasPresentedIntro else { return }
        hasPresentedIntro = true
        intro.showIntro(animated: true)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        displayLink?.invalidate()
        displayLink = nil
    }

    // MARK: - Wiring

    private func wireEngine() {
        engine.onHUDChange = { [weak self] in
            self?.refreshHUD()
        }
        engine.onToast = { [weak self] text, duration in
            self?.toast.show(text, duration: duration)
        }
        engine.onResult = { [weak self] winner, reason in
            self?.scheduleResult(winner: winner, reason: reason)
        }
        engine.onSound = { [weak self] effect in
            self?.sound.play(effect)
        }
        gameView.onInteraction = { [weak self] in
            self?.sound.resume()
        }
    }

    private func configureCallbacks() {
        topBar.tools.soundButton.addTarget(self, action: #selector(toggleSound), for: .touchUpInside)
        topBar.tools.rulesButton.addTarget(self, action: #selector(showRules), for: .touchUpInside)
        topBar.tools.resetButton.addTarget(self, action: #selector(showReset), for: .touchUpInside)
        intro.onStart = { [weak self] in
            self?.startMatch()
        }
        modal.onClose = { [weak self] in
            guard let self = self else { return }
            self.engine.paused = false
            self.engine.cancelCharge()
            self.refreshHUD()
        }
    }

    private func buildInterface() {
        stack = UIStackView(arrangedSubviews: [topBar, stageView, dock])
        stack.axis = .vertical
        stack.alignment = .fill
        stack.distribution = .fill
        stack.spacing = 7
        stack.isLayoutMarginsRelativeArrangement = true
        stack.translatesAutoresizingMaskIntoConstraints = false

        stageView.setContentHuggingPriority(.defaultLow, for: .vertical)
        stageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        topBar.setContentHuggingPriority(.required, for: .vertical)
        dock.setContentHuggingPriority(.required, for: .vertical)

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])

        topBarHeight = topBar.heightAnchor.constraint(equalToConstant: 58)
        dockHeight = dock.heightAnchor.constraint(equalToConstant: 44)
        NSLayoutConstraint.activate([topBarHeight, dockHeight])

        toast.translatesAutoresizingMaskIntoConstraints = false
        stageView.addSubview(toast)
        toastTop = toast.topAnchor.constraint(equalTo: stageView.topAnchor, constant: 9)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: stageView.centerXAnchor),
            toastTop,
            toast.widthAnchor.constraint(lessThanOrEqualTo: stageView.widthAnchor, constant: -32),
        ])

        intro.translatesAutoresizingMaskIntoConstraints = false
        modal.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(intro)
        view.addSubview(modal)
        NSLayoutConstraint.activate([
            intro.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            intro.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            intro.topAnchor.constraint(equalTo: view.topAnchor),
            intro.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            modal.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            modal.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            modal.topAnchor.constraint(equalTo: view.topAnchor),
            modal.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        view.setNeedsLayout()
    }

    private func makeDisplayLink() -> CADisplayLink {
        let link = CADisplayLink(target: self, selector: #selector(tick))
        link.preferredFramesPerSecond = 60
        return link
    }

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        displayLink = makeDisplayLink()
        displayLink?.add(to: .main, forMode: .common)
    }

    // MARK: - Layout

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        let short = view.bounds.height < 560 && view.bounds.width > view.bounds.height
        let compact = view.bounds.width < 720

        topBar.compact = compact
        topBar.short = short
        topBarHeight.constant = short ? 46 : (compact ? 98 : 58)
        dockHeight.constant = short ? 36 : 44
        stack.spacing = short ? 3 : (compact ? 7 : 12)
        stack.layoutMargins = UIEdgeInsets(
            top: short ? 6 : (compact ? 9 : 12),
            left: compact ? 10 : 24,
            bottom: short ? 6 : (compact ? 9 : 12),
            right: compact ? 10 : 24
        )
        toastTop.constant = short ? 6 : 9

        topBar.setNeedsLayout()
        dock.setNeedsLayout()
        intro.setNeedsLayout()
        modal.setNeedsLayout()
    }

    // MARK: - Game flow

    private func refreshHUD() {
        topBar.update(engine: engine, soundEnabled: sound.enabled)
        dock.update(engine: engine)
        gameView.setNeedsDisplay()
    }

    private func startMatch() {
        sound.resume()
        engine.beginMatch()
        intro.hide()
    }

    private func scheduleResult(winner: Int, reason: String) {
        resultWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.intro.showResult(winner: winner, reason: reason)
        }
        resultWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.62, execute: item)
    }

    @objc private func toggleSound() {
        sound.enabled.toggle()
        sound.resume()
        refreshHUD()
    }

    @objc private func showRules() {
        engine.cancelCharge()
        engine.paused = true
        modal.show(
            title: "八球规则",
            kicker: "STANDARD 8-BALL · SIMPLIFIED",
            body: rulesBody(),
            buttons: [("知道了", true, { [weak self] in self?.modal.hide() })]
        )
    }

    @objc private func showReset() {
        guard engine.phase != .menu, engine.phase != .over else { return }
        engine.cancelCharge()
        engine.paused = true
        modal.show(
            title: "重新开局",
            kicker: "NEW RACK",
            body: Theme.tracked(
                "当前球局与球组将被清空，重新摆球。",
                font: Theme.font(12, weight: .regular),
                color: Theme.muted,
                kern: 0.36,
                lineSpacing: 6
            ),
            buttons: [
                ("取消", false, { [weak self] in self?.modal.hide() }),
                ("重新开始", true, { [weak self] in self?.confirmReset() }),
            ]
        )
    }

    private func confirmReset() {
        modal.hide()
        engine.gameStarted = true
        engine.setupGame()
        toast.show("新的一局 · 玩家一 开球", duration: 1.9)
    }

    private func rulesBody() -> NSAttributedString {
        let text = """
        目标　清空己方球组后，合法打进黑八。

        1. 开球后，第一颗合法入袋的球组归击球者：1–7 全色，9–15 花色。开球入袋不定球组。
        2. 开球后，白球必须先碰到己方球组；碰球后需有球入袋或任意球碰库，否则犯规。
        3. 合法打进己方球可以继续击球；未进己方球则换手。
        4. 犯规后对手获得自由球，可将白球放在台面任意空位。
        5. 提前打进黑八、打黑八时犯规，均判负；合法打进黑八即获胜。
        6. 开球时黑八入袋会重新摆回，不判胜负；本作无需指袋。

        操作　拖动/按住台面：瞄准与蓄力同时进行，松开击球；轻点只调整方向。
        """
        return Theme.tracked(
            text,
            font: Theme.font(12, weight: .regular),
            color: Theme.muted,
            kern: 0.36,
            lineSpacing: 6
        )
    }

    // MARK: - Loop

    @objc private func tick() {
        let now = CACurrentMediaTime()
        if lastTimestamp == 0 {
            lastTimestamp = now
        }
        var dt = now - lastTimestamp
        lastTimestamp = now
        if dt < 0 { dt = 0 }
        if dt > 0.05 { dt = 0.05 }

        engine.tick(dt: dt, now: now)
        gameView.now = now
        gameView.setNeedsDisplay()
    }

    @objc private func didEnterBackground() {
        engine.cancelCharge()
        lastTimestamp = 0
    }

    @objc private func willEnterForeground() {
        lastTimestamp = 0
        sound.resume()
    }
}

final class StageView: UIView {
    let gameView: GameView

    init(gameView: GameView) {
        self.gameView = gameView
        super.init(frame: .zero)
        backgroundColor = .clear
        addSubview(gameView)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }
        let ratio = GameConstants.surfaceWidth / GameConstants.surfaceHeight
        var width = min(bounds.width, bounds.height * ratio)
        var height = width / ratio
        if height > bounds.height {
            height = bounds.height
            width = height * ratio
        }
        gameView.frame = CGRect(
            x: (bounds.width - width) / 2,
            y: (bounds.height - height) / 2,
            width: width,
            height: height
        )
    }
}
