import AVFoundation
import UIKit

/// Every cue is synthesised at runtime into a PCM buffer, so the bundle carries
/// no audio files. A small pool of player nodes lets impacts overlap.
final class SoundEngine {
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [String: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var started = false
    private let format: AVAudioFormat
    private let lightHaptic = UIImpactFeedbackGenerator(style: .light)

    var enabled: Bool {
        didSet {
            UserDefaults.standard.set(enabled, forKey: "noir8.sound")
            if enabled { resume() }
        }
    }

    init() {
        format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
        enabled = UserDefaults.standard.object(forKey: "noir8.sound") as? Bool ?? true
        setup()
    }

    deinit {
        engine.stop()
    }

    // MARK: - Public

    func resume() {
        guard enabled else { return }
        if !engine.isRunning {
            try? engine.start()
        }
        started = engine.isRunning
    }

    func play(_ effect: SoundEffect) {
        switch effect {
        case .click(let intensity):
            play("click", volume: 0.35 + Float(min(max(intensity, 0.08), 1)) * 0.65)
        case .strike(let power):
            play("strike", volume: 0.4 + Float(min(max(power, 0.05), 1)) * 0.6)
            lightHaptic.impactOccurred()
        case .cushion(let intensity):
            play("cushion", volume: 0.3 + Float(min(max(intensity, 0.08), 1)) * 0.55)
        case .pot:
            play("pot", volume: 0.9)
            lightHaptic.impactOccurred()
        case .foul:
            play("foul", volume: 0.8)
        case .win:
            play("win", volume: 0.85)
        }
    }

    // MARK: - Setup

    private func setup() {
        for _ in 0..<12 {
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
            players.append(player)
        }

        buildBuffers()
        engine.mainMixerNode.outputVolume = 0.23

        do {
            try engine.start()
            started = true
        } catch {
            started = false
        }
    }

    private func buildBuffers() {
        buffers["click"] = makeBuffer(duration: 0.075) { t in
            let noise: Double = Double.random(in: -1...1)
            let frequency: Double = 168 + 40 * exp(-t * 60)
            let body: Double = sin(2 * Double.pi * frequency * t)
            let envelope: Double = exp(-t * 75)
            let mixed: Double = noise * 0.35 + body * 0.65
            return Float(mixed * envelope)
        }

        var strikeLow: Double = 0
        buffers["strike"] = makeBuffer(duration: 0.12) { t in
            let noise: Double = Double.random(in: -1...1)
            strikeLow += (noise - strikeLow) * 0.12
            let bodyFrequency: Double = 118 - 50 * min(t / 0.09, 1)
            let body: Double = sin(2 * Double.pi * bodyFrequency * t)
            let crack: Double = sin(2 * Double.pi * 2_600 * t)
            let crackEnvelope: Double = exp(-t * 120)
            let envelope: Double = exp(-t * 38)
            let mixed: Double = strikeLow * 0.55 + body * 0.35 + crack * 0.10 * crackEnvelope
            return Float(mixed * envelope)
        }

        var cushionLow: Double = 0
        buffers["cushion"] = makeBuffer(duration: 0.09) { t in
            let noise: Double = Double.random(in: -1...1)
            cushionLow += (noise - cushionLow) * 0.08
            let bodyFrequency: Double = 88 - 34 * min(t / 0.08, 1)
            let body: Double = sin(2 * Double.pi * bodyFrequency * t)
            let envelope: Double = exp(-t * 48)
            let mixed: Double = cushionLow * 0.55 + body * 0.45
            return Float(mixed * envelope)
        }

        buffers["pot"] = makeBuffer(duration: 0.3) { t in
            let bodyFrequency: Double = 215 - 149 * min(t / 0.2, 1)
            let body: Double = sin(2 * Double.pi * bodyFrequency * t)
            let subFrequency: Double = 78 - 34 * min(t / 0.22, 1)
            let sub: Double = sin(2 * Double.pi * subFrequency * t)
            let noise: Double = Double.random(in: -1...1)
            let envelope: Double = exp(-t * 15)
            let mixed: Double = body * 0.55 + sub * 0.3 + noise * 0.15
            return Float(mixed * envelope)
        }

        buffers["foul"] = makeBuffer(duration: 0.38) { t in
            var first: Double = 0
            if t < 0.3 {
                let frequency: Double = 178 - 32 * min(t / 0.13, 1)
                first = sin(2 * Double.pi * frequency * t) * exp(-t * 24)
            }

            var second: Double = 0
            if t > 0.11 {
                let local: Double = t - 0.11
                let frequency: Double = 132 - 36 * min(local / 0.2, 1)
                second = sin(2 * Double.pi * frequency * t) * exp(-local * 18)
            }

            return Float(first * 0.6 + second * 0.4)
        }

        buffers["win"] = makeBuffer(duration: 0.7) { t in
            func tone(_ frequency: Double, start: Double, decay: Double) -> Double {
                guard t >= start else { return 0 }
                let local: Double = t - start
                return sin(2 * Double.pi * frequency * local) * exp(-local * decay)
            }
            let a: Double = tone(392, start: 0, decay: 9)
            let b: Double = tone(523.25, start: 0.14, decay: 8)
            let c: Double = tone(659.25, start: 0.29, decay: 6)
            return Float((a + b + c) * 0.33)
        }
    }

    private func makeBuffer(duration: Double, _ sample: (Double) -> Float) -> AVAudioPCMBuffer? {
        let frameCount = max(1, Int(duration * format.sampleRate))
        let frames = AVAudioFrameCount(frameCount)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames),
              let channel = buffer.floatChannelData?[0] else {
            return nil
        }
        buffer.frameLength = frames

        for index in 0..<Int(frames) {
            let value = sample(Double(index) / format.sampleRate)
            channel[index] = min(max(value, -1), 1)
        }
        return buffer
    }

    private func play(_ name: String, volume: Float) {
        guard enabled, started, let buffer = buffers[name], !players.isEmpty else { return }
        if !engine.isRunning {
            try? engine.start()
            started = engine.isRunning
            guard started else { return }
        }

        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.volume = volume
        player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
        if !player.isPlaying {
            player.play()
        }
    }
}
