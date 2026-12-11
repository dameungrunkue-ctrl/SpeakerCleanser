import Foundation

/// Pure, allocation-free DSP synthesizer for speaker cleaning tones, sweeps, and pulsed envelopes.
struct ToneSynthesizer: Sendable {
    private(set) var phase: Double = 0.0
    private(set) var secondHarmonicPhase: Double = 0.0
    private(set) var pulsePhase: Double = 0.0
    private(set) var sweepElapsed: Double = 0.0
    private(set) var masterEnvelope: Double = 0.0
    private(set) var currentFrequency: Double = 165.0

    mutating func reset() {
        phase = 0.0
        secondHarmonicPhase = 0.0
        pulsePhase = 0.0
        sweepElapsed = 0.0
        masterEnvelope = 0.0
    }

    /// Computes instantaneous frequency in Hz for the given synthesis configuration.
    func instantaneousFrequency(for config: SynthesisConfig, sweepTime: Double) -> Double {
        let minFreq = max(20.0, min(config.baseFrequency, 20_000.0))
        guard config.waveform == .sweep else {
            return minFreq
        }
        let maxFreq = max(minFreq, min(config.sweepEndFrequency, 20_000.0))
        let period = max(0.25, config.sweepPeriodSeconds)
        // Triangle LFO over [0, 1] so frequency sweeps smoothly up and back down without jumps.
        let cyclePos = (sweepTime / period).truncatingRemainder(dividingBy: 1.0)
        let triangleProgress = cyclePos < 0.5 ? (cyclePos * 2.0) : (2.0 - cyclePos * 2.0)
        let ratio = maxFreq / minFreq
        return minFreq * pow(ratio, triangleProgress)
    }

    /// Evaluates a single waveform sample in [-1.0, 1.0] at normalized phase in [0, 1).
    static func waveformSample(
        type: WaveformType,
        phase: Double,
        secondHarmonicPhase: Double,
        harmonicBlend: Double
    ) -> Double {
        let twoPi = Double.pi * 2.0
        let fundamental: Double
        switch type {
        case .sine, .sweep:
            fundamental = sin(phase * twoPi)
        case .triangle:
            fundamental = 1.0 - 4.0 * abs(phase - 0.5)
        case .softSquare:
            // Tanh-softened square wave delivers punchy acoustic transients without harsh DC clipping.
            fundamental = tanh(3.2 * sin(phase * twoPi))
        }

        guard harmonicBlend > 0.001 else {
            return max(-1.0, min(1.0, fundamental))
        }
        let harmonic = sin(secondHarmonicPhase * twoPi)
        let mixed = fundamental * (1.0 - harmonicBlend * 0.35) + harmonic * (harmonicBlend * 0.35)
        return max(-1.0, min(1.0, mixed))
    }

    /// Smooth pulse envelope in [0.0, 1.0] with soft edges to avoid speaker-damaging clicks.
    static func pulseEnvelope(pulsePhase: Double, pulseRateHz: Double, dutyCycle: Double) -> Double {
        guard pulseRateHz > 0.05 else {
            return 1.0
        }
        let clampedDuty = max(0.15, min(dutyCycle, 0.98))
        let edgeWidth = min(0.08, clampedDuty * 0.25)

        if pulsePhase < edgeWidth {
            let t = pulsePhase / edgeWidth
            return 0.5 - 0.5 * cos(t * Double.pi)
        } else if pulsePhase < clampedDuty - edgeWidth {
            return 1.0
        } else if pulsePhase < clampedDuty {
            let t = (clampedDuty - pulsePhase) / edgeWidth
            return 0.5 - 0.5 * cos(t * Double.pi)
        } else {
            return 0.0
        }
    }

    /// Advances synthesis state by one sample and returns mono output in [-1.0, 1.0].
    mutating func nextSample(
        config: SynthesisConfig,
        sampleRate: Double,
        isActive: Bool
    ) -> Float {
        let dt = 1.0 / max(8_000.0, sampleRate)
        // ~30ms click-free fade in/out ramp
        let rampStep = dt / 0.030
        if isActive {
            masterEnvelope = min(1.0, masterEnvelope + rampStep)
        } else {
            masterEnvelope = max(0.0, masterEnvelope - rampStep)
        }

        if masterEnvelope <= 0.0001 && !isActive {
            return 0.0
        }

        sweepElapsed += dt
        let freq = instantaneousFrequency(for: config, sweepTime: sweepElapsed)
        currentFrequency = freq

        phase += freq * dt
        if phase >= 1.0 { phase -= floor(phase) }

        secondHarmonicPhase += (freq * 2.0) * dt
        if secondHarmonicPhase >= 1.0 { secondHarmonicPhase -= floor(secondHarmonicPhase) }

        if config.pulseRateHz > 0.05 {
            pulsePhase += config.pulseRateHz * dt
            if pulsePhase >= 1.0 { pulsePhase -= floor(pulsePhase) }
        } else {
            pulsePhase = 0.0
        }

        let raw = Self.waveformSample(
            type: config.waveform,
            phase: phase,
            secondHarmonicPhase: secondHarmonicPhase,
            harmonicBlend: config.harmonicBlend
        )
        let pulse = Self.pulseEnvelope(
            pulsePhase: pulsePhase,
            pulseRateHz: config.pulseRateHz,
            dutyCycle: config.pulseDutyCycle
        )
        let amp = max(0.0, min(1.0, config.amplitude))
        return Float(raw * pulse * masterEnvelope * amp)
    }
}
