import SwiftUI

struct SoundTestView: View {
    @EnvironmentObject private var engine: AudioCleanerEngine

    private let diagnosticTones: [(title: String, detail: String, freq: Double, icon: String)] = [
        ("Sub-Bass Check", "165 Hz • Checks low-end excursion & rattle", 165, "speaker.wave.1.fill"),
        ("Midrange Clarity", "440 Hz • Checks warmth & muffled mesh", 440, "speaker.wave.2.fill"),
        ("Vocal Presence", "1,200 Hz • Checks earpiece & call clarity", 1200, "waveform.badge.magnifyingglass"),
        ("Crisp Highs", "4,000 Hz • Checks tweeter mesh obstruction", 4000, "sparkles")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                // Channel Selector Card
                VStack(alignment: .leading, spacing: 10) {
                    Text("Stereo Channel Isolation")
                        .font(.headline)
                    Text("Isolate a single channel to compare left/top against right/bottom clarity.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Picker("Channel", selection: $engine.stereoChannel) {
                        ForEach(StereoChannel.allCases) { channel in
                            Text(channel.rawValue).tag(channel)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                .padding(16)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                // Diagnostic Tone Buttons
                VStack(alignment: .leading, spacing: 10) {
                    Text("Diagnostic Test Tones (2s)")
                        .font(.headline)

                    ForEach(diagnosticTones, id: \.freq) { item in
                        Button {
                            engine.playTestTone(frequency: item.freq, channel: engine.stereoChannel)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: item.icon)
                                    .font(.title3)
                                    .foregroundStyle(.cyan)
                                    .frame(width: 40, height: 40)
                                    .background(Color.cyan.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Text(item.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Image(systemName: "play.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.cyan)
                            }
                            .padding(12)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }

                if engine.isRunning {
                    Button {
                        engine.stop()
                    } label: {
                        Label("Stop Test Tone", systemImage: "stop.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(Color.red.opacity(0.85), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
        }
    }
}
