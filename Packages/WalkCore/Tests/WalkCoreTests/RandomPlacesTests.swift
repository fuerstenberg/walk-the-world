import Testing
@testable import WalkCore

struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 { state = state &* 6364136223846793005 &+ 1442695040888963407; return state }
}

struct RandomPlacesTests {
    @Test func listIsLargeValidAndWorldwide() {
        let all = RandomPlaces.all
        #expect(all.count >= 200)
        #expect(all.allSatisfy { (-90...90).contains($0.coordinate.lat) && (-180...180).contains($0.coordinate.lng) })
        #expect(Set(all.map(\.name)).count == all.count)
        #expect(Set(all.map(\.continent)).count >= 6)
    }

    @Test func pickHonoursExclusionsAndSeed() {
        var rng = SeededRNG(state: 7), same = SeededRNG(state: 7)
        let a = RandomPlaces.pick(using: &rng)
        #expect(a != nil && a == RandomPlaces.pick(using: &same))
        #expect(RandomPlaces.pick(using: &rng, excluding: Set(RandomPlaces.all.map(\.name))) == nil)
    }
}
