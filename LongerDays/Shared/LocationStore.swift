import Foundation

/// Persists the saved location in the App Group container so the app and the
/// widget read the same value.
enum LocationStore {
    static let appGroupIdentifier = "group.com.ujifusa.longerdays.shared"

    private static let locationKey = "savedLocation.v2"

    /// Keys used by earlier versions, kept only to migrate existing users.
    private enum LegacyKeys {
        static let latitude = "savedLatitude"
        static let longitude = "savedLongitude"
        static let name = "savedLocationName"
        static let isManual = "isManualLocation"
        static let widgetData = "widgetData"
    }

    static var sharedDefaults: UserDefaults {
        UserDefaults(suiteName: appGroupIdentifier) ?? .standard
    }

    static func load(
        from defaults: UserDefaults = sharedDefaults,
        legacyDefaults: UserDefaults = .standard
    ) -> SavedLocation? {
        if let data = defaults.data(forKey: locationKey),
           let location = try? JSONDecoder().decode(SavedLocation.self, from: data) {
            return location
        }

        // Migrate: older versions stored loose keys in the app's own defaults
        // (and a copy in the shared container for the widget).
        for store in [legacyDefaults, defaults] where store.object(forKey: LegacyKeys.latitude) != nil {
            let location = SavedLocation(
                latitude: store.double(forKey: LegacyKeys.latitude),
                longitude: store.double(forKey: LegacyKeys.longitude),
                name: store.string(forKey: LegacyKeys.name) ?? "",
                timeZoneIdentifier: nil,
                isManual: store.bool(forKey: LegacyKeys.isManual)
            )
            save(location, to: defaults, legacyDefaults: legacyDefaults)
            return location
        }

        return nil
    }

    static func save(
        _ location: SavedLocation,
        to defaults: UserDefaults = sharedDefaults,
        legacyDefaults: UserDefaults = .standard
    ) {
        guard let data = try? JSONEncoder().encode(location) else { return }
        defaults.set(data, forKey: locationKey)
        removeLegacyKeys(from: defaults)
        removeLegacyKeys(from: legacyDefaults)
    }

    static func clear(
        from defaults: UserDefaults = sharedDefaults,
        legacyDefaults: UserDefaults = .standard
    ) {
        defaults.removeObject(forKey: locationKey)
        removeLegacyKeys(from: defaults)
        removeLegacyKeys(from: legacyDefaults)
    }

    private static func removeLegacyKeys(from defaults: UserDefaults) {
        for key in [LegacyKeys.latitude, LegacyKeys.longitude, LegacyKeys.name,
                    LegacyKeys.isManual, LegacyKeys.widgetData] {
            defaults.removeObject(forKey: key)
        }
    }
}
