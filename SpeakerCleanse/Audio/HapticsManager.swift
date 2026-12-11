import CoreHaptics
import Foundation
import UIKit

/// Drives intense rhythmic CoreHaptics vibrations to physically shake water and dust loose.
@MainActor
final class HapticsManager {
    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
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
            hapticEngine.isAutoShutdownEnabled = false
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

        if supportsHaptics && engine == nil {
            prepareEngineIfSupported()
        }

        // Rapid heavy fallback interval (~11 Hz) if CoreHaptics is unavailable.
        let fallbackInterval: TimeInterval = 0.09

        guard supportsHaptics, let engine else {
            startFallbackTimer(interval: fallbackInterval)
            return
        }

        do {
            try engine.start()

            // Combine a full-power deep continuous rumble with rapid transient thumps
            // over a 1.0-second loop for maximum physical Taptic Engine excursion.
            let loopDuration: TimeInterval = 1.0
            var events: [CHHapticEvent] = []

            let rumble = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.30)
                ],
                relativeTime: 0,
                duration: 0.94
            )
            events.append(rumble)

            let kickRate = max(8.0, min(14.0, pulseRateHz > 0.5 ? pulseRateHz * 4.0 : 12.0))
            let step = 1.0 / kickRate
            var t: TimeInterval = 0.0
            while t < 0.94 {
                let kick = CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [
                        CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
                        CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.55)
                    ],
                    relativeTime: t
                )
                events.append(kick)
                t += step
            }

            let pattern = try CHHapticPattern(events: events, parameters: [])
            let advancedPlayer = try engine.makeAdvancedPlayer(with: pattern)
            advancedPlayer.loopEnabled = true
            advancedPlayer.loopEnd = loopDuration
            try advancedPlayer.start(atTime: CHHapticTimeImmediate)
            self.player = advancedPlayer
        } catch {
            startFallbackTimer(interval: fallbackInterval)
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
