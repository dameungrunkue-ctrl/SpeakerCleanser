import XCTest
@testable import SpeakerCleanse

final class ToneSynthesizerTests: XCTestCase {
    func testWaveformSamplesStayWithinNormalizedBounds() {
        for type in WaveformType.allCases {
            for step in 0..<200 {
                let phase = Double(step) / 200.0
                let secondHarmonic = (phase * 2.0).truncatingRemainder(dividingBy: 1.0)
                let sample = ToneSynthesizer.waveformSample(
                    type: type,
                    phase: phase,
                    secondHarmonicPhase: secondHarmonic,
                    harmonicBlend: 0.25
                )
                XCTAssertGreaterThanOrEqual(sample, -1.0, "Sample below -1 for \(type)")
                XCTAssertLessThanOrEqual(sample, 1.0, "Sample above 1 for \(type)")
            }
        }
    }

    func testSynthesizerRampsUpAndFadesOutWithoutOverflow() {
        var synth = ToneSynthesizer()
        let config = CleaningPreset.waterEject.synthesisConfig
        let sampleRate = 48_000.0

        var maxAbs: Float = 0.0
        for _ in 0..<4_800 {
            let sample = synth.nextSample(config: config, sampleRate: sampleRate, isActive: true)
            maxAbs = max(maxAbs, abs(sample))
        }
        XCTAssertGreaterThan(maxAbs, 0.5)
        XCTAssertLessThanOrEqual(maxAbs, 1.0)
        XCTAssertEqual(synth.masterEnvelope, 1.0, accuracy: 0.001)

        // Deactivate and ensure fade-out completes smoothly to silence.
        var finalSample: Float = 1.0
        for _ in 0..<2_400 {
            finalSample = synth.nextSample(config: config, sampleRate: sampleRate, isActive: false)
        }
        XCTAssertEqual(finalSample, 0.0, accuracy: 0.0001)
    }

    func testLogarithmicFrequencySweepStaysInRange() {
        let synth = ToneSynthesizer()
        let config = CleaningPreset.dustClear.synthesisConfig

        for step in 0...100 {
            let t = Double(step) * 0.1
            let freq = synth.instantaneousFrequency(for: config, sweepTime: t)
            XCTAssertGreaterThanOrEqual(freq, config.baseFrequency - 0.01)
            XCTAssertLessThanOrEqual(freq, config.sweepEndFrequency + 0.01)
        }
    }

    func testPulseEnvelopeProducesSilenceDuringOffWindow() {
        let envOn = ToneSynthesizer.pulseEnvelope(pulsePhase: 0.30, pulseRateHz: 2.5, dutyCycle: 0.6)
        let envOff = ToneSynthesizer.pulseEnvelope(pulsePhase: 0.85, pulseRateHz: 2.5, dutyCycle: 0.6)
        XCTAssertEqual(envOn, 1.0, accuracy: 0.001)
        XCTAssertEqual(envOff, 0.0, accuracy: 0.001)
    }
}
