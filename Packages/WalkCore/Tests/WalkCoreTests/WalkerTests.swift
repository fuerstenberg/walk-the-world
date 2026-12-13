import Testing
@testable import WalkCore

struct WalkerTests {
    func node(_ headings: Double..., at c: Coordinate = .init(lat: 0, lng: 0)) -> PanoNode {
        PanoNode(panoID: "n", coordinate: c, links: headings.map { PanoLink(panoID: "p\(Int($0))", heading: $0) }, description: nil)
    }

    @Test func waitsForTenMetres() {
        #expect(Walker(heading: 0, budgetM: 9.9).nextLink(at: node(0)) == nil)
        #expect(Walker(heading: 0, budgetM: 10).nextLink(at: node(0))?.panoID == "p0")
    }

    @Test func offersTurnsAtIntersection() {
        var w = Walker(heading: 0, budgetM: 10)
        let n = node(5, 90, 270, 180)
        let o = w.options(at: n)
        #expect(o[.straight]?.heading == 5)
        #expect(o[.right]?.heading == 90)
        #expect(o[.left]?.heading == 270)
        #expect(w.isIntersection(n))
        #expect(w.nextLink(at: n)?.heading == 5)
        w.pendingTurn = .left
        #expect(w.nextLink(at: n)?.heading == 270)
    }

    @Test func turnsAroundInDeadEnd() {
        let w = Walker(heading: 0, budgetM: 10)
        #expect(w.nextLink(at: node(180))?.heading == 180)
        #expect(!w.isIntersection(node(180)))
    }

    @Test func followsBendWithoutCallingItIntersection() {
        let w = Walker(heading: 0, budgetM: 10)
        #expect(w.nextLink(at: node(60, 180))?.heading == 60)
        #expect(!w.isIntersection(node(60, 180)))
    }

    @Test func impossibleTurnFallsBackToStraight() {
        var w = Walker(heading: 0, budgetM: 10)
        w.pendingTurn = .right
        #expect(w.nextLink(at: node(0, 270))?.heading == 0)
    }

    @Test func movingPaysRealDistanceAndClearsTurn() {
        var w = Walker(heading: 0, budgetM: 10)
        w.pendingTurn = .right
        let a = node(90)
        let b = node(90, at: .init(lat: 0, lng: 12 / 111_194.93))
        w.didMove(from: a, to: b, via: a.links[0])
        #expect(abs(w.budgetM + 2) < 0.05)
        #expect(w.pendingTurn == nil)
        #expect(w.heading == 90)
    }

    @Test func ignoresNegativeCreditAndEmptyNodes() {
        var w = Walker(heading: 0, budgetM: 20)
        w.credit(-5)
        #expect(w.budgetM == 20)
        #expect(w.nextLink(at: node()) == nil)
    }

    @Test func offlineBudgetIsKeptAndCaughtUp() {
        var w = Walker(heading: 90)
        w.credit(500)
        #expect(w.budgetM == 500)
        var here = node(90)
        var steps = 0
        while let link = w.nextLink(at: here), steps < 1000 {
            let next = node(90, at: .init(lat: 0, lng: here.coordinate.lng + 10 / 111_194.93))
            w.didMove(from: here, to: next, via: link)
            here = next
            steps += 1
        }
        #expect((49...50).contains(steps))
        #expect(w.budgetM < 10)
    }
}
