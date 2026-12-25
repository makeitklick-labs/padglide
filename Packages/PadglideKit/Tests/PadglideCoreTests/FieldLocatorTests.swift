import CoreGraphics
import Testing
@testable import PadglideCore

struct FieldLocatorTests {
    private let standard = Config.standard.layers[0]

    private func fields(_ count: Int) -> [Field] {
        (0..<count).map { _ in Field(action: ActionRef(id: ActionID(rawValue: "mute"), parameter: .none)) }
    }

    private func locate(_ x: Double, _ y: Double, in layer: Layer, edgeWidth: Double = 0.18) -> String? {
        guard let hit = FieldLocator.field(atX: x, y: y, in: layer, edgeWidth: edgeWidth) else { return nil }
        #expect(hit.field == layer[hit.edge][hit.index])
        return "\(hit.edge) \(hit.index)"
    }

    private func isClose(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 1e-9 && abs(a.minY - b.minY) < 1e-9
            && abs(a.width - b.width) < 1e-9 && abs(a.height - b.height) < 1e-9
    }

    @Test func topIsSplitInThree() {
        #expect(locate(0.1, 0.95, in: standard) == "top 0")
        #expect(locate(0.5, 0.95, in: standard) == "top 1")
        #expect(locate(0.9, 0.95, in: standard) == "top 2")
    }

    @Test func sixFieldsOnTop() {
        let layer = Layer(modifiers: [.command], top: fields(6))
        #expect(locate(0.42, 0.95, in: layer) == "top 2")
        #expect(locate(0.99, 0.95, in: layer) == "top 5")
    }

    @Test func topWinsTheCorner() {
        #expect(locate(0.05, 0.95, in: standard) == "top 0")
    }

    @Test func bottomWinsTheCorner() {
        let layer = Layer(modifiers: [.command], bottom: fields(1), left: fields(1))
        #expect(locate(0.05, 0.05, in: layer) == "bottom 0")
    }

    private func besideCorner(_ x: Double, _ y: Double, in layer: Layer) -> String? {
        guard let hit = FieldLocator.fieldBesideCorner(atX: x, y: y, in: layer, edgeWidth: 0.18) else { return nil }
        #expect(hit.field == layer[hit.edge][hit.index])
        return "\(hit.edge) \(hit.index)"
    }

    @Test func besideATopCornerLiesTheFirstFieldOfTheSide() {
        #expect(besideCorner(0.05, 0.95, in: standard) == "left 0")
        #expect(besideCorner(0.95, 0.95, in: standard) == "right 0")
    }

    @Test func besideABottomCornerLiesTheLastFieldOfTheSide() {
        let layer = Layer(modifiers: [.command], bottom: fields(1), left: fields(2))
        #expect(besideCorner(0.05, 0.05, in: layer) == "left 1")
    }

    @Test func nothingLiesBesideAPlaceThatIsNoCorner() {
        #expect(besideCorner(0.05, 0.5, in: standard) == nil)
        #expect(besideCorner(0.5, 0.95, in: standard) == nil)
        #expect(besideCorner(0.5, 0.5, in: standard) == nil)
    }

    /// Where top or bottom has no fields, the corner is the side edge's own.
    @Test func nothingLiesBesideACornerThatTheSideEdgeHasAnyway() {
        #expect(besideCorner(0.05, 0.05, in: standard) == nil)
    }

    @Test func nothingLiesBesideACornerWithAnEmptySide() {
        let layer = Layer(modifiers: [.command], top: fields(3))
        #expect(besideCorner(0.05, 0.95, in: layer) == nil)
    }

    @Test func sideEdgeReachesCornerWhenBottomIsEmpty() {
        #expect(locate(0.05, 0.05, in: standard) == "left 0")
    }

    @Test func sideEdgeReachesCornerWhenTopIsEmpty() {
        let layer = Layer(modifiers: [.command], right: fields(2))
        #expect(locate(0.95, 0.95, in: layer) == "right 0")
    }

    @Test func twoFieldsOnLeftCountFromTop() {
        var layer = standard
        layer.left = fields(2)
        #expect(locate(0.05, 0.6, in: layer) == "left 0")
        #expect(locate(0.05, 0.3, in: layer) == "left 1")
    }

    @Test func emptyEdgeIsNoField() {
        #expect(locate(0.5, 0.05, in: standard) == nil)
    }

    @Test func centerIsNoField() {
        #expect(locate(0.5, 0.5, in: standard) == nil)
    }

    @Test func edgeWidthIsRespected() {
        #expect(locate(0.15, 0.5, in: standard, edgeWidth: 0.10) == nil)
        #expect(locate(0.15, 0.5, in: standard, edgeWidth: 0.18) == "left 0")
    }

    /// The sensor reports values at and slightly beyond the ends.
    @Test func outermostPointsBelongToTheOuterFields() {
        #expect(locate(0, 1, in: standard) == "top 0")
        #expect(locate(1, 1, in: standard) == "top 2")
        #expect(locate(1.01, 1.01, in: standard) == "top 2")
        #expect(locate(-0.01, -0.01, in: standard) == "left 0")
        #expect(locate(1, 0, in: standard) == "right 0")
    }

    @Test func rectsTileTheEdgeWithoutGaps() {
        let rects = (0..<3).map { FieldLocator.rect(of: .top, index: $0, in: standard, edgeWidth: 0.18) }
        #expect(isClose(rects.reduce(.null) { $0.union($1) }, CGRect(x: 0, y: 0.82, width: 1, height: 0.18)))
        #expect(abs(rects[0].maxX - rects[1].minX) < 1e-9)
        #expect(abs(rects[1].maxX - rects[2].minX) < 1e-9)
    }

    @Test func sideRectsLieBetweenTopAndBottom() {
        let layer = Layer(modifiers: [.command], top: fields(1), bottom: fields(1), right: fields(2))
        let upper = FieldLocator.rect(of: .right, index: 0, in: layer, edgeWidth: 0.2)
        let lower = FieldLocator.rect(of: .right, index: 1, in: layer, edgeWidth: 0.2)
        #expect(isClose(upper, CGRect(x: 0.8, y: 0.5, width: 0.2, height: 0.3)))
        #expect(isClose(lower, CGRect(x: 0.8, y: 0.2, width: 0.2, height: 0.3)))
    }

    /// The picture of the trackpad and the recognition have to agree.
    @Test func rectCentersAreLocatedAsTheirField() {
        let layer = Layer(
            modifiers: [.command], top: fields(6), bottom: fields(4), left: fields(2), right: fields(1)
        )
        for edge in Edge.allCases {
            for index in layer[edge].indices {
                let rect = FieldLocator.rect(of: edge, index: index, in: layer, edgeWidth: 0.18)
                #expect(locate(rect.midX, rect.midY, in: layer) == "\(edge) \(index)")
            }
        }
    }

    @Test func rectOfMissingFieldIsZero() {
        #expect(FieldLocator.rect(of: .bottom, index: 0, in: standard, edgeWidth: 0.18) == .zero)
        #expect(FieldLocator.rect(of: .top, index: 3, in: standard, edgeWidth: 0.18) == .zero)
    }
}
