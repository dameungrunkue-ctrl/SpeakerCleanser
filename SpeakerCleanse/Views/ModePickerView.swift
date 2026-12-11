import SwiftUI

struct ModePickerView: View {
    @Binding var selectedPreset: CleaningPreset
    let onSelectCustom: () -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("CLEANING MODES")
                .font(.caption.weight(.semibold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(CleaningPreset.allCases) { preset in
                    let isSelected = selectedPreset == preset
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                            selectedPreset = preset
                        }
                        if preset == .custom {
                            onSelectCustom()
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: preset.symbolName)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(isSelected ? .white : preset.accentColor)
                                .frame(width: 34, height: 34)
                                .background(
                                    (isSelected ? preset.accentColor : preset.accentColor.opacity(0.14)),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(preset.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)

                                Text(modeFrequencyLabel(preset))
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? preset.accentColor.opacity(0.18) : Color.white.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(
                                    isSelected ? preset.accentColor.opacity(0.75) : Color.white.opacity(0.08),
                                    lineWidth: isSelected ? 1.5 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func modeFrequencyLabel(_ preset: CleaningPreset) -> String {
        switch preset {
        case .waterEject: return "165 Hz • Pulsed"
        case .dustClear: return "140–2400 Hz"
        case .deepPurge: return "85–220 Hz"
        case .earpieceClean: return "320–3200 Hz"
        case .custom: return "50–10,000 Hz"
        }
    }
}
