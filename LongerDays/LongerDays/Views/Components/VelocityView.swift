import SwiftUI

struct VelocityView: View {
    let snapshot: DaylightSnapshot

    private var isGainingDaylight: Bool { snapshot.isGainingDaylight }

    var body: some View {
        VStack(spacing: 16) {
            // Header row
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(velocityText)
                        .font(.system(size: 20, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.primaryText)

                    Text(percentageText)
                        .font(.subheadline)
                        .foregroundColor(Theme.secondaryText)
                }

                Spacer()

                // Trend indicator
                Image(systemName: isGainingDaylight ? "sun.max.fill" : "moon.fill")
                    .font(.system(size: 24))
                    .foregroundColor(isGainingDaylight ? Theme.accent : Theme.negative)
            }

            // Progress bar
            GeometryReader { geometry in
                let width = geometry.size.width
                let progressWidth = width * snapshot.fractionOfPeakRate

                ZStack(alignment: .leading) {
                    // Background track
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

            // Peak forecast
            HStack {
                Text("Peak:")
                    .font(.subheadline)
                    .foregroundColor(Theme.secondaryText)

                Text(peakVelocityText)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(Theme.primaryText)

                Text("on \(snapshot.peakLabel)")
                    .font(.subheadline)
                    .foregroundColor(Theme.secondaryText)

                Spacer()
            }
        }
        .padding(20)
        .background(Theme.cardBackground)
        .cornerRadius(16)
    }

    private var velocityText: String {
        let action = snapshot.dailyChangeSeconds >= 0 ? "Gaining" : "Losing"
        return "\(action) \(DurationFormat.hms(snapshot.dailyChangeSeconds))/day"
    }

    private var peakVelocityText: String {
        "\(DurationFormat.hms(snapshot.peakVelocitySeconds))/day"
    }

    private var percentageText: String {
        "\(Int(snapshot.fractionOfPeakRate * 100))% of peak rate"
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()

        VStack(spacing: 20) {
            VelocityView(snapshot: .preview(month: 1, day: 15))
            VelocityView(snapshot: .preview(month: 3, day: 10))
            VelocityView(snapshot: .preview(month: 8, day: 15))
        }
        .padding()
    }
}
