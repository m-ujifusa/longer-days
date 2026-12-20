import SwiftUI

struct MonthlyAveragesView: View {
    let location: SavedLocation
    @State private var monthlyData: [MonthData] = []
    @State private var longestDaylight: (duration: TimeInterval, date: String)?

    struct MonthData: Identifiable {
        let id = UUID()
        let month: String
        let sunrise: Date
        let sunset: Date
        let daylightDuration: TimeInterval
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 4) {
                Text("Sunrise and Sunset Averages")
                    .font(.headline)
                    .foregroundColor(Theme.primaryText)

                if let longest = longestDaylight {
                    Text("Longest daylight: \(DurationFormat.hoursMinutes(longest.duration)) on \(longest.date)")
                        .font(.subheadline)
                        .foregroundColor(Theme.secondaryText)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)

            // Monthly rows
            VStack(spacing: 0) {
                ForEach(monthlyData) { data in
                    monthRow(data: data)
                    if data.month != "Dec" {
                        Divider().background(Color.white.opacity(0.1))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(Theme.cardBackground)
        .cornerRadius(16)
        .task(id: location) {
            calculateMonthlyData()
        }
    }

    // MARK: - Subviews

    private func monthRow(data: MonthData) -> some View {
        HStack(spacing: 12) {
            Text(data.month)
                .font(.body.weight(.medium))
                .foregroundColor(Theme.primaryText)
                .frame(width: 40, alignment: .leading)

            Text(timeText(data.sunrise))
                .font(.caption)
                .foregroundColor(Theme.secondaryText)
                .frame(width: 65, alignment: .trailing)

            // Daylight bar
            GeometryReader { geometry in
                let maxWidth = geometry.size.width
                let barWidth = calculateBarWidth(duration: data.daylightDuration, maxWidth: maxWidth)

                RoundedRectangle(cornerRadius: 2)
                    .fill(Theme.accent)
                    .frame(width: barWidth, height: 4)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(height: 4)

            Text(timeText(data.sunset))
                .font(.caption)
                .foregroundColor(Theme.secondaryText)
                .frame(width: 65, alignment: .leading)
        }
        .padding(.vertical, 14)
    }

    // MARK: - Calculations

    private func timeText(_ date: Date) -> String {
        DateText.string(date, format: "h:mma", timeZone: location.timeZone)
    }

    private func calculateMonthlyData() {
        let calendar = location.calendar
        let year = calendar.component(.year, from: Date())
        let months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

        // The 15th of each month stands in for the month's average.
        monthlyData = months.enumerated().compactMap { index, name in
            guard let date = calendar.date(from: DateComponents(year: year, month: index + 1, day: 15, hour: 12)),
                  let info = daylight(on: date) else { return nil }
            return MonthData(month: name, sunrise: info.sunrise, sunset: info.sunset, daylightDuration: info.daylightDuration)
        }

        // The longest day is one of this year's solstices, depending on hemisphere.
        longestDaylight = SolsticeInfo.events(for: year)
            .filter { $0.kind.isSolstice }
            .compactMap { event in daylight(on: event.date).map { (event.date, $0.daylightDuration) } }
            .max { $0.1 < $1.1 }
            .map { (duration: $0.1, date: DateText.string($0.0, format: "MMM d", timeZone: location.timeZone)) }
    }

    private func daylight(on date: Date) -> SolarCalculator.DaylightInfo? {
        SolarCalculator.calculateDaylight(for: date, at: location.coordinate, timeZone: location.timeZone)
    }

    private func calculateBarWidth(duration: TimeInterval, maxWidth: CGFloat) -> CGFloat {
        // Scale bars relative to the range of daylight hours
        // Shortest day ~8h, longest ~16h depending on latitude
        guard let minDuration = monthlyData.map({ $0.daylightDuration }).min(),
              let maxDuration = monthlyData.map({ $0.daylightDuration }).max() else {
            return maxWidth * 0.5
        }

        let range = maxDuration - minDuration
        if range == 0 { return maxWidth * 0.5 }

        // Normalize to 30%-100% of available width
        let normalized = (duration - minDuration) / range
        let minBarWidth: CGFloat = 0.3
        let barFraction = minBarWidth + (1 - minBarWidth) * normalized

        return maxWidth * barFraction
    }
}

#Preview {
    ZStack {
        Theme.background.ignoresSafeArea()

        ScrollView {
            MonthlyAveragesView(location: .sample)
                .padding()
        }
    }
}
