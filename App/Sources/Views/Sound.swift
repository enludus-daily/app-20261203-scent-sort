import AVFoundation

/// 効果音（端末の中で作る。録音したファイルは持たない）。
/// 調香室のガラス：瓶を持ち上げるチン、戻るチッ、注ぐとろとろ、そろったときの鈴、香水瓶に落ちるポトン、
/// 混ぜて濁るにごった音、仕上げの金のふたの和音、帰ってしまうお客の下がる音。
/// 消音スイッチに従い、ほかのアプリの音と混ぜる（.ambient）
@MainActor
final class SoundBox {
    static let shared = SoundBox()

    enum Cue: Hashable {
        case lift, tick, pour, chime, drop, mix, finish, fail
    }

    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var buffers: [Cue: AVAudioPCMBuffer] = [:]
    private var nextPlayer = 0
    private var prepared = false
    private let rate = 44_100.0
    private lazy var format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)

    /// 音量の段階：押す 0.3・注ぐ 0.5・そろう 0.6・知らせ 0.7・お祝い 0.8
    private func volume(_ cue: Cue) -> Float {
        switch cue {
        case .lift, .tick: 0.3
        case .pour, .drop, .mix: 0.5
        case .chime: 0.6
        case .fail: 0.7
        case .finish: 0.8
        }
    }

    private func prepare() -> Bool {
        if prepared { return engine.isRunning || ((try? engine.start()) != nil) }
        guard let format else { return false }
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        for _ in 0..<8 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        prepared = true
        return (try? engine.start()) != nil
    }

    func play(_ cue: Cue, on: Bool) {
        guard on, prepare(), engine.isRunning else { return }
        let buffer: AVAudioPCMBuffer
        if let b = buffers[cue] {
            buffer = b
        } else {
            guard let b = make(cue) else { return }
            buffers[cue] = b
            buffer = b
        }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.volume = volume(cue)
        player.scheduleBuffer(buffer, at: nil, options: [])
        player.play()
    }

    private struct Tone {
        var freq: Double
        var amp: Double
        var decay: Double
        var delay: Double = 0
        var glide: Double? = nil
    }

    private func make(_ cue: Cue) -> AVAudioPCMBuffer? {
        switch cue {
        case .lift:
            // ガラスが触れるチン
            return render(0.18, noise: 0, tones: [Tone(freq: 2637, amp: 0.12, decay: 22), Tone(freq: 3951, amp: 0.05, decay: 30)])
        case .tick:
            return render(0.05, noise: 0.02, noiseDecay: 200, tones: [Tone(freq: 1500, amp: 0.1, decay: 80)])
        case .pour:
            // とろとろ（下がる水音）
            return render(0.4, noise: 0.06, noiseDecay: 6, tones: [Tone(freq: 900, amp: 0.1, decay: 6, glide: 520), Tone(freq: 1400, amp: 0.05, decay: 10, delay: 0.12, glide: 700)])
        case .chime:
            // そろった鈴
            return render(0.7, noise: 0, tones: [Tone(freq: 1568, amp: 0.14, decay: 5), Tone(freq: 2349, amp: 0.1, decay: 6, delay: 0.08)])
        case .drop:
            // ポトン
            return render(0.3, noise: 0, tones: [Tone(freq: 520, amp: 0.2, decay: 14, glide: 880)])
        case .mix:
            // にごった低い音
            return render(0.45, noise: 0.08, noiseDecay: 8, tones: [Tone(freq: 220, amp: 0.14, decay: 6), Tone(freq: 233, amp: 0.12, decay: 6)])
        case .finish:
            let notes = [1047.0, 1319.0, 1568.0, 2093.0, 2637.0]
            return render(1.6, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.13, decay: 3, delay: Double(i) * 0.09) })
        case .fail:
            let notes = [659.0, 587.0, 494.0]
            return render(1.1, noise: 0, tones: notes.enumerated().map { i, f in Tone(freq: f, amp: 0.15, decay: 3, delay: Double(i) * 0.18) })
        }
    }

    private func render(_ seconds: Double, noise: Double, noiseDecay: Double = 60, tones: [Tone]) -> AVAudioPCMBuffer? {
        guard let format else { return nil }
        let frames = AVAudioFrameCount(seconds * rate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames), let data = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = frames
        var rng = SeededRandom(seed: 27)
        var phases = Array(repeating: 0.0, count: tones.count)
        for i in 0..<Int(frames) {
            let t = Double(i) / rate
            var v = 0.0
            for (k, p) in tones.enumerated() where t >= p.delay {
                let local = t - p.delay
                var f = p.freq
                if let to = p.glide {
                    let x = min(1, local / max(0.01, seconds - p.delay))
                    f = p.freq + (to - p.freq) * x
                }
                phases[k] += 2 * .pi * f / rate
                let attack = min(1, local / 0.003)
                v += sin(phases[k]) * p.amp * exp(-local * p.decay) * attack
            }
            if noise > 0 {
                v += ((Double(rng.next() >> 11) / Double(1 << 53)) * 2 - 1) * noise * exp(-t * noiseDecay)
            }
            let tail = min(1, (seconds - t) / 0.01)
            data[i] = Float(max(-1, min(1, v * tail)))
        }
        return buffer
    }
}
