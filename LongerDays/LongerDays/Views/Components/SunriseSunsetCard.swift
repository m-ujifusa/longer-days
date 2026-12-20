import SwiftUI

struct SunriseSunsetCard: View {
    let daylight: SolarCalculator.DaylightInfo
    let currentTime: Date

    /// The location's time zone, set by `MainView`.
    @Environment(\.timeZone) private var timeZone

    private var sunrise: Date { daylight.sunrise }
    private var sunset: Date { daylight.sunset }
    private var firstLight: Date? { daylight.civilDawn }
    private var lastLight: Date? { daylight.civilDusk }

    var body: some View {
        VStack(spacing: 0) {
            // Header with current time and remaining daylight
            VStack(alignment: .leading, spacing: 4) {
                Text(formattedCurrentTime)
                    .font(.system(size: 36, weight: .semibold, design: .rounded))
                    .foregroundColor(Theme.primaryText)

                Text(remainingDaylightText)
                    .font(.subheadline)
                    .foregroundColor(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 12)

            // Sun Arc
            SunArcView(
                sunrise: sunrise,
                sunset: sunset,
                firstLight: firstLight,
                lastLight: lastLight,
                currentTime: currentTime
            )
            .padding(.horizontal, 16)

            // Divider
            Divider()
                .background(Color.white.opacity(0.1))
                .padding(.top, 16)

            // Detail rows
            VStack(spacing: 0) {
                if let firstLight = firstLight {
                    detailRow(label: "First Light", time: firstLight)
                    Divider().background(Color.white.opacity(0.1))
                }

                detailRow(label: "Sunrise", time: sunrise)
                Divider().background(Color.white.opacity(0.1))

                detailRow(label: "Sunset", time: sunset)
                Divider().background(Color.white.opacity(0.1))

                if let lastLight = lastLight {
                    detailRow(label: "Last Light", time: lastLight)
                    Divider().background(Color.white.opacity(0.1))
                }

                totalDaylightRow
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(Theme.cardBackground)
        .cornerRadius(16)
    }

    // MARK: - Subviews

    private func detailRow(label: String, time: Date) -> some View {
        HStack {
            Text(label)
                .font(.body)
                .foregroundColor(Theme.primaryText)

            Spacer()

            HStack(spacing: 2) {
                Text(DateText.string(time, format: "h:mm", timeZone: timeZone))
                    .font(.body)
                    .foregroundColor(Theme.secondaryText)
                Text(DateText.string(time, format: "a", timeZone: timeZone))
                    .font(.caption)
                    .foregroundColor(Theme.secondaryText)
            }
        }
        .padding(.vertical, 14)
    }

    private var totalDaylightRow: some View {
        HStack {
            Text("Total Daylight")
                .font(.body)
                .foregroundColor(Theme.primaryText)

            Spacer()

            Text(formattedDaylightDuration)
                .font(.body)
                .foregroundColor(Theme.secondaryText)
        }
        .padding(.vertical, 14)
    }

    // MARK: - Computed Properties

    private var formattedCurrentTime: String {
        DateText.string(currentTime, format: "h:mma", timeZone: timeZone)
    }

    private var remainingDaylightText: String {
        if currentTime < sunrise {
            let remaining = sunrise.timeIntervalSince(currentTime)
            return "Sunrise in \(DurationFormat.hoursMinutes(remaining))"
        } else if currentTime > sunset {
            return "Sun has set"
        } else {
            let remaining = sunset.timeIntervalSince(currentTime)
            return "Daylight remaining: \(DurationFormat.hoursMinutes(remaining))"
        }
    }

    private var formattedDaylightDuration: String {
        DurationFormat.hoursMinutes(daylight.daylightDuration)
    }
}

#Preview {
    let snapshot = DaylightSnapshot.preview(month: 1, day: 15)
    return ZStack {
        Theme.background.ignoresSafeArea()

        ScrollView {
            SunriseSunsetCard(daylight: snapshot.daylight!, currentTime: snapshot.date)
                .padding()
        }
    }
    .environment(\.timeZone, snapshot.location.timeZone)
}
