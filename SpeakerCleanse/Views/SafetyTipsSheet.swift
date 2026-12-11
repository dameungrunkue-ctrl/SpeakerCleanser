import SwiftUI

struct SafetyTipsSheet: View {
    @Environment(\.dismiss) private var dismiss

    private let tips: [(icon: String, color: Color, title: String, body: String)] = [
        (
            "iphone.gen3.radiowaves.left.and.right",
            .cyan,
            "Angle Speakers Downward",
            "Place your iPhone face-down or tilt the bottom speaker grille downward onto a dry, lint-free microfiber cloth so gravity helps droplets fall out."
        ),
        (
            "speaker.wave.3.fill",
            .orange,
            "Use High Volume (80–100%)",
            "Higher acoustic pressure creates stronger cone excursion. Turn media volume up, and disconnect AirPods or Bluetooth speakers first."
        ),
        (
            "ear.trianglebadge.exclamationmark",
            .red,
            "Protect Your Hearing",
            "Do not hold the speaker directly against your ear while running Water Eject, Deep Purge, or high-frequency sweeps at maximum volume."
        ),
        (
            "drop.triangle.fill",
            .blue,
            "Repeat 2–3 Cycles if Needed",
            "If water entered deeply after swimming or heavy rain, run 2–3 cycles of Water Eject, gently blot the mesh, and verify clarity in the Sound Test tab."
        )
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    ForEach(tips, id: \.title) { tip in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: tip.icon)
                                .font(.title2)
                                .foregroundStyle(tip.color)
                                .frame(width: 42, height: 42)
                                .background(tip.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(tip.title)
                                    .font(.headline)
                                Text(tip.body)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(14)
                        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding()
            }
            .navigationTitle("Cleaning Guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
