import SwiftUI

struct CompactHeroView: View {
    let snapshot: DaylightSnapshot

    private var progress: Double { snapshot.progress }
    private var isGainingDaylight: Bool { snapshot.isGainingDaylight }

    private var percentageText: String {
        "\(Int(progress * 100))%"
    }

    var body: some View {
        VStack(spacing: 16) {
            // Main number - the hero
            VStack(spacing: 2) {
                Text(formattedChange)
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundColor(isGainingDaylight ? Theme.accent : Theme.negative)

                Text("\(percentageText) of the way to the \(snapshot.nextSolsticeName)")
                    .font(.subheadline)
                    .foregroundColor(Theme.secondaryText)
            }

            // Progress bar (matching velocity style)
            GeometryReader { geometry in
                let width = geometry.size.width
                let progressWidth = width * progress

                ZStack(alignment: .leading) {
                    // Background track with outline
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Theme.cardBackground.opacity(0.5))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .stroke(Color.white.opacity(0.1), lineWidth: 1)
                        )

                    // Progress fill
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: isGainingDaylight
                                    ? [Theme.accent.opacity(0.5), Theme.accent]
                                    : [Theme.negative.opacity(0.5), Theme.negative],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(0, progressWidth))
                }
            }
            .frame(height: 8)
        }
        .padding(20)
        .background(Theme.cardBackground)
        .cornerRadius(16)
    }

    private var formattedChange: String {
        DurationFormat.hms(snapshot.cumulativeChangeSeconds, signed: true)
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()

        VStack(spacing: 20) {
            CompactHeroView(snapshot: .preview(month: 1, day: 7))
            CompactHeroView(snapshot: .preview(month: 3, day: 14))
            CompactHeroView(snapshot: .preview(month: 8, day: 15))
        }
        .padding()
    }
}
