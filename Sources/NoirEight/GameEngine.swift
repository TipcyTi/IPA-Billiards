import CoreGraphics
import Foundation
import QuartzCore

/// The whole game simulation: rack, shot charging, 300 Hz physics and 8-ball
/// rules. The class has no UIKit drawing code; the view reads its state and the
/// controller drives `tick(dt:now:)` from a display link.
final class GameEngine {
    var phase: GamePhase = .menu
    var gameStarted = false

    var current = 0
    var groups: [Int?] = [nil, nil]
    var balls: [Ball] = []
    var aim: CGFloat = 0
    var power: CGFloat = 0
    var isCharging = false
    var chargeSource: ChargeSource?
    var chargeStart: TimeInterval = 0
    var isBreak = true
    var shot: Shot?
    var sinkAnims: [SinkAnimation] = []
    var hand: HandState?
    var drag: DragKind?
    var paused = false
    var winner: Int?
    var accumulator: TimeInterval = 0

    var onHUDChange: (() -> Void)?
    var onToast: ((String, TimeInterval) -> Void)?
    var onResult: ((Int, String) -> Void)?
    var onSound: ((SoundEffect) -> Void)?

    var cue: Ball? { balls.first }

    private let tau = CGFloat.pi * 2

    // MARK: - Lifecycle

    func setupGame() {
        current = 0
        groups = [nil, nil]
        balls = buildBalls()
        aim = 0
        power = 0
        isCharging = false
        chargeSource = nil
        chargeStart = 0
        isBreak = true
        shot = nil
        sinkAnims = []
        hand = nil
        drag = nil
        winner = nil
        accumulator = 0
        paused = false
        phase = gameStarted ? .aim : .menu
        updateHUD()
    }

    func beginMatch() {
        gameStarted = true
        if phase == .over {
            setupGame()
        } else {
            phase = .aim
            winner = nil
        }
        updateHUD()
        onToast?("玩家一 · 开球", 1.8)
    }

    func updateHUD() {
        onHUDChange?()
    }

    // MARK: - Charging and shooting

    @discardableResult
    func startCharge(source: ChargeSource) -> Bool {
        guard phase == .aim, !paused, !isCharging, let cue = cue, cue.active else {
            return false
        }
        isCharging = true
        chargeSource = source
        chargeStart = CACurrentMediaTime()
        power = 0
        updateHUD()
        return true
    }

    func updateCharge(now: TimeInterval) {
        guard isCharging, !paused else { return }
        let elapsed = (now - chargeStart) * 1000.0
        let progress = (elapsed - GameConstants.chargeDelay * 1000.0) / (GameConstants.chargeTime * 1000.0)
        power = CGFloat(min(max(progress, 0), 1))
    }

    func cancelCharge() {
        guard isCharging else { return }
        isCharging = false
        chargeSource = nil
        chargeStart = 0
        power = 0
        updateHUD()
    }

    func releaseCharge() {
        guard isCharging else { return }
        if paused || phase != .aim {
            cancelCharge()
            return
        }

        let releasedPower = power
        isCharging = false
        chargeSource = nil
        chargeStart = 0

        if releasedPower < GameConstants.minCharge {
            power = 0
            updateHUD()
            return
        }

        power = releasedPower
        shoot(power: releasedPower)
    }

    func shoot(power inputPower: CGFloat = 0) {
        guard phase == .aim, !paused, let cue = cue, cue.active else { return }

        let shotPower = min(max(inputPower, 0), 1)
        guard shotPower >= 0.01 else { return }

        let group = groups[current]
        let onEight = (group != nil && groupRemaining(group!) == 0)
        let speed = GameConstants.minShot + shotPower * (GameConstants.maxShot - GameConstants.minShot)

        cue.vx = cos(aim) * speed
        cue.vy = sin(aim) * speed

        shot = Shot(
            player: current,
            group: group,
            open: group == nil,
            onEight: onEight,
            isBreak: isBreak
        )

        phase = .rolling
        drag = nil
        hand = nil
        isCharging = false
        chargeSource = nil
        chargeStart = 0
        power = 0
        accumulator = 0

        onSound?(.strike(shotPower))
        updateHUD()
    }

    // MARK: - Physics

    private func noteCueContact(_ otherNumber: Int) {
        guard let shot = shot, !shot.contact else { return }
        shot.contact = true
        shot.firstContact = otherNumber
    }

    private func resolvePair(_ a: Ball, _ b: Ball) {
        var dx = b.x - a.x
        var dy = b.y - a.y
        var distSq = dx * dx + dy * dy
        let minDist = GameConstants.ballRadius * 2

        if distSq >= minDist * minDist { return }
        if distSq < 0.000001 {
            dx = 0.0001
            dy = 0
            distSq = dx * dx
        }

        let dist = sqrt(distSq)
        let nx = dx / dist
        let ny = dy / dist
        let overlap = minDist - dist

        a.x -= nx * overlap * 0.5
        a.y -= ny * overlap * 0.5
        b.x += nx * overlap * 0.5
        b.y += ny * overlap * 0.5

        let relativeX = b.vx - a.vx
        let relativeY = b.vy - a.vy
        let normalSpeed = relativeX * nx + relativeY * ny

        if normalSpeed < 0 {
            let impulse = (-(1 + GameConstants.ballRestitution) * normalSpeed) / 2
            a.vx -= impulse * nx
            a.vy -= impulse * ny
            b.vx += impulse * nx
            b.vy += impulse * ny

            if a.isCue { noteCueContact(b.n) }
            if b.isCue { noteCueContact(a.n) }

            let impact = -normalSpeed
            if impact > 28 {
                onSound?(.click(min(max(impact / 1150, 0.08), 1)))
            }
        }
    }

    private func sinkBall(_ ball: Ball, pocket: Pocket) {
        guard ball.active else { return }
        ball.active = false
        ball.vx = 0
        ball.vy = 0

        if ball.isCue {
            shot?.cuePotted = true
        } else {
            shot?.potted.append(ball.n)
        }

        sinkAnims.append(SinkAnimation(
            n: ball.n,
            isCue: ball.isCue,
            fromX: ball.x,
            fromY: ball.y,
            pocket: pocket
        ))
        onSound?(.pot)
    }

    private func checkPocket(_ ball: Ball) {
        var chosen: Pocket?
        var chosenDist = CGFloat.infinity

        for pocket in GameConstants.pockets {
            let dx = ball.x - pocket.x
            let dy = ball.y - pocket.y
            let d2 = dx * dx + dy * dy
            if d2 < pocket.r * pocket.r && d2 < chosenDist {
                chosen = pocket
                chosenDist = d2
            }
        }

        if chosen == nil {
            let escaped = ball.x < -GameConstants.ballRadius * 0.3 ||
                ball.x > GameConstants.tableWidth + GameConstants.ballRadius * 0.3 ||
                ball.y < -GameConstants.ballRadius * 0.3 ||
                ball.y > GameConstants.tableHeight + GameConstants.ballRadius * 0.3

            if escaped {
                for pocket in GameConstants.pockets {
                    let dx = ball.x - pocket.x
                    let dy = ball.y - pocket.y
                    let d2 = dx * dx + dy * dy
                    if d2 < 92 * 92 && d2 < chosenDist {
                        chosen = pocket
                        chosenDist = d2
                    }
                }
            }
        }

        if let pocket = chosen {
            sinkBall(ball, pocket: pocket)
        }
    }

    private func bounceCushions(_ ball: Ball) {
        let r = GameConstants.ballRadius
        let w = GameConstants.tableWidth
        let h = GameConstants.tableHeight
        let speed = sqrt(ball.vx * ball.vx + ball.vy * ball.vy)

        var hit = false
        var strength: CGFloat = 0

        let topGap = ball.x < GameConstants.cornerMouth ||
            ball.x > w - GameConstants.cornerMouth ||
            abs(ball.x - w / 2) < GameConstants.sideMouth
        let bottomGap = topGap
        let sideGap = ball.y < GameConstants.cornerMouth || ball.y > h - GameConstants.cornerMouth

        if ball.y < r && !topGap {
            ball.y = r
            if ball.vy < 0 {
                strength = max(strength, abs(ball.vy))
                ball.vy = -ball.vy * GameConstants.cushionRestitution
                ball.vx *= 0.985
                hit = true
            }
        } else if ball.y > h - r && !bottomGap {
            ball.y = h - r
            if ball.vy > 0 {
                strength = max(strength, abs(ball.vy))
                ball.vy = -ball.vy * GameConstants.cushionRestitution
                ball.vx *= 0.985
                hit = true
            }
        }

        if ball.x < r && !sideGap {
            ball.x = r
            if ball.vx < 0 {
                strength = max(strength, abs(ball.vx))
                ball.vx = -ball.vx * GameConstants.cushionRestitution
                ball.vy *= 0.985
                hit = true
            }
        } else if ball.x > w - r && !sideGap {
            ball.x = w - r
            if ball.vx > 0 {
                strength = max(strength, abs(ball.vx))
                ball.vx = -ball.vx * GameConstants.cushionRestitution
                ball.vy *= 0.985
                hit = true
            }
        }

        if hit {
            if shot?.contact == true { shot?.rail = true }
            onSound?(.cushion(min(max((strength > 0 ? strength : speed) / 1200, 0.08), 1)))
        }
    }

    private func stepPhysics(_ dt: TimeInterval) {
        let delta = CGFloat(dt)

        for ball in balls where ball.active {
            ball.x += ball.vx * delta
            ball.y += ball.vy * delta

            let speed = sqrt(ball.vx * ball.vx + ball.vy * ball.vy)
            if speed > 0 {
                let nextSpeed = max(0, speed - GameConstants.rollFriction * delta)
                if nextSpeed < 3 {
                    ball.vx = 0
                    ball.vy = 0
                } else {
                    let scale = nextSpeed / speed
                    ball.vx *= scale
                    ball.vy *= scale
                }
            }
        }

        for i in 0..<balls.count {
            guard balls[i].active else { continue }
            for j in (i + 1)..<balls.count {
                guard balls[j].active else { continue }
                resolvePair(balls[i], balls[j])
            }
        }

        for ball in balls where ball.active {
            checkPocket(ball)
        }

        for ball in balls where ball.active {
            bounceCushions(ball)
        }
    }

    private func ballsMoving() -> Bool {
        for ball in balls where ball.active {
            if ball.vx * ball.vx + ball.vy * ball.vy > 1.5 { return true }
        }
        return false
    }

    private func updateSinkAnims(_ dt: TimeInterval) {
        guard !sinkAnims.isEmpty else { return }
        for index in sinkAnims.indices {
            sinkAnims[index].t += dt
        }
        sinkAnims.removeAll { $0.t >= $0.duration }
    }

    // MARK: - Main loop

    func tick(dt: TimeInterval, now: TimeInterval) {
        guard !paused else { return }

        updateCharge(now: now)

        if phase == .rolling {
            accumulator += dt
            var guardCount = 0
            while accumulator >= GameConstants.step && guardCount < 32 {
                stepPhysics(GameConstants.step)
                accumulator -= GameConstants.step
                guardCount += 1
                if phase != .rolling { break }
            }
            updateSinkAnims(dt)

            if phase == .rolling && !ballsMoving() && sinkAnims.isEmpty {
                resolveShot()
            }
        } else {
            updateSinkAnims(dt)
        }
    }

    // MARK: - Rules

    private func ballByNumber(_ number: Int) -> Ball? {
        balls.first { $0.n == number }
    }

    func groupRemaining(_ group: Int) -> Int {
        balls.filter { $0.active && BallPalette.group(of: $0.n) == group }.count
    }

    private func respotEight() {
        guard let eight = ballByNumber(8) else { return }
        eight.active = true
        eight.vx = 0
        eight.vy = 0

        let spot = findFreeSpot(startX: GameConstants.footX, startY: GameConstants.tableHeight / 2, exclude: 8)
        eight.x = spot.x
        eight.y = spot.y

        sinkAnims.removeAll { $0.n == 8 }
    }

    private func enterBallInHand(_ player: Int, message: String) {
        current = player
        phase = .inHand
        hand = HandState(lastValid: CGPoint(x: cue?.x ?? GameConstants.headSpot.x, y: cue?.y ?? GameConstants.headSpot.y))

        if let cue = cue, !cue.active {
            cue.active = true
            cue.vx = 0
            cue.vy = 0
            let spot = findFreeSpot(startX: GameConstants.headX, startY: GameConstants.tableHeight / 2, cue: true)
            cue.x = spot.x
            cue.y = spot.y
            hand?.lastValid = spot
        }

        aim = aimAtNearestTarget()
        drag = nil
        updateHUD()
        onToast?(message, 2.9)
    }

    private func endGame(_ winner: Int, reason: String) {
        guard phase != .over else { return }
        phase = .over
        self.winner = winner
        drag = nil
        hand = nil
        shot = nil
        updateHUD()
        onSound?(.foul)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            self?.onSound?(.win)
        }
        onResult?(winner, reason)
    }

    private func resolveShot() {
        guard phase == .rolling, let currentShot = shot else { return }

        let player = currentShot.player
        let opponent = 1 - player
        var potted = currentShot.potted.filter { $0 != 0 }
        let eightPotted = potted.contains(8)
        var reasons: [String] = []

        if !currentShot.contact {
            reasons.append("空杆")
        } else if !currentShot.isBreak {
            let first = currentShot.firstContact ?? -1
            if currentShot.open {
                if first == 8 { reasons.append("先碰黑八") }
            } else if currentShot.onEight {
                if first != 8 { reasons.append("未先碰黑八") }
            } else {
                if first == 8 {
                    reasons.append("先碰黑八")
                } else if BallPalette.group(of: first) != currentShot.group {
                    reasons.append("先碰对方球")
                }
            }
        }

        if potted.isEmpty && !currentShot.rail {
            reasons.append("未碰库")
        }
        if currentShot.cuePotted {
            reasons.append("母球落袋")
        }

        let foul = !reasons.isEmpty

        // Black eight on the break: spot it, no win or loss.
        if currentShot.isBreak && eightPotted {
            respotEight()
            potted.removeAll { $0 == 8 }
            isBreak = false

            if foul {
                enterBallInHand(opponent, message: "开球犯规 · \(reasons[0]) · 自由球")
                shot = nil
                return
            }

            if !potted.isEmpty {
                current = player
                aim = aimAtNearestTarget()
                phase = .aim
                shot = nil
                updateHUD()
                onToast?("黑八回位 · 继续击球", 2.5)
                return
            }

            current = opponent
            aim = aimAtNearestTarget()
            phase = .aim
            shot = nil
            updateHUD()
            onToast?("黑八回位 · 换手", 2.2)
            return
        }

        // Black eight decides the frame.
        if eightPotted {
            isBreak = false
            let legalWin = currentShot.onEight &&
                !foul &&
                currentShot.contact &&
                currentShot.firstContact == 8

            if legalWin {
                endGame(player, reason: "清台后合法打进黑八。")
            } else if currentShot.onEight {
                endGame(opponent, reason: "\(BallPalette.playerName(player)) 打进黑八时犯规。")
            } else {
                endGame(opponent, reason: "\(BallPalette.playerName(player)) 提前打进黑八。")
            }
            return
        }

        isBreak = false

        if foul {
            enterBallInHand(opponent, message: "犯规 · \(reasons[0]) · \(BallPalette.playerName(opponent))自由球")
            shot = nil
            return
        }

        var assignedGroup: Int?
        if !currentShot.isBreak && currentShot.open && !potted.isEmpty {
            let groupsPotted = Set(potted.map { BallPalette.group(of: $0) }.filter { $0 >= 0 })
            if groupsPotted.count == 1, let group = groupsPotted.first {
                assignedGroup = group
                groups[player] = group
                groups[opponent] = 1 - group
            }
        }

        let keepTurn: Bool
        if currentShot.isBreak || currentShot.open {
            keepTurn = !potted.isEmpty
        } else if let group = groups[player] {
            keepTurn = potted.contains { BallPalette.group(of: $0) == group }
        } else {
            keepTurn = false
        }

        if !keepTurn {
            current = opponent
        }

        aim = aimAtNearestTarget()
        phase = .aim
        shot = nil
        updateHUD()

        if let assignedGroup = assignedGroup {
            onToast?("\(BallPalette.playerName(player)) · \(BallPalette.groupName(assignedGroup)) · 继续击球", 2.5)
        } else if keepTurn {
            onToast?("进球 · 继续击球", 1.8)
        } else if !potted.isEmpty {
            onToast?("进球 · 换手 · \(BallPalette.playerName(current))击球", 2.2)
        } else {
            onToast?("换手 · \(BallPalette.playerName(current))击球", 1.8)
        }
    }

    // MARK: - Aim and placement helpers

    func aimAtNearestTarget() -> CGFloat {
        guard let cue = cue, cue.active else { return aim }

        let group = groups[current]
        let mustHitEight = group != nil && groupRemaining(group!) == 0
        var best: Ball?
        var bestDist = CGFloat.infinity

        for ball in balls where ball.active && !ball.isCue {
            if group == nil {
                if ball.n == 8 { continue }
            } else if mustHitEight {
                if ball.n != 8 { continue }
            } else if BallPalette.group(of: ball.n) != group! {
                continue
            }

            let dx = ball.x - cue.x
            let dy = ball.y - cue.y
            let distance = dx * dx + dy * dy
            if distance < bestDist {
                bestDist = distance
                best = ball
            }
        }

        if best == nil {
            best = balls.first { $0.active && !$0.isCue }
        }
        guard let target = best else { return aim }
        return atan2(target.y - cue.y, target.x - cue.x)
    }

    func setAim(from point: CGPoint) {
        guard let cue = cue else { return }
        let dx = point.x - cue.x
        let dy = point.y - cue.y
        if dx * dx + dy * dy < 16 { return }
        aim = atan2(dy, dx)
    }

    private func overlapsAnyBall(x: CGFloat, y: CGFloat, exclude: Int? = nil) -> Bool {
        let minDist = GameConstants.ballRadius * 2 + 0.8
        for ball in balls where ball.active {
            if let exclude = exclude, ball.n == exclude { continue }
            let dx = x - ball.x
            let dy = y - ball.y
            if dx * dx + dy * dy < minDist * minDist { return true }
        }
        return false
    }

    func validCuePosition(x: CGFloat, y: CGFloat) -> Bool {
        let margin = GameConstants.ballRadius + 2
        if x < margin || x > GameConstants.tableWidth - margin ||
            y < margin || y > GameConstants.tableHeight - margin {
            return false
        }
        return !overlapsAnyBall(x: x, y: y, exclude: 0)
    }

    private func validObjectPosition(x: CGFloat, y: CGFloat, exclude: Int? = nil) -> Bool {
        let margin = GameConstants.ballRadius + 2
        if x < margin || x > GameConstants.tableWidth - margin ||
            y < margin || y > GameConstants.tableHeight - margin {
            return false
        }
        return !overlapsAnyBall(x: x, y: y, exclude: exclude)
    }

    private func findFreeSpot(startX: CGFloat, startY: CGFloat, cue: Bool = false, exclude: Int? = nil) -> CGPoint {
        let step = max(7, GameConstants.ballRadius * 0.9)
        for ring in 0..<80 {
            let radius = CGFloat(ring) * step
            let samples = ring == 0 ? 1 : max(12, ring * 5)
            for index in 0..<samples {
                let angle = CGFloat(index) / CGFloat(samples) * tau
                let x = startX + cos(angle) * radius
                let y = startY + sin(angle) * radius
                let valid = cue ? validCuePosition(x: x, y: y) : validObjectPosition(x: x, y: y, exclude: exclude)
                if valid { return CGPoint(x: x, y: y) }
            }
        }
        return CGPoint(
            x: min(max(startX, GameConstants.ballRadius + 3), GameConstants.tableWidth - GameConstants.ballRadius - 3),
            y: min(max(startY, GameConstants.ballRadius + 3), GameConstants.tableHeight - GameConstants.ballRadius - 3)
        )
    }

    @discardableResult
    func moveCue(to point: CGPoint) -> Bool {
        guard let cue = cue else { return false }
        let margin = GameConstants.ballRadius + 2
        let nx = min(max(point.x, margin), GameConstants.tableWidth - margin)
        let ny = min(max(point.y, margin), GameConstants.tableHeight - margin)
        cue.x = nx
        cue.y = ny
        cue.vx = 0
        cue.vy = 0
        return validCuePosition(x: nx, y: ny)
    }

    func beginHandDrag() {
        drag = .hand
        if hand == nil {
            hand = HandState(lastValid: CGPoint(x: cue?.x ?? GameConstants.headSpot.x, y: cue?.y ?? GameConstants.headSpot.y))
        }
    }

    @discardableResult
    func updateHandDrag(to point: CGPoint) -> Bool {
        let valid = moveCue(to: point)
        hand?.invalid = !valid
        if valid, let cue = cue {
            hand?.lastValid = CGPoint(x: cue.x, y: cue.y)
        }
        return valid
    }

    func finishHandDrag() {
        guard drag == .hand else { return }
        if let cue = cue, validCuePosition(x: cue.x, y: cue.y) {
            phase = .aim
            hand = nil
            aim = aimAtNearestTarget()
            updateHUD()
            onToast?("白球已放置", 1.2)
        } else {
            let spot = hand?.lastValid ?? findFreeSpot(
                startX: GameConstants.headX,
                startY: GameConstants.tableHeight / 2,
                cue: true
            )
            cue?.x = spot.x
            cue?.y = spot.y
            cue?.vx = 0
            cue?.vy = 0
            hand?.invalid = false
            onToast?("请将白球放在台面空位", 1.5)
        }
        drag = nil
    }

    func cancelHandDrag() {
        guard drag == .hand else { return }
        if let spot = hand?.lastValid {
            cue?.x = spot.x
            cue?.y = spot.y
            cue?.vx = 0
            cue?.vy = 0
            hand?.invalid = false
        }
        drag = nil
    }

    // MARK: - Rack

    private func buildBalls() -> [Ball] {
        var balls: [Ball] = [Ball(n: 0, x: GameConstants.headSpot.x, y: GameConstants.headSpot.y)]
        let spacing = GameConstants.ballRadius * 2 + 0.35
        let rowGap = spacing * sqrt(3) / 2

        var slots: [(row: Int, col: Int)] = []
        for row in 0..<5 {
            for col in 0...row {
                slots.append((row, col))
            }
        }

        func slotIndex(_ row: Int, _ col: Int) -> Int {
            row * (row + 1) / 2 + col
        }

        var numbers = [Int?](repeating: nil, count: 15)
        var solids = Array(1...7).shuffled()
        var stripes = Array(9...15).shuffled()

        numbers[slotIndex(2, 1)] = 8
        numbers[slotIndex(4, 0)] = solids.removeLast()
        numbers[slotIndex(4, 4)] = stripes.removeLast()

        var rest = (solids + stripes).shuffled()
        for index in 0..<numbers.count where numbers[index] == nil {
            numbers[index] = rest.removeLast()
        }

        for (index, slot) in slots.enumerated() {
            let x = GameConstants.footX + CGFloat(slot.row) * rowGap
            let y = GameConstants.tableHeight / 2 + (CGFloat(slot.col) - CGFloat(slot.row) / 2) * spacing
            balls.append(Ball(n: numbers[index]!, x: x, y: y))
        }

        return balls
    }
}
