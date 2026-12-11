import SwiftUI

struct WaveVisualizerView: View {
    let isRunning: Bool
    let progress: Double
    let outputLevel: Float
    let frequency: Double
    let remainingTime: TimeInterval
    let accentColor: Color
    let onToggle: () -> Void

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let activeLevel = isRunning ? max(0.18, Double(outputLevel)) : 0.06

            ZStack {
                // Ambient outer acoustic glow
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                accentColor.opacity(isRunning ? 0.28 * activeLevel + 0.08 : 0.08),
                                accentColor.opacity(0.02),
                                .clear
                            ],
                            center: .center,
                            startRadius: 30,
                            endRadius: 155
                        )
                    )
                    .frame(width: 300, height: 300)

                // Animated acoustic wave rings + waveform canvas
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let baseRadius: Double = 94

                    // Expanding acoustic ripples when running
                    let ringCount = 3
                    for i in 0..<ringCount {
                        let phaseOffset = Double(i) / Double(ringCount)
                        let cycle = isRunning
                            ? (time * 0.75 + phaseOffset).truncatingRemainder(dividingBy: 1.0)
                            : phaseOffset * 0.5
                        let radius = baseRadius + cycle * 48.0 * (isRunning ? 1.0 : 0.35)
                        let alpha = (1.0 - cycle) * (isRunning ? 0.42 * activeLevel : 0.10)

                        var ringPath = Path()
                        let segments = 96
                        for step in 0...segments {
                            let angle = (Double(step) / Double(segments)) * Double.pi * 2.0
                            let harmonic = sin(angle * 6.0 + time * 7.0 + Double(i)) * (isRunning ? 3.5 * activeLevel : 0.6)
                            let r = radius + harmonic
                            let pt = CGPoint(
                                x: center.x + cos(angle) * r,
                                y: center.y + sin(angle) * r
                            )
                            if step == 0 {
                                ringPath.move(to: pt)
                            } else {
                                ringPath.addLine(to: pt)
                            }
                        }
                        ringPath.closeSubpath()
                        context.stroke(
                            ringPath,
                            with: .color(accentColor.opacity(alpha)),
                            lineWidth: isRunning ? 1.8 : 1.0
                        )
                    }

                    // Horizontal live waveform ribbon across the backdrop
                    var wavePath = Path()
                    let width = size.width
                    let midY = size.height / 2
                    let stepCount = 90
                    let freqFactor = min(8.0, max(1.5, log2(max(frequency, 50.0) / 50.0) * 1.8))

                    for step in 0...stepCount {
                        let normX = Double(step) / Double(stepCount)
                        let x = normX * width
                        let envelope = sin(normX * Double.pi)
                        let yOffset = sin(normX * Double.pi * 2.0 * freqFactor - time * (isRunning ? 14.0 : 2.5))
                            * (isRunning ? 24.0 * activeLevel : 5.0)
                            * envelope
                        let pt = CGPoint(x: x, y: midY + yOffset)
                        if step == 0 {
                            wavePath.move(to: pt)
                        } else {
                            wavePath.addLine(to: pt)
                        }
                    }
                    context.stroke(
                        wavePath,
                        with: .color(accentColor.opacity(isRunning ? 0.35 : 0.14)),
                        lineWidth: 2.0
                    )
                }
                .frame(width: 300, height: 260)

                // Track ring
                Circle()
                    .stroke(Color.white.opacity(0.10), lineWidth: 8)
                    .frame(width: 186, height: 186)

                // Progress ring
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(
                            colors: [accentColor.opacity(0.6), accentColor, .white.opacity(0.9)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 8, lineCap: .round)
                    )
                    .frame(width: 186, height: 186)
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.1), value: progress)

                // Primary Tactile Control Button
                Button(action: onToggle) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: isRunning
                                        ? [accentColor.opacity(0.95), accentColor.opacity(0.68)]
                                        : [Color(white: 0.17), Color(white: 0.11)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 158, height: 158)
                            .overlay(
                                Circle()
                                    .stroke(
                                        isRunning ? Color.white.opacity(0.45) : accentColor.opacity(0.55),
                                        lineWidth: 1.5
                                    )
                            )
                            .shadow(color: accentColor.opacity(isRunning ? 0.45 : 0.15), radius: 22)

                        VStack(spacing: 6) {
                            Image(systemName: isRunning ? "stop.fill" : "drop.fill")
                                .font(.system(size: 30, weight: .semibold))
                                .foregroundStyle(.white)
                                .scaleEffect(isRunning ? 1.08 : 1.0)
                                .animation(
                                    isRunning
                                        ? .easeInOut(duration: 0.75).repeatForever(autoreverses: true)
                                        : .default,
                                    value: isRunning
                                )

                            Text(isRunning ? "STOP" : "CLEAN")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .tracking(1.6)
                                .foregroundStyle(.white)

                            Text(formattedTime(remainingTime))
                                .font(.system(size: 14, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.82))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isRunning ? "Stop speaker cleaning" : "Start speaker cleaning")
            }

            // Live Frequency Pill
            HStack(spacing: 12) {
                Label("\(Int(frequency.rounded())) Hz", systemImage: "waveform")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accentColor)

                Circle()
                    .fill(Color.white.opacity(0.25))
                    .frame(width: 4, height: 4)

                Text(isRunning ? "Ejecting..." : "Ready")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1))
        }
    }

    private func formattedTime(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(ceil(seconds)))
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }
}
