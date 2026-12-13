import CoreLocation
import WalkCore

enum Country {
    /// Deutscher Name des Landes an diesem Punkt, abgefragt bei Apple; `nil` ohne Verbindung oder auf offener See.
    static func name(at c: Coordinate) async -> String? {
        let place = try? await CLGeocoder().reverseGeocodeLocation(
            CLLocation(latitude: c.lat, longitude: c.lng), preferredLocale: Locale(identifier: "de_DE")).first
        // Kurz wie in der Liste der Zufallsorte.
        return place?.isoCountryCode == "US" ? "USA" : place?.country
    }
}
