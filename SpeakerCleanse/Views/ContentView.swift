import SwiftUI

struct ContentView: View {
    enum Tab: String, CaseIterable, Identifiable {
        case clean = "Clean"
        case custom = "Custom"
        case test = "Sound Test"

        var id: String { rawValue }
    }

    @EnvironmentObject private var engine: AudioCleanerEngine
    @State private var activeTab: Tab = .clean
    @State private var showingTips: Bool = false

    private let durationChoices: [TimeInterval] = [30, 45, 60, 90]

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.04, green: 0.06, blue: 0.10),
                        Color(red: 0.07, green: 0.09, blue: 0.14),
                        Color.black
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Top Tab Switcher
                    Picker("Section", selection: $activeTab) {
                        ForEach(Tab.allCases) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .padding(.bottom, 6)

                    // Route & Volume Warnings
                    warningBannerStack
                        .padding(.horizontal)

                    switch activeTab {
                    case .clean:
                        cleanTabBody
                    case .custom:
                        CustomFrequencyView()
                    case .test:
                        SoundTestView()
                    }
                }
            }
            .navigationTitle("SpeakerCleanse")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingTips = true
                    } label: {
                        Image(systemName: "questionmark.circle")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Cleaning safety guide")
                }
            }
            .sheet(isPresented: $showingTips) {
                SafetyTipsSheet()
            }
        }
    }

    private var cleanTabBody: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                WaveVisualizerView(
                    isRunning: engine.isRunning,
                    progress: engine.progress,
                    outputLevel: engine.outputLevel,
                    frequency: engine.isRunning ? engine.liveFrequency : engine.activeConfig.baseFrequency,
                    remainingTime: engine.remainingTime,
                    accentColor: engine.selectedPreset.accentColor,
                    onToggle: { engine.toggleCleaning() }
                )
                .padding(.top, 4)

                Text(engine.selectedPreset.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                // Cycle Duration & Hardware Target Strip
                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        Text("Cycle:")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(durationChoices, id: \.self) { seconds in
                            let selected = Int(engine.cycleDuration) == Int(seconds)
                            Button {
                                engine.cycleDuration = seconds
                            } label: {
                                Text("\(Int(seconds))s")
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .background(
                                        selected ? engine.selectedPreset.accentColor : Color.white.opacity(0.08),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .disabled(engine.isRunning)
                        }

                        Spacer()

                        Button {
                            engine.resetCycle()
                        } label: {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.caption.weight(.bold))
                                .padding(8)
                                .background(Color.white.opacity(0.08), in: Circle())
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Reset timer")
                    }

                    Divider().overlay(Color.white.opacity(0.08))

                    HStack(spacing: 10) {
                        Menu {
                            ForEach(SpeakerTarget.allCases) { target in
                                Button {
                                    engine.speakerTarget = target
                                } label: {
                                    Label(target.rawValue, systemImage: target.symbolName)
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: engine.speakerTarget.symbolName)
                                Text(engine.speakerTarget.rawValue)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.caption2)
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.08), in: Capsule())
                            .foregroundStyle(.white)
                        }

                        Spacer()

                        Toggle(isOn: $engine.hapticsEnabled) {
                            Label("Vibrate", systemImage: "iphone.radiowaves.left.and.right")
                                .font(.caption.weight(.semibold))
                        }
                        .toggleStyle(.button)
                        .tint(engine.selectedPreset.accentColor)
                    }
                }
                .padding(14)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.white.opacity(0.07), lineWidth: 1)
                )

                ModePickerView(
                    selectedPreset: $engine.selectedPreset,
                    onSelectCustom: { activeTab = .custom }
                )
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
    }

    @ViewBuilder
    private var warningBannerStack: some View {
        VStack(spacing: 6) {
            if let externalName = engine.connectedExternalRouteName {
                bannerRow(
                    icon: "airpodspro",
                    text: "Routed to \(externalName). Disconnect external audio to clean phone speakers.",
                    color: .orange
                )
            } else if engine.systemVolume < 0.65 {
                bannerRow(
                    icon: "speaker.wave.1.fill",
                    text: "System volume is \(Int(engine.systemVolume * 100))%. Turn up volume for strongest ejection.",
                    color: .yellow
                )
            }

            if let errorMessage = engine.lastErrorMessage {
                bannerRow(
                    icon: "exclamationmark.triangle.fill",
                    text: errorMessage,
                    color: .red
                )
            }
        }
        .padding(.top, 4)
    }

    private func bannerRow(icon: String, text: String, color: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(color)
            Text(text)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.9))
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(color.opacity(0.35), lineWidth: 1)
        )
    }
}
