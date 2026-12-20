import Foundation
import CoreLocation
import Combine

/// Finds and stores the user's location (GPS or a searched place).
final class LocationManager: NSObject, ObservableObject {
    private let manager = CLLocationManager()
    private let geocoder = CLGeocoder()

    @Published private(set) var location: SavedLocation?
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    var hasLocation: Bool {
        location != nil
    }

    override init() {
        super.init()
        location = LocationStore.load()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        authorizationStatus = manager.authorizationStatus
        backfillTimeZoneIfNeeded()
    }

    // MARK: - Public

    func requestLocationPermission() {
        manager.requestWhenInUseAuthorization()
    }

    func requestCurrentLocation() {
        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            requestLocationPermission()
            return
        }
        isLoading = true
        errorMessage = nil
        manager.requestLocation()
    }

    @MainActor
    func setManualLocation(from address: String) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            guard let placemark = try await geocoder.geocodeAddressString(address).first,
                  let coordinate = placemark.location?.coordinate else {
                errorMessage = "Could not find location for \"\(address)\""
                return
            }
            update(SavedLocation(
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                name: Self.name(for: placemark, coordinate: coordinate),
                timeZoneIdentifier: placemark.timeZone?.identifier,
                isManual: true
            ))
        } catch {
            errorMessage = "Geocoding failed: \(error.localizedDescription)"
        }
    }

    func clearLocation() {
        location = nil
        LocationStore.clear()
    }

    // MARK: - Private

    private func update(_ newLocation: SavedLocation) {
        location = newLocation
        LocationStore.save(newLocation)
    }

    /// Looks up a name and time zone for GPS coordinates.
    private func reverseGeocode(_ clLocation: CLLocation) {
        geocoder.reverseGeocodeLocation(clLocation) { [weak self] placemarks, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isLoading = false
                let coordinate = clLocation.coordinate
                let placemark = placemarks?.first
                if error != nil {
                    self.errorMessage = "Could not determine location name"
                }
                self.update(SavedLocation(
                    latitude: coordinate.latitude,
                    longitude: coordinate.longitude,
                    name: placemark.map { Self.name(for: $0, coordinate: coordinate) } ?? Self.coordinateName(coordinate),
                    // A GPS fix is where the device is, so its zone is a safe fallback.
                    timeZoneIdentifier: placemark?.timeZone?.identifier ?? TimeZone.current.identifier,
                    isManual: false
                ))
            }
        }
    }

    /// Locations saved by older versions have no time zone. GPS locations take
    /// the device's zone; searched places are looked up again.
    private func backfillTimeZoneIfNeeded() {
        guard var saved = location, saved.timeZoneIdentifier == nil else { return }

        guard saved.isManual else {
            saved.timeZoneIdentifier = TimeZone.current.identifier
            update(saved)
            return
        }

        let clLocation = CLLocation(latitude: saved.latitude, longitude: saved.longitude)
        geocoder.reverseGeocodeLocation(clLocation) { [weak self] placemarks, _ in
            guard let zone = placemarks?.first?.timeZone else { return }
            DispatchQueue.main.async {
                guard let self, var current = self.location,
                      current.latitude == saved.latitude, current.longitude == saved.longitude else { return }
                current.timeZoneIdentifier = zone.identifier
                self.update(current)
            }
        }
    }

    private static func name(for placemark: CLPlacemark, coordinate: CLLocationCoordinate2D) -> String {
        switch (placemark.locality, placemark.administrativeArea) {
        case let (city?, state?): return "\(city), \(state)"
        case let (city?, nil): return city
        case let (nil, area?): return area
        default: return coordinateName(coordinate)
        }
    }

    private static func coordinateName(_ coordinate: CLLocationCoordinate2D) -> String {
        String(format: "%.2f°, %.2f°", coordinate.latitude, coordinate.longitude)
    }
}

// MARK: - CLLocationManagerDelegate

extension LocationManager: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else {
            isLoading = false
            return
        }
        reverseGeocode(latest)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        isLoading = false
        switch (error as? CLError)?.code {
        case .denied?:
            errorMessage = "Location access denied. Please enable in Settings or enter your location manually."
        case .locationUnknown?:
            errorMessage = "Unable to determine location. Please try again or enter manually."
        default:
            errorMessage = "Location error: \(error.localizedDescription)"
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus

        switch authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            if location == nil {
                requestCurrentLocation()
            }
        case .denied, .restricted:
            if location == nil {
                errorMessage = "Location access denied. Please enter your location manually."
            }
        default:
            break
        }
    }
}
