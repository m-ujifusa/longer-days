import Foundation
import CoreLocation

/// The location the user has chosen, shared by the app and the widget.
///
/// The time zone matters: sunrise and sunset are computed for the calendar day
/// *at the location*, and displayed in the location's local time. That way a
/// manually entered city in another time zone shows its own local times.
struct SavedLocation: Codable, Equatable {
    var latitude: Double
    var longitude: Double
    var name: String
    /// IANA identifier, e.g. "America/Chicago". `nil` for locations saved by
    /// older versions of the app; those fall back to the device time zone.
    var timeZoneIdentifier: String?
    var isManual: Bool

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var timeZone: TimeZone {
        timeZoneIdentifier.flatMap(TimeZone.init(identifier:)) ?? .current
    }

    /// A Gregorian calendar in the location's time zone.
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }

    var hemisphere: Hemisphere {
        Hemisphere(latitude: latitude)
    }

    var displayName: String {
        name.isEmpty ? formattedCoordinates : name
    }

    var formattedCoordinates: String {
        String(format: "%.4f°, %.4f°", latitude, longitude)
    }

    /// Used for previews and the widget gallery placeholder.
    static let sample = SavedLocation(latitude: 44.9778, longitude: -93.2650, name: "Minneapolis, MN",
                                      timeZoneIdentifier: "America/Chicago", isManual: true)
}

enum Hemisphere: Equatable {
    case northern
    case southern

    /// The equator is treated as northern; daylight barely changes there anyway.
    init(latitude: Double) {
        self = latitude < 0 ? .southern : .northern
    }
}
