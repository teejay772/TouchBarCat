import AVFoundation

/// A purr made on the fly: no sound files.
///
/// A real purr is a train of ~25 pulses a second, a little slower and softer while
/// the cat breathes in, faster and louder while it breathes out. Here, soft low-passed
/// noise plus a quiet ~100 Hz hum are shaped into those pulses, and a ~1.7 s
/// breathing cycle goes over the top. It fades in and out so it never clicks.
final class PurrSound {
    /// How loud the purr is, 0...1.
    var volume: Float = 0.6

    private let engine = AVAudioEngine()
    private let sampleRate: Double

    // Sound state. Only the audio thread touches these, except `targetGain`,
    // which the main thread sets (a single Float; a torn read just means a tiny glitch in a fade).
    private var targetGain: Float = 0
    private var gain: Float = 0
    private var pulsePhase = 0.0
    private var breathPhase = 0.0
    private var low1: Float = 0, low2: Float = 0
    private var noiseState: UInt32 = 0x1234_5678

    init() {
        sampleRate = engine.outputNode.outputFormat(forBus: 0).sampleRate > 0
            ? engine.outputNode.outputFormat(forBus: 0).sampleRate : 44_100
        let mono = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let source = AVAudioSourceNode(format: mono) { [unowned self] _, _, frameCount, bufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(bufferList)
            for frame in 0..<Int(frameCount) {
                let sample = self.nextSample()
                for buffer in buffers {
                    buffer.mData?.assumingMemoryBound(to: Float.self)[frame] = sample
                }
            }
            return noErr
        }
        engine.attach(source)
        engine.connect(source, to: engine.mainMixerNode, format: mono)
    }

    /// Starts or stops purring (with a fade). Safe to call every frame.
    func setPurring(_ on: Bool) {
        if on {
            targetGain = 1
            if !engine.isRunning { try? engine.start() }
        } else if targetGain != 0 {
            targetGain = 0
            // Once the fade-out is over, stop the engine so the Mac's audio can idle.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self, self.targetGain == 0 else { return }
                self.engine.stop()
            }
        }
    }

    /// One audio sample. Runs on the audio thread, ~44,000 times a second.
    private func nextSample() -> Float {
        let dt = 1 / sampleRate

        // Fade toward the target volume: quick in (~0.08 s), gentler out (~0.2 s).
        let tau: Float = targetGain > gain ? 0.08 : 0.2
        gain += (targetGain - gain) * (1 - expf(-1 / (tau * Float(sampleRate))))
        if gain < 0.0001 && targetGain == 0 { return 0 }

        // Breathing: 0...0.45 in, a short pause, 0.52...1 out.
        breathPhase = (breathPhase + dt / 1.7).truncatingRemainder(dividingBy: 1)
        let b = breathPhase
        let breathing: Float
        let pulseRate: Double
        if b < 0.45 {
            breathing = 0.65 * Float(sin(.pi * b / 0.45)).squareRoot()
            pulseRate = 23
        } else if b < 0.52 {
            breathing = 0.08
            pulseRate = 25
        } else {
            breathing = Float(sin(.pi * (b - 0.52) / 0.48)).squareRoot()
            pulseRate = 27
        }

        // The rumble: short pulses ~25 times a second.
        pulsePhase = (pulsePhase + pulseRate * dt).truncatingRemainder(dividingBy: 1)
        let pulse = powf(0.5 + 0.5 * Float(sin(2 * .pi * pulsePhase)), 6)

        // Soft noise (two low-pass filters at ~400 Hz) plus a hum locked to the pulses.
        let noise = nextNoise()
        let a = Float(1 - exp(-2 * .pi * 400 / sampleRate))
        low1 += a * (noise - low1)
        low2 += a * (low1 - low2)
        let hum = Float(sin(2 * .pi * 4 * pulsePhase)) * 0.12

        let raw = (low2 * 4 + hum) * pulse * breathing * gain * volume
        return tanhf(raw * 1.5) / 1.5   // gentle limiter: never harsh, never clips
    }

    /// Fast white noise in -1...1 (xorshift; the system random generator is too slow here).
    private func nextNoise() -> Float {
        noiseState ^= noiseState << 13
        noiseState ^= noiseState >> 17
        noiseState ^= noiseState << 5
        return Float(noiseState) / Float(UInt32.max) * 2 - 1
    }

    /// `TouchBarCat --purr-check` renders 4 seconds of purr without playing it
    /// and prints its loudness, to check the levels.
    static func check() {
        let purr = PurrSound()
        purr.targetGain = 1
        let count = Int(purr.sampleRate * 4)
        var peak: Float = 0, sumSquares: Float = 0
        for _ in 0..<count {
            let s = purr.nextSample()
            peak = max(peak, abs(s))
            sumSquares += s * s
        }
        let rms = (sumSquares / Float(count)).squareRoot()
        print(String(format: "purr check: sample rate %.0f Hz, peak %.3f, rms %.3f", purr.sampleRate, peak, rms))
    }
}
