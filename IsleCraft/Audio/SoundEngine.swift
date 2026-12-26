import AVFoundation
import Foundation

/// Procedural wooden-tabletop sound synthesizer (zero external audio files needed).
@MainActor
public final class SoundEngine {
    public static let shared = SoundEngine()

    private var engine: AVAudioEngine?
    private var player: AVAudioPlayerNode?
    private let sampleRate: Double = 44_100
    private var format: AVAudioFormat?
    private var buffers: [IsleSoundEffect: AVAudioPCMBuffer] = [:]
    private var isPrepared = false

    private init() {}

    private func prepareIfNeeded() {
        guard !isPrepared else { return }
        isPrepared = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            // Optional in simulators
        }

        let audioEngine = AVAudioEngine()
        let playerNode = AVAudioPlayerNode()
        guard let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) else { return }

        audioEngine.attach(playerNode)
        audioEngine.connect(playerNode, to: audioEngine.mainMixerNode, format: fmt)
        audioEngine.mainMixerNode.outputVolume = 0.72

        self.engine = audioEngine
        self.player = playerNode
        self.format = fmt

        buffers[.woodTap] = synthesizeWoodKnock(freq: 225, duration: 0.08, clickGain: 0.32)
        buffers[.woodBuild] = synthesizeDoubleWoodTap()
        buffers[.cityUpgrade] = synthesizeCitadelChord()
        buffers[.diceRoll] = synthesizeWoodenDiceRattle()
        buffers[.cardFlick] = synthesizeCardRustle()
        buffers[.harborChime] = synthesizeHarborBell()
        buffers[.robberHorn] = synthesizeBanditHorn()
        buffers[.victory] = synthesizeVictoryFanfare()
        buffers[.softError] = synthesizeSoftThud()

        try? audioEngine.start()
    }

    public func play(_ effect: IsleSoundEffect, enabled: Bool) {
        guard enabled else { return }
        prepareIfNeeded()
        guard let audioEngine = engine, let playerNode = player, let buffer = buffers[effect] else { return }

        if !audioEngine.isRunning {
            try? audioEngine.start()
        }
        playerNode.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !playerNode.isPlaying {
            playerNode.play()
        }
    }

    private func makeBuffer(duration: Double) -> AVAudioPCMBuffer? {
        guard let fmt = format else { return nil }
        let frames = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: frames) else { return nil }
        buf.frameLength = frames
        return buf
    }

    private func synthesizeWoodKnock(freq: Double, duration: Double, clickGain: Double) -> AVAudioPCMBuffer? {
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        var seed: UInt64 = 1234567
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let env = exp(-t * 56.0)
            let body = sin(2.0 * .pi * freq * t) * 0.6 + sin(2.0 * .pi * (freq * 2.1) * t) * 0.25
            seed = seed &* 6364136223846793005 &+ 1
            let noise = (Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)) * exp(-t * 180.0) * clickGain
            ch[i] = Float((body * env + noise) * 0.52)
        }
        return buf
    }

    private func synthesizeDoubleWoodTap() -> AVAudioPCMBuffer? {
        let duration = 0.16
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var sample = sin(2.0 * .pi * 205.0 * t) * exp(-t * 52.0) * 0.55
            if t > 0.055 {
                let t2 = t - 0.055
                sample += sin(2.0 * .pi * 285.0 * t2) * exp(-t2 * 58.0) * 0.50
            }
            ch[i] = Float(sample * 0.56)
        }
        return buf
    }

    private func synthesizeWoodenDiceRattle() -> AVAudioPCMBuffer? {
        let duration = 0.28
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        let taps: [(Double, Double, Double)] = [
            (0.00, 320, 0.75), (0.045, 410, 0.85), (0.095, 290, 0.70), (0.145, 370, 0.90), (0.20, 260, 0.65)
        ]
        var seed: UInt64 = 88776655
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var sum = 0.0
            for (start, freq, gain) in taps where t >= start {
                let dt = t - start
                let env = exp(-dt * 95.0)
                seed = seed &* 6364136223846793005 &+ 1
                let click = (Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)) * exp(-dt * 240.0) * 0.35
                sum += (sin(2.0 * .pi * freq * dt) * 0.55 + click) * env * gain
            }
            ch[i] = Float(sum * 0.38)
        }
        return buf
    }

    private func synthesizeCardRustle() -> AVAudioPCMBuffer? {
        let duration = 0.11
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        var seed: UInt64 = 44556677
        var prev = 0.0
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let env = min(1.0, t / 0.012) * exp(-t * 36.0)
            seed = seed &* 6364136223846793005 &+ 1
            let raw = Double(Int64(bitPattern: seed) >> 33) / Double(Int32.max)
            let highpassed = raw - prev * 0.78
            prev = raw
            ch[i] = Float(highpassed * env * 0.28)
        }
        return buf
    }

    private func synthesizeHarborBell() -> AVAudioPCMBuffer? {
        let duration = 0.38
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let env = min(1.0, t / 0.008) * exp(-t * 8.5)
            let tone = sin(2.0 * .pi * 587.33 * t) * 0.55 + sin(2.0 * .pi * 880.0 * t) * 0.28 + sin(2.0 * .pi * 1174.66 * t) * 0.12
            ch[i] = Float(tone * env * 0.34)
        }
        return buf
    }

    private func synthesizeCitadelChord() -> AVAudioPCMBuffer? {
        let duration = 0.42
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let notes: [(Double, Double)] = [(392.0, 0.0), (523.25, 0.07), (659.25, 0.14)]
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var sum = 0.0
            for (freq, start) in notes where t >= start {
                let dt = t - start
                let env = min(1.0, dt / 0.01) * exp(-dt * 11.0)
                sum += sin(2.0 * .pi * freq * dt) * env
            }
            ch[i] = Float(sum * 0.28)
        }
        return buf
    }

    private func synthesizeBanditHorn() -> AVAudioPCMBuffer? {
        let duration = 0.36
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let env = min(1.0, t / 0.025) * exp(-t * 7.5)
            let freq = 196.0 - 18.0 * t
            let tone = sin(2.0 * .pi * freq * t) * 0.6 + sin(2.0 * .pi * freq * 1.5 * t) * 0.25
            ch[i] = Float(tone * env * 0.38)
        }
        return buf
    }

    private func synthesizeVictoryFanfare() -> AVAudioPCMBuffer? {
        let duration = 0.72
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let notes: [(Double, Double)] = [(523.25, 0.0), (659.25, 0.10), (783.99, 0.20), (1046.50, 0.32)]
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            var sum = 0.0
            for (freq, start) in notes where t >= start {
                let dt = t - start
                let env = min(1.0, dt / 0.012) * exp(-dt * 7.2)
                sum += (sin(2.0 * .pi * freq * dt) * 0.72 + sin(2.0 * .pi * freq * 2.0 * dt) * 0.14) * env
            }
            ch[i] = Float(sum * 0.28)
        }
        return buf
    }

    private func synthesizeSoftThud() -> AVAudioPCMBuffer? {
        let duration = 0.16
        guard let buf = makeBuffer(duration: duration), let ch = buf.floatChannelData?[0] else { return nil }
        let count = Int(buf.frameLength)
        for i in 0..<count {
            let t = Double(i) / sampleRate
            let env = min(1.0, t / 0.01) * exp(-t * 22.0)
            let freq = 170.0 - 40.0 * t
            ch[i] = Float(sin(2.0 * .pi * freq * t) * env * 0.38)
        }
        return buf
    }
}
