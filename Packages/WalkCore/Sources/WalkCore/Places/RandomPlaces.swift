import Foundation

public struct Place: Codable, Equatable, Sendable {
    public var name, country, continent: String
    public var coordinate: Coordinate
}

public enum RandomPlaces {
    public static let all: [Place] = {
        guard let url = Bundle.module.url(forResource: "places", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let places = try? JSONDecoder().decode([Place].self, from: data) else { return [] }
        return places
    }()

    public static func pick(using rng: inout some RandomNumberGenerator, excluding: Set<String> = []) -> Place? {
        all.filter { !excluding.contains($0.name) }.randomElement(using: &rng)
    }
}
