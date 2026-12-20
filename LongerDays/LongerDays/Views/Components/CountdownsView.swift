import SwiftUI

struct CountdownsView: View {
    let snapshot: DaylightSnapshot

    var body: some View {
        let hemisphere = snapshot.hemisphere
        VStack(spacing: 12) {
            countdownRow(
                value: snapshot.daysSinceSolstice,
                label: "days since \(snapshot.recentSolstice.name(in: hemisphere))",
                isSince: true
            )

            countdownRow(
                value: snapshot.daysUntilEquinox,
                label: "days to \(snapshot.nextEquinox.name(in: hemisphere))",
                isSince: false
            )

            countdownRow(
                value: snapshot.daysUntilSolstice,
                label: "days to \(snapshot.nextSolstice.name(in: hemisphere))",
                isSince: false
            )
        }
        .padding(20)
        .background(Theme.cardBackground)
        .cornerRadius(16)
    }

    private func countdownRow(value: Int, label: String, isSince: Bool) -> some View {
        HStack {
            Text("\(value)")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundColor(isSince ? Theme.accent : Theme.primaryText)
                .frame(width: 50, alignment: .leading)

            Text(label)
                .font(.subheadline)
                .foregroundColor(Theme.secondaryText)

            Spacer()
        }
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()

        VStack(spacing: 20) {
            CountdownsView(snapshot: .preview(month: 1, day: 13))
            CountdownsView(snapshot: .preview(month: 8, day: 5))
        }
        .padding()
    }
}
