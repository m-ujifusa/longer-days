//
//  LongerDaysWidgetBundle.swift
//  LongerDaysWidget
//
//  Created by Michael Ujifusa on 1/12/26.
//

import WidgetKit
import SwiftUI
import CoreLocation

@main
struct LongerDaysWidgetBundle: WidgetBundle {
    var body: some Widget {
        CumulativeWidget()
        DailyWidget()
        CombinedWidget()
    }
}

// MARK: - Timeline Entry

struct DaylightEntry: TimelineEntry {
    let date: Date
    /// `nil` when no location has been set in the app yet.
    let snapshot: DaylightSnapshot?
}

// MARK: - Timeline Provider

/// Computes each entry from the saved location, so the widget stays current
/// even when the app hasn't been opened for a while.
struct DaylightTimelineProvider: TimelineProvider {
    typealias Entry = DaylightEntry

    /// Number of upcoming midnights to prepare entries for.
    private let daysAhead = 3

    func placeholder(in context: Context) -> DaylightEntry {
        DaylightEntry(date: Date(), snapshot: DaylightSnapshot(location: .sample))
    }

    func getSnapshot(in context: Context, completion: @escaping (DaylightEntry) -> Void) {
        let location = LocationStore.load() ?? .sample
        completion(DaylightEntry(date: Date(), snapshot: DaylightSnapshot(location: location)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DaylightEntry>) -> Void) {
        let now = Date()

        guard let location = LocationStore.load() else {
            // Nothing to show until the app saves a location; it reloads us then.
            completion(Timeline(entries: [DaylightEntry(date: now, snapshot: nil)], policy: .never))
            return
        }

        // One entry now, then one at each of the next few midnights at the location.
        let calendar = location.calendar
        let today = calendar.startOfDay(for: now)
        let midnights = (1...daysAhead).compactMap { calendar.date(byAdding: .day, value: $0, to: today) }
        let entries = ([now] + midnights).map { DaylightEntry(date: $0, snapshot: DaylightSnapshot(date: $0, location: location)) }

        completion(Timeline(entries: entries, policy: .after(midnights.last ?? now)))
    }
}

/// Shown when no location has been set.
struct NoLocationView: View {
    var body: some View {
        VStack {
            Image(systemName: "location.slash")
                .foregroundColor(Theme.secondaryText)
            Text("Open app to set location")
                .font(.caption)
                .foregroundColor(Theme.secondaryText)
        }
    }
}

private extension DaylightSnapshot {
    var cumulativeText: String { DurationFormat.compact(cumulativeChangeSeconds, signed: true) }
    var dailyText: String { DurationFormat.compact(dailyChangeSeconds, signed: true) }
    var gainedOrLost: String { isGainingDaylight ? "Gained" : "Lost" }
}

// MARK: - Widget Definitions

struct CumulativeWidget: Widget {
    let kind = "CumulativeWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaylightTimelineProvider()) { entry in
            CumulativeWidgetView(entry: entry)
                .containerBackground(Theme.background, for: .widget)
        }
        .configurationDisplayName("Daylight Since Solstice")
        .description("Total daylight gained or lost since the last solstice")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct DailyWidget: Widget {
    let kind = "DailyWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaylightTimelineProvider()) { entry in
            DailyWidgetView(entry: entry)
                .containerBackground(Theme.background, for: .widget)
        }
        .configurationDisplayName("Today's Change")
        .description("Daylight change compared to yesterday")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CombinedWidget: Widget {
    let kind = "CombinedWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DaylightTimelineProvider()) { entry in
            CombinedWidgetView(entry: entry)
                .containerBackground(Theme.background, for: .widget)
        }
        .configurationDisplayName("Daylight Summary")
        .description("Today's change and the total since the last solstice")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Cumulative Widget View

struct CumulativeWidgetView: View {
    let entry: DaylightEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallCumulativeView
        case .systemMedium:
            mediumCumulativeView
        default:
            smallCumulativeView
        }
    }

    @ViewBuilder
    private var smallCumulativeView: some View {
        if let data = entry.snapshot {
            VStack(spacing: 4) {
                Text(data.cumulativeText)
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.gainColor(data.isGainingDaylight))
                    .minimumScaleFactor(0.7)

                Text("since \(data.solsticeLabel)")
                    .font(.caption)
                    .foregroundColor(Theme.secondaryText)

                ProgressView(value: data.progress)
                    .tint(Theme.gainColor(data.isGainingDaylight))
                    .padding(.top, 8)
            }
        } else {
            NoLocationView()
        }
    }

    @ViewBuilder
    private var mediumCumulativeView: some View {
        if let data = entry.snapshot {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Daylight \(data.gainedOrLost)")
                        .font(.caption)
                        .foregroundColor(Theme.secondaryText)

                    Text(data.cumulativeText)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.gainColor(data.isGainingDaylight))

                    Text("since \(data.solsticeLabel)")
                        .font(.subheadline)
                        .foregroundColor(Theme.secondaryText)
                }

                Spacer()

                VStack {
                    Text("\(Int(data.progress * 100))%")
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .foregroundColor(Theme.primaryText)

                    Text("to solstice")
                        .font(.caption2)
                        .foregroundColor(Theme.secondaryText)
                }
            }
        } else {
            NoLocationView()
        }
    }
}

// MARK: - Daily Widget View

struct DailyWidgetView: View {
    let entry: DaylightEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallDailyView
        case .systemMedium:
            mediumDailyView
        default:
            smallDailyView
        }
    }

    @ViewBuilder
    private var smallDailyView: some View {
        if let data = entry.snapshot {
            VStack(spacing: 8) {
                Image(systemName: data.isGainingDaylight ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(Theme.gainColor(data.isGainingDaylight))

                Text(data.dailyText)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.gainColor(data.isGainingDaylight))
                    .minimumScaleFactor(0.7)

                Text("today")
                    .font(.caption)
                    .foregroundColor(Theme.secondaryText)
            }
        } else {
            NoLocationView()
        }
    }

    @ViewBuilder
    private var mediumDailyView: some View {
        if let data = entry.snapshot {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Image(systemName: data.isGainingDaylight ? "sunrise.fill" : "sunset.fill")
                            .foregroundColor(Theme.accentSecondary)
                        Text("Today's Change")
                            .font(.caption)
                            .foregroundColor(Theme.secondaryText)
                    }

                    Text(data.dailyText)
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.gainColor(data.isGainingDaylight))

                    Text(data.isGainingDaylight ? "more daylight than yesterday" : "less daylight than yesterday")
                        .font(.caption)
                        .foregroundColor(Theme.secondaryText)
                }

                Spacer()

                Image(systemName: data.isGainingDaylight ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                    .font(.system(size: 44))
                    .foregroundColor(Theme.gainColor(data.isGainingDaylight))
            }
        } else {
            NoLocationView()
        }
    }
}

// MARK: - Combined Widget View

struct CombinedWidgetView: View {
    let entry: DaylightEntry
    @Environment(\.widgetFamily) var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallCombinedView
        case .systemMedium:
            mediumCombinedView
        default:
            smallCombinedView
        }
    }

    @ViewBuilder
    private var smallCombinedView: some View {
        if let data = entry.snapshot {
            VStack(spacing: 12) {
                VStack(spacing: 2) {
                    Text(data.cumulativeText)
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.gainColor(data.isGainingDaylight))
                    Text("since \(data.solsticeLabel)")
                        .font(.system(size: 10))
                        .foregroundColor(Theme.secondaryText)
                }

                Divider()
                    .background(Theme.secondaryText.opacity(0.3))

                HStack {
                    Image(systemName: data.isGainingDaylight ? "arrow.up" : "arrow.down")
                        .font(.system(size: 12, weight: .semibold))
                    Text(data.dailyText)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                    Text("today")
                        .font(.system(size: 10))
                }
                .foregroundColor(Theme.gainColor(data.isGainingDaylight))
            }
        } else {
            NoLocationView()
        }
    }

    @ViewBuilder
    private var mediumCombinedView: some View {
        if let data = entry.snapshot {
            HStack(spacing: 0) {
                VStack(spacing: 4) {
                    Text("Total \(data.gainedOrLost)")
                        .font(.caption)
                        .foregroundColor(Theme.secondaryText)

                    Text(data.cumulativeText)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.gainColor(data.isGainingDaylight))
                        .minimumScaleFactor(0.7)

                    Text("since \(data.solsticeLabel)")
                        .font(.caption2)
                        .foregroundColor(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity)

                Rectangle()
                    .fill(Theme.secondaryText.opacity(0.2))
                    .frame(width: 1)
                    .padding(.vertical, 16)

                VStack(spacing: 4) {
                    Text("Today")
                        .font(.caption)
                        .foregroundColor(Theme.secondaryText)

                    HStack(spacing: 4) {
                        Image(systemName: data.isGainingDaylight ? "arrow.up" : "arrow.down")
                            .font(.system(size: 18, weight: .semibold))
                        Text(data.dailyText)
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(Theme.gainColor(data.isGainingDaylight))
                    .minimumScaleFactor(0.7)

                    Text(data.gainedOrLost.lowercased())
                        .font(.caption2)
                        .foregroundColor(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            NoLocationView()
        }
    }
}
