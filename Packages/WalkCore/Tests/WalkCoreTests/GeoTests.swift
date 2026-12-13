import Testing
@testable import WalkCore

@Test func distanceOfHundredMetres() {
    #expect(abs(Geo.distance(.init(lat: 50.9747, lng: 10.3193), .init(lat: 50.9756, lng: 10.3193)) - 100) < 1)
}

@Test func headingDeltaTakesShortWay() {
    #expect(Geo.headingDelta(from: 350, to: 10) == 20)
    #expect(Geo.headingDelta(from: 10, to: 350) == -20)
    #expect(Geo.headingDelta(from: 0, to: 180) == 180)
    #expect(Geo.headingDelta(from: 180, to: 0) == 180)
}
