import Foundation

public struct PanoLink: Codable, Equatable, Sendable {
    public var panoID: String
    public var heading: Double
    public init(panoID: String, heading: Double) { self.panoID = panoID; self.heading = heading }
}

public struct PanoNode: Codable, Equatable, Sendable {
    public var panoID: String
    public var coordinate: Coordinate
    public var links: [PanoLink]
    public var description: String?
    public init(panoID: String, coordinate: Coordinate, links: [PanoLink], description: String?) {
        self.panoID = panoID; self.coordinate = coordinate; self.links = links; self.description = description
    }
}

public enum Turn: String, Sendable, CaseIterable { case left, straight, right }

/// Wandelt gelaufene Meter in Schritte von Straßenbild zu Straßenbild um.
public struct Walker: Sendable {
    public static let nominalStepM = 10.0
    public static let forwardConeDeg = 100.0
    public static let straightToleranceDeg = 30.0

    public private(set) var heading: Double
    /// Gelaufene, aber noch nicht „verbrauchte“ Meter. Darf nach einem großen Schritt negativ sein.
    public private(set) var budgetM: Double
    public var pendingTurn: Turn?

    public init(heading: Double, budgetM: Double = 0) {
        self.heading = heading
        self.budgetM = budgetM
    }

    public mutating func credit(_ meters: Double) {
        if meters > 0 { budgetM += meters }
    }

    private func delta(_ link: PanoLink) -> Double { Geo.headingDelta(from: heading, to: link.heading) }

    private func closest(_ links: [PanoLink]) -> PanoLink? {
        links.min { abs(delta($0)) < abs(delta($1)) }
    }

    public func options(at node: PanoNode) -> [Turn: PanoLink] {
        let forward = node.links.filter { abs(delta($0)) <= Self.forwardConeDeg }
        var result: [Turn: PanoLink] = [:]
        result[.straight] = closest(forward.filter { abs(delta($0)) <= Self.straightToleranceDeg })
        result[.left] = closest(forward.filter { delta($0) < -Self.straightToleranceDeg })
        result[.right] = closest(forward.filter { delta($0) > Self.straightToleranceDeg })
        return result
    }

    public func isIntersection(_ node: PanoNode) -> Bool { options(at: node).count >= 2 }

    public func nextLink(at node: PanoNode) -> PanoLink? {
        guard budgetM >= Self.nominalStepM else { return nil }
        let options = options(at: node)
        if let pendingTurn, let link = options[pendingTurn] { return link }
        // Ohne Geradeaus-Option folgt man der Kurve; ohne Weg nach vorn wird umgedreht.
        return options[.straight] ?? closest(node.links)
    }

    public mutating func didMove(from: PanoNode, to: PanoNode, via: PanoLink) {
        budgetM -= Geo.distance(from.coordinate, to.coordinate)
        heading = via.heading
        pendingTurn = nil
    }
}
