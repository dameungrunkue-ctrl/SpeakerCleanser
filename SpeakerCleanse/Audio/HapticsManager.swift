import CoreHaptics
import Foundation
import UIKit

/// Drives rhythmic CoreHaptics vibrations synchronized with acoustic speaker pulses.
@MainActor
final class HapticsManager {
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?
    private var fallbackTimer: Timer?
    private var fallbackGenerator: UIImpactFeedbackGenerator?
    private let supportsHaptics: Bool

    init() {
        supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
        prepareEngineIfSupported()
    }

    private func prepareEngineIfSupported() {
        guard supportsHaptics else { return }
        do {
            let hapticEngine = try CHHapticEngine()
            hapticEngine.playsHapticsOnly = true
            hapticEngine.stoppedHandler = { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.player = nil
                }
            }
            hapticEngine.resetHandler = { [weak self] in
                Task { @MainActor [weak self] in
                    try? self?.engine?.start()
                }
            }
            try hapticEngine.start()
            self.engine = hapticEngine
        } catch {
            self.engine = nil
        }
    }

    func startPulsePattern(pulseRateHz: Double) {
        stop()

        let effectiveRate = pulseRateHz > 0.2 ? min(pulseRateHz, 8.0) : 2.0
        let interval = 1.0 / effectiveRate

        guard supportsHaptics, let engine else {
            startFallbackTimer(interval: interval)
            return
        }

        do {
            try engine.start()
            let pulseDuration = max(0.08, interval * 0.55)
            let continuousEvent = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.95),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.72)
                ],
                relativeTime: 0,
                duration: pulseDuration
            )
            let transientKick = CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
                ],
                relativeTime: 0
            )
            let pattern = try CHHapticPattern(events: [transientKick, continuousEvent], parameters: [])
            let advancedPlayer = try engine.makeAdvancedPlayer(with: pattern)
            advancedPlayer.loopEnabled = true
            advancedPlayer.loopEnd = interval
            try advancedPlayer.start(atTime: CHHapticTimeImmediate)
            self.player = advancedPlayer
        } catch {
            startFallbackTimer(interval: interval)
        }
    }

    func stop() {
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    func notifyCompletion() {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(.success)
    }

    private func startFallbackTimer(interval: TimeInterval) {
        let generator = UIImpactFeedbackGenerator(style: .heavy)
        generator.prepare()
        fallbackGenerator = generator
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.fallbackGenerator?.impactOccurred(intensity: 1.0)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        fallbackTimer = timer
    }
}
