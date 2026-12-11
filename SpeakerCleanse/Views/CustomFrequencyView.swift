import SwiftUI

struct CustomFrequencyView: View {
    @EnvironmentObject private var engine: AudioCleanerEngine

    private let minHz: Double = 50
    private let maxHz: Double = 10_000
    private let quickFrequencies: [Double] = [100, 165, 250, 440, 1000, 2500]

    private var frequencyBinding: Binding<Double> {
        Binding(
            get: {
                let clamped = max(minHz, min(maxHz, engine.customConfig.baseFrequency))
                return log(clamped / minHz) / log(maxHz / minHz)
            },
            set: { norm in
                let hz = minHz * pow(maxHz / minHz, max(0, min(1, norm)))
                engine.selectedPreset = .custom
                engine.customConfig.baseFrequency = hz.rounded()
                if engine.customConfig.sweepEndFrequency < hz {
                    engine.customConfig.sweepEndFrequency = min(maxHz, (hz * 2.0).rounded())
                }
            }
        )
    }

    private var sweepEndBinding: Binding<Double> {
        Binding(
            get: {
                let low = max(minHz, engine.customConfig.baseFrequency)
                let clamped = max(low, min(maxHz, engine.customConfig.sweepEndFrequency))
                return log(clamped / minHz) / log(maxHz / minHz)
            },
            set: { norm in
                let hz = minHz * pow(maxHz / minHz, max(0, min(1, norm)))
                engine.selectedPreset = .custom
                engine.customConfig.sweepEndFrequency = max(engine.customConfig.baseFrequency, hz.rounded())
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Frequency Readout & Slider
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Base Frequency")
                            .font(.headline)
                        Spacer()
                        Text("\(Int(engine.customConfig.baseFrequency)) Hz")
                            .font(.title3.weight(.bold).monospacedDigit())
                            .foregroundStyle(CleaningPreset.custom.accentColor)
                    }

                    Slider(value: frequencyBinding, in: 0...1)
                        .tint(CleaningPreset.custom.accentColor)

                    HStack {
                        Text("50 Hz (Deep)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("10,000 Hz (High)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }

                    // Quick Resonance Presets
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(quickFrequencies, id: \.self) { hz in
                                let active = abs(engine.customConfig.baseFrequency - hz) < 2
                                Button {
                                    engine.selectedPreset = .custom
                                    engine.customConfig.baseFrequency = hz
                                } label: {
                                    Text(hz >= 1000 ? String(format: "%.1f kHz", hz / 1000) : "\(Int(hz)) Hz")
                                        .font(.caption.weight(.semibold).monospacedDigit())
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            active ? CleaningPreset.custom.accentColor : Color.white.opacity(0.08),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Waveform Selector
                VStack(alignment: .leading, spacing: 12) {
                    Text("Waveform")
                        .font(.headline)

                    Picker("Waveform", selection: Binding(
                        get: { engine.customConfig.waveform },
                        set: { newValue in
                            engine.selectedPreset = .custom
                            engine.customConfig.waveform = newValue
                        }
                    )) {
                        ForEach(WaveformType.allCases) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.segmented)

                    Text(engine.customConfig.waveform.shortDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if engine.customConfig.waveform == .sweep {
                        Divider().overlay(Color.white.opacity(0.1))

                        HStack {
                            Text("Sweep Ceiling")
                                .font(.subheadline.weight(.medium))
                            Spacer()
                            Text("\(Int(engine.customConfig.sweepEndFrequency)) Hz")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(CleaningPreset.custom.accentColor)
                        }

                        Slider(value: sweepEndBinding, in: 0...1)
                            .tint(CleaningPreset.custom.accentColor)
                    }
                }
                .padding(16)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Pulse & Amplitude Controls
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("Pulse Burst Rate")
                            .font(.headline)
                        Spacer()
                        Text(engine.customConfig.pulseRateHz < 0.2 ? "Continuous" : String(format: "%.1f Hz", engine.customConfig.pulseRateHz))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(CleaningPreset.custom.accentColor)
                    }

                    Slider(
                        value: Binding(
                            get: { engine.customConfig.pulseRateHz },
                            set: { val in
                                engine.selectedPreset = .custom
                                engine.customConfig.pulseRateHz = val < 0.25 ? 0.0 : val
                            }
                        ),
                        in: 0...8,
                        step: 0.5
                    )
                    .tint(CleaningPreset.custom.accentColor)

                    Divider().overlay(Color.white.opacity(0.1))

                    HStack {
                        Text("Output Gain")
                            .font(.headline)
                        Spacer()
                        Text("\(Int(engine.customConfig.amplitude * 100))%")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(CleaningPreset.custom.accentColor)
                    }

                    Slider(
                        value: Binding(
                            get: { engine.customConfig.amplitude },
                            set: { val in
                                engine.selectedPreset = .custom
                                engine.customConfig.amplitude = val
                            }
                        ),
                        in: 0.2...1.0,
                        step: 0.05
                    )
                    .tint(CleaningPreset.custom.accentColor)
                }
                .padding(16)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Start/Stop Custom Tone Button
                Button {
                    engine.selectedPreset = .custom
                    engine.toggleCleaning()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: engine.isRunning ? "stop.fill" : "play.fill")
                        Text(engine.isRunning ? "Stop Custom Tone" : "Play Custom Tone")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(CleaningPreset.custom.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .foregroundStyle(.white)
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
    }
}
