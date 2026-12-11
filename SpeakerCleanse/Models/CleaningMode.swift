import Foundation
import SwiftUI

enum WaveformType: String, CaseIterable, Identifiable, Codable, Sendable {
    case sine = "Sine"
    case triangle = "Triangle"
    case softSquare = "Pulse Wave"
    case sweep = "Sweep"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .sine: return "waveform.path"
        case .triangle: return "triangle"
        case .softSquare: return "square.wave"
        case .sweep: return "waveform.path.ecg"
        }
    }

    var shortDescription: String {
        switch self {
        case .sine: return "Smooth pure tone for peak cone excursion"
        case .triangle: return "Crisp harmonic edge to agitate dry dust"
        case .softSquare: return "High-energy acoustic pulses"
        case .sweep: return "Sweeps across resonant frequencies"
        }
    }
}

enum SpeakerTarget: String, CaseIterable, Identifiable, Codable, Sendable {
    case mainSpeaker = "Main Speaker"
    case earpiece = "Earpiece"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .mainSpeaker: return "hifispeaker.fill"
        case .earpiece: return "iphone.gen3"
        }
    }

    var hint: String {
        switch self {
        case .mainSpeaker: return "Targets the bottom & stereo loudspeakers"
        case .earpiece: return "Routes audio to the top call receiver mesh"
        }
    }
}

enum StereoChannel: String, CaseIterable, Identifiable, Codable, Sendable {
    case both = "Both"
    case left = "Left"
    case right = "Right"

    var id: String { rawValue }

    var gains: (left: Float, right: Float) {
        switch self {
        case .both: return (1.0, 1.0)
        case .left: return (1.0, 0.0)
        case .right: return (0.0, 1.0)
        }
    }
}

enum CleaningPreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case waterEject
    case dustClear
    case deepPurge
    case earpieceClean
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .waterEject: return "Water Eject"
        case .dustClear: return "Dust Clear"
        case .deepPurge: return "Deep Purge"
        case .earpieceClean: return "Top Mesh"
        case .custom: return "Custom"
        }
    }

    var subtitle: String {
        switch self {
        case .waterEject: return "165 Hz resonant pulses expel trapped droplets"
        case .dustClear: return "140–2,400 Hz sweep dislodges fine dust & lint"
        case .deepPurge: return "85–220 Hz heavy bass waves clear muffled mesh"
        case .earpieceClean: return "320–3,200 Hz targeted sweep for top speaker"
        case .custom: return "Manual frequency, waveform, and pulse tuning"
        }
    }

    var symbolName: String {
        switch self {
        case .waterEject: return "drop.triangle.fill"
        case .dustClear: return "sparkles"
        case .deepPurge: return "waveform.circle.fill"
        case .earpieceClean: return "ear.and.waveform"
        case .custom: return "slider.horizontal.3"
        }
    }

    var accentColor: Color {
        switch self {
        case .waterEject: return Color(red: 0.14, green: 0.69, blue: 0.96)
        case .dustClear: return Color(red: 0.98, green: 0.66, blue: 0.20)
        case .deepPurge: return Color(red: 0.44, green: 0.42, blue: 0.98)
        case .earpieceClean: return Color(red: 0.18, green: 0.82, blue: 0.65)
        case .custom: return Color(red: 0.95, green: 0.36, blue: 0.54)
        }
    }

    var defaultDuration: TimeInterval {
        switch self {
        case .waterEject: return 45
        case .dustClear: return 45
        case .deepPurge: return 60
        case .earpieceClean: return 30
        case .custom: return 30
        }
    }

    var defaultSpeakerTarget: SpeakerTarget {
        switch self {
        case .earpieceClean: return .earpiece
        default: return .mainSpeaker
        }
    }

    var synthesisConfig: SynthesisConfig {
        switch self {
        case .waterEject:
            return SynthesisConfig(
                waveform: .sine,
                baseFrequency: 165,
                sweepEndFrequency: 165,
                sweepPeriodSeconds: 4.0,
                pulseRateHz: 2.5,
                pulseDutyCycle: 0.68,
                amplitude: 0.92,
                harmonicBlend: 0.12
            )
        case .dustClear:
            return SynthesisConfig(
                waveform: .sweep,
                baseFrequency: 140,
                sweepEndFrequency: 2400,
                sweepPeriodSeconds: 5.0,
                pulseRateHz: 4.0,
                pulseDutyCycle: 0.62,
                amplitude: 0.88,
                harmonicBlend: 0.15
            )
        case .deepPurge:
            return SynthesisConfig(
                waveform: .sweep,
                baseFrequency: 85,
                sweepEndFrequency: 220,
                sweepPeriodSeconds: 3.5,
                pulseRateHz: 1.8,
                pulseDutyCycle: 0.72,
                amplitude: 0.95,
                harmonicBlend: 0.25
            )
        case .earpieceClean:
            return SynthesisConfig(
                waveform: .sweep,
                baseFrequency: 320,
                sweepEndFrequency: 3200,
                sweepPeriodSeconds: 4.0,
                pulseRateHz: 3.5,
                pulseDutyCycle: 0.65,
                amplitude: 0.85,
                harmonicBlend: 0.10
            )
        case .custom:
            return SynthesisConfig(
                waveform: .sine,
                baseFrequency: 165,
                sweepEndFrequency: 800,
                sweepPeriodSeconds: 4.0,
                pulseRateHz: 0.0,
                pulseDutyCycle: 1.0,
                amplitude: 0.85,
                harmonicBlend: 0.0
            )
        }
    }
}

struct SynthesisConfig: Equatable, Sendable {
    var waveform: WaveformType
    var baseFrequency: Double
    var sweepEndFrequency: Double
    var sweepPeriodSeconds: Double
    var pulseRateHz: Double
    var pulseDutyCycle: Double
    var amplitude: Double
    var harmonicBlend: Double
}
