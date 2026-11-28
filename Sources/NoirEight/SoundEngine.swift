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
            let noise = Double.random(in: -1...1)
            let body = sin(2 * .pi * (168 + 40 * exp(-t * 60)) * t)
            let envelope = exp(-t * 75)
            return Float((noise * 0.35 + body * 0.65) * envelope)
        }

        buffers["strike"] = makeBuffer(duration: 0.12) { t in
            let noise = Double.random(in: -1...1)
            var low = 0.0
            low += (noise - low) * 0.12
            let body = sin(2 * .pi * (118 - 50 * min(t / 0.09, 1)) * t)
            let crack = sin(2 * .pi * 2_600 * t)
            let envelope = exp(-t * 38)
            return Float((low * 0.55 + body * 0.35 + crack * 0.10 * exp(-t * 120)) * envelope)
        }

        buffers["cushion"] = makeBuffer(duration: 0.09) { t in
            let noise = Double.random(in: -1...1)
            var low = 0.0
            low += (noise - low) * 0.08
            let body = sin(2 * .pi * (88 - 34 * min(t / 0.08, 1)) * t)
            return Float((low * 0.55 + body * 0.45) * exp(-t * 48))
        }

        buffers["pot"] = makeBuffer(duration: 0.3) { t in
            let body = sin(2 * .pi * (215 - 149 * min(t / 0.2, 1)) * t)
            let sub = sin(2 * .pi * (78 - 34 * min(t / 0.22, 1)) * t)
            let noise = Double.random(in: -1...1)
            return Float((body * 0.55 + sub * 0.3 + noise * 0.15) * exp(-t * 15))
        }

        buffers["foul"] = makeBuffer(duration: 0.38) { t in
            let first = t < 0.3 ? sin(2 * .pi * (178 - 32 * min(t / 0.13, 1)) * t) * exp(-t * 24) : 0
            let second = t > 0.11 ? sin(2 * .pi * (132 - 36 * min((t - 0.11) / 0.2, 1)) * t) * exp(-(t - 0.11) * 18) : 0
            return Float(first * 0.6 + second * 0.4)
        }

        buffers["win"] = makeBuffer(duration: 0.7) { t in
            func tone(_ frequency: Double, start: Double, decay: Double) -> Double {
                guard t >= start else { return 0 }
                let local = t - start
                return sin(2 * .pi * frequency * local) * exp(-local * decay)
            }
            let a = tone(392, start: 0, decay: 9)
            let b = tone(523.25, start: 0.14, decay: 8)
            let c = tone(659.25, start: 0.29, decay: 6)
            return Float((a + b + c) * 0.33)
        }
    }

    private func makeBuffer(duration: Double, _ sample: (Double) -> Float) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(max(1, duration * format.sampleRate))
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
