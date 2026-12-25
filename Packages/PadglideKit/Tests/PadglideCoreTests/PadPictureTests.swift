import CoreGraphics
import Foundation
import Testing
@testable import PadglideCore

struct PadPictureTests {
    /// 360 × 224 inside the padding.
    private let picture = PadPicture(size: CGSize(width: 372, height: 236))

    private func fields(_ count: Int) -> [Field] {
        (0..<count).map { _ in Field(action: ActionRef(id: ActionID(rawValue: "mute"), parameter: .none)) }
    }

    private func layer(top: Int = 0, bottom: Int = 0, left: Int = 0, right: Int = 0) -> Layer {
        Layer(
            modifiers: .command,
            top: fields(top), bottom: fields(bottom), left: fields(left), right: fields(right)
        )
    }

    private func middle(of edge: Edge, _ index: Int, in layer: Layer) -> CGPoint {
        let frame = picture.frame(of: edge, index: index, in: layer)
        return CGPoint(x: frame.midX, y: frame.midY)
    }

    // MARK: Fingers

    @Test func fingerInTheMiddleOfAFieldLiesInTheMiddleOfItsTile() {
        let layer = layer(top: 3, right: 1)
        let point = picture.point(atX: 0.5, y: 0.91, in: layer, edgeWidth: 0.18)
        let expected = middle(of: .top, 1, in: layer)
        #expect(abs(point.x - expected.x) < 0.001)
        #expect(abs(point.y - expected.y) < 0.001)
    }

    /// The right edge reaches from the bottom of the trackpad to the top edge, which has fields.
    @Test func fingerAtTheEndsOfASliderLiesAtTheEndsOfItsTile() {
        let layer = layer(top: 3, right: 1)
        let tile = picture.frame(of: .right, index: 0, in: layer)
        let upper = picture.point(atX: 0.91, y: 0.82, in: layer, edgeWidth: 0.18)
        let lower = picture.point(atX: 0.91, y: 0, in: layer, edgeWidth: 0.18)
        #expect(abs(upper.x - tile.midX) < 0.001)
        #expect(abs(upper.y - tile.minY) < 0.001)
        #expect(abs(lower.y - tile.maxY) < 0.001)
    }

    @Test func fingerOnTheSecondFieldOfASideLiesOnTheLowerTile() {
        let layer = layer(right: 2)
        let point = picture.point(atX: 0.91, y: 0.25, in: layer, edgeWidth: 0.18)
        let expected = middle(of: .right, 1, in: layer)
        #expect(abs(point.x - expected.x) < 0.001)
        #expect(abs(point.y - expected.y) < 0.001)
    }

    @Test func fingerAwayFromAllFieldsLiesInTheMiddleOfThePicture() {
        let point = picture.point(atX: 0.5, y: 0.5, in: layer(top: 3, right: 1), edgeWidth: 0.18)
        #expect(abs(point.x - 186) < 0.001)
        #expect(abs(point.y - 118) < 0.001)
    }

    /// 6 padding, 52 for the column and a gap of 5.
    @Test func fingerOnAnEdgeWithoutFieldsStaysBesideTheEdgeOfThePicture() {
        let point = picture.point(atX: 0, y: 0.5, in: layer(top: 3), edgeWidth: 0.18)
        #expect(abs(point.x - 63) < 0.001)
        #expect(abs(point.y - 118) < 0.001)
    }

    @Test func fingerHigherOnTheTrackpadLiesHigherInThePicture() {
        let layer = layer(top: 3)
        let high = picture.point(atX: 0.5, y: 0.7, in: layer, edgeWidth: 0.18)
        let low = picture.point(atX: 0.5, y: 0.3, in: layer, edgeWidth: 0.18)
        #expect(high.y < low.y)
    }

    // MARK: Frames

    @Test func fieldsFillTheirEdgeAsLongAsItShowsNoAddButton() {
        let layer = layer(top: 3, left: 1)
        // 360 - 2 gaps of 5 = 350
        #expect(picture.frame(of: .top, index: 0, in: layer) == CGRect(x: 6, y: 6, width: 350.0 / 3, height: 44))
        #expect(abs(picture.frame(of: .top, index: 2, in: layer).maxX - 366) < 0.001)
        #expect(picture.frame(of: .left, index: 0, in: layer) == CGRect(x: 6, y: 55, width: 52, height: 126))
    }

    private func adding(_ edge: Edge, atStart: Bool = false) -> PadPicture {
        PadPicture(size: picture.size, adding: PadPicture.AddPlace(edge: edge, atStart: atStart))
    }

    @Test func fieldsMakeRoomBehindThemForAnAddButtonAtTheEnd() {
        let layer = layer(top: 3, left: 1)
        // 360 - 34 - 3 gaps of 5 = 311
        #expect(adding(.top).frame(of: .top, index: 0, in: layer) == CGRect(x: 6, y: 6, width: 311.0 / 3, height: 44))
        #expect(abs(adding(.top).frame(of: .top, index: 2, in: layer).maxX - (366 - 34 - 5)) < 0.001)
        // The other edges stay as they are.
        #expect(adding(.top).frame(of: .left, index: 0, in: layer) == picture.frame(of: .left, index: 0, in: layer))
        #expect(adding(.left).frame(of: .left, index: 0, in: layer).maxY == 146)
    }

    @Test func fieldsMakeRoomBeforeThemForAnAddButtonAtTheStart() {
        let layer = layer(top: 3, left: 1)
        let first = adding(.top, atStart: true).frame(of: .top, index: 0, in: layer)
        #expect(first == CGRect(x: 6 + 34 + 5, y: 6, width: 311.0 / 3, height: 44))
        #expect(abs(adding(.top, atStart: true).frame(of: .top, index: 2, in: layer).maxX - 366) < 0.001)
        #expect(adding(.left, atStart: true).frame(of: .left, index: 0, in: layer) == CGRect(x: 6, y: 90, width: 52, height: 91))
    }

    @Test func fullEdgeMakesNoRoom() {
        let layer = layer(top: 6)
        for atStart in [false, true] {
            let adding = adding(.top, atStart: atStart)
            #expect(adding.frame(of: .top, index: 0, in: layer) == picture.frame(of: .top, index: 0, in: layer))
            #expect(adding.frame(of: .top, index: 5, in: layer) == picture.frame(of: .top, index: 5, in: layer))
        }
    }

    /// Where the "+" shows, a click is meant for it and not for the field that made room.
    @Test func whereTheAddButtonShowsThereIsNoField() {
        let layer = layer(top: 3)
        #expect(picture.field(at: CGPoint(x: 350, y: 20), in: layer) == layer.top[2].id)
        #expect(adding(.top).field(at: CGPoint(x: 350, y: 20), in: layer) == nil)
        #expect(picture.field(at: CGPoint(x: 20, y: 20), in: layer) == layer.top[0].id)
        #expect(adding(.top, atStart: true).field(at: CGPoint(x: 20, y: 20), in: layer) == nil)
    }

    /// During a drag no "+" shows, so the fields fill their edge.
    @Test func dropPlacesDoNotDependOnAnAddButton() {
        let layer = layer(top: 3, left: 1)
        for x in stride(from: 10.0, through: 360, by: 10) {
            let point = CGPoint(x: x, y: 20)
            let plain = picture.dropPlace(at: point, moving: layer.left[0].id, in: layer)
            #expect(adding(.top).dropPlace(at: point, moving: layer.left[0].id, in: layer) == plain)
            #expect(adding(.top, atStart: true).dropPlace(at: point, moving: layer.left[0].id, in: layer) == plain)
        }
        // The last of four places begins after three fields and three gaps: 6 + 3 × (345 / 4 + 5).
        #expect(picture.dropPlace(at: CGPoint(x: 279, y: 20), moving: layer.left[0].id, in: layer) == .free(.top, 2))
        #expect(picture.dropPlace(at: CGPoint(x: 281, y: 20), moving: layer.left[0].id, in: layer) == .free(.top, 3))
    }

    @Test func fullEdgeIsFilledByItsFields() {
        let layer = layer(bottom: 6, right: 2)
        #expect(abs(picture.frame(of: .bottom, index: 5, in: layer).maxX - 366) < 0.001)
        #expect(picture.frame(of: .bottom, index: 0, in: layer).minY == 186.0)
        let upper = picture.frame(of: .right, index: 0, in: layer)
        #expect(upper == CGRect(x: 314, y: 55, width: 52, height: 60.5))
        #expect(picture.frame(of: .right, index: 1, in: layer).maxY == 181)
    }

    @Test func addButtonLiesAtItsEndOfTheEdgeAndFillsAnEmptyOne() {
        let layer = layer(top: 3, left: 1, right: 2)
        typealias Place = PadPicture.AddPlace
        #expect(picture.addButtonFrame(at: Place(edge: .top), in: layer) == CGRect(x: 332, y: 6, width: 34, height: 44))
        #expect(picture.addButtonFrame(at: Place(edge: .top, atStart: true), in: layer) == CGRect(x: 6, y: 6, width: 34, height: 44))
        #expect(picture.addButtonFrame(at: Place(edge: .left), in: layer) == CGRect(x: 6, y: 151, width: 52, height: 30))
        #expect(picture.addButtonFrame(at: Place(edge: .left, atStart: true), in: layer) == CGRect(x: 6, y: 55, width: 52, height: 30))
        let wholeEdge = CGRect(x: 6, y: 186, width: 360, height: 44)
        #expect(picture.addButtonFrame(at: Place(edge: .bottom), in: layer) == wholeEdge)
        #expect(picture.addButtonFrame(at: Place(edge: .bottom, atStart: true), in: layer) == wholeEdge)
        #expect(picture.addButtonFrame(at: Place(edge: .right), in: layer) == .zero)
    }

    @Test func frameOfAMissingFieldIsEmpty() {
        #expect(picture.frame(of: .left, index: 0, in: layer()) == .zero)
    }

    @Test(arguments: Edge.allCases) func findsTheFieldUnderThePointer(edge: Edge) {
        let layer = layer(top: 6, bottom: 4, left: 2, right: 1)
        for (index, field) in layer[edge].enumerated() {
            #expect(picture.field(at: middle(of: edge, index, in: layer), in: layer) == field.id)
        }
        #expect(picture.field(at: CGPoint(x: 186, y: 118), in: layer) == nil)
    }

    // MARK: Dropping

    @Test func dropWithinAnEdgeTakesThePlaceUnderThePointer() {
        let layer = layer(top: 3)
        for index in 0..<3 {
            let place = picture.dropPlace(at: middle(of: .top, index, in: layer), moving: layer.top[0].id, in: layer)
            #expect(place == .free(.top, index))
        }
    }

    @Test func dropOnAnotherEdgeCountsTheFieldThatComes() {
        let layer = layer(top: 1, bottom: 2)
        let id = layer.top[0].id
        // Three fields then lie at the bottom, each about 104 wide.
        #expect(picture.dropPlace(at: CGPoint(x: 20, y: 210), moving: id, in: layer) == .free(.bottom, 0))
        #expect(picture.dropPlace(at: CGPoint(x: 170, y: 210), moving: id, in: layer) == .free(.bottom, 1))
        #expect(picture.dropPlace(at: CGPoint(x: 260, y: 210), moving: id, in: layer) == .free(.bottom, 2))
        // Over the "+".
        #expect(picture.dropPlace(at: CGPoint(x: 360, y: 210), moving: id, in: layer) == .free(.bottom, 2))
    }

    @Test func dropOnTheSidesCountsFromTheTop() {
        let layer = layer(top: 1, right: 1)
        let id = layer.top[0].id
        #expect(picture.dropPlace(at: CGPoint(x: 340, y: 60), moving: id, in: layer) == .free(.right, 0))
        #expect(picture.dropPlace(at: CGPoint(x: 340, y: 175), moving: id, in: layer) == .free(.right, 1))
        #expect(picture.dropPlace(at: CGPoint(x: 30, y: 175), moving: id, in: layer) == .free(.left, 0))
    }

    @Test func fullEdgeTakesNothingFromElsewhereButCanBeRearranged() {
        let layer = layer(top: 6, left: 1)
        let point = middle(of: .top, 4, in: layer)
        #expect(picture.dropPlace(at: point, moving: layer.left[0].id, in: layer) == .full(.top))
        #expect(picture.dropPlace(at: point, moving: layer.top[0].id, in: layer) == .free(.top, 4))
    }

    @Test func middleAndOutsideAreNoPlaces() {
        let layer = layer(top: 2)
        let id = layer.top[0].id
        #expect(picture.dropPlace(at: CGPoint(x: 186, y: 118), moving: id, in: layer) == nil)
        #expect(picture.dropPlace(at: CGPoint(x: 186, y: -40), moving: id, in: layer) == nil)
        // A little beside the picture still counts.
        #expect(picture.dropPlace(at: CGPoint(x: 10, y: -5), moving: id, in: layer) == .free(.top, 0))
    }

    // MARK: The pointer

    /// A new field goes to the end of the edge that the pointer is nearer to.
    @Test func pointerOverAnEdgeAsksForAFieldAtTheNearerEnd() {
        let layer = layer(top: 2, bottom: 1, left: 1, right: 1)
        typealias Place = PadPicture.AddPlace
        #expect(picture.addPlace(under: CGPoint(x: 100, y: 20), in: layer) == Place(edge: .top, atStart: true))
        #expect(picture.addPlace(under: CGPoint(x: 270, y: 20), in: layer) == Place(edge: .top))
        #expect(picture.addPlace(under: CGPoint(x: 100, y: 216), in: layer) == Place(edge: .bottom, atStart: true))
        #expect(picture.addPlace(under: CGPoint(x: 30, y: 80), in: layer) == Place(edge: .left, atStart: true))
        #expect(picture.addPlace(under: CGPoint(x: 30, y: 150), in: layer) == Place(edge: .left))
        #expect(picture.addPlace(under: CGPoint(x: 342, y: 150), in: layer) == Place(edge: .right))
    }

    /// It does not depend on the fields that are making room, so the "+" does not flicker.
    @Test func theNearerEndDoesNotDependOnAnAddButtonThatShows() {
        let layer = layer(top: 3)
        for x in stride(from: 10.0, through: 360, by: 10) {
            let point = CGPoint(x: x, y: 20)
            let plain = picture.addPlace(under: point, in: layer)
            #expect(adding(.top).addPlace(under: point, in: layer) == plain)
            #expect(adding(.top, atStart: true).addPlace(under: point, in: layer) == plain)
        }
    }

    @Test func emptyEdgeHasOnlyOnePlace() {
        let layer = layer(top: 2)
        #expect(picture.addPlace(under: CGPoint(x: 20, y: 216), in: layer) == PadPicture.AddPlace(edge: .bottom))
        #expect(picture.addPlace(under: CGPoint(x: 350, y: 216), in: layer) == PadPicture.AddPlace(edge: .bottom))
    }

    @Test func fullEdgeHasNoPlace() {
        #expect(picture.addPlace(under: CGPoint(x: 100, y: 20), in: layer(top: 6)) == nil)
    }

    /// As for a drop: the rows run through, the sides lie between them.
    @Test func cornersBelongToTheRows() {
        let layer = layer(top: 1, bottom: 1, left: 1, right: 1)
        #expect(picture.addPlace(under: CGPoint(x: 10, y: 10), in: layer)?.edge == .top)
        #expect(picture.addPlace(under: CGPoint(x: 362, y: 226), in: layer)?.edge == .bottom)
    }

    @Test func pointerOverTheMiddleOrBesideThePictureAsksForNothing() {
        let layer = layer(top: 1, right: 1)
        #expect(picture.addPlace(under: CGPoint(x: 186, y: 118), in: layer) == nil)
        // A drop still counts here, a pointer does not.
        #expect(picture.addPlace(under: CGPoint(x: 10, y: -5), in: layer) == nil)
        #expect(picture.addPlace(under: CGPoint(x: 380, y: 118), in: layer) == nil)
    }

    @Test func droppingLandsWhereThePlaceSays() throws {
        var layer = layer(top: 3, bottom: 2)
        let id = layer.top[1].id
        guard case let .free(edge, index) = picture.dropPlace(at: CGPoint(x: 170, y: 210), moving: id, in: layer) else {
            Issue.record("no place")
            return
        }
        let moved = layer.move(id, to: edge, at: index)
        #expect(moved)
        #expect(layer.bottom.map(\.id).firstIndex(of: id) == index)
        #expect(picture.frame(of: edge, index: index, in: layer).contains(CGPoint(x: 170, y: 210)))
    }

    // MARK: Refusing

    @Test func refusalShakesOnlyTheFieldsOfThatEdge() {
        let layer = layer(top: 6, left: 1, right: 2)
        var shakes = ShakeCounts()
        shakes.refuse(on: .top, in: layer)
        shakes.refuse(on: .top, in: layer)
        #expect(layer.top.map { shakes[$0.id] } == Array(repeating: 2, count: 6))
        #expect((layer.left + layer.right).allSatisfy { shakes[$0.id] == 0 })
    }

    /// Whatever changes the count makes a tile shake, so an accepted drop must not change any.
    @Test func dropOnAnEdgeThatRefusedBeforeShakesNothing() {
        var layer = layer(top: 6, left: 1)
        var shakes = ShakeCounts()
        shakes.refuse(on: .top, in: layer)
        let dragged = layer.left[0].id
        layer.remove(layer.top[0].id)
        let before = (layer.top + layer.left).map { [$0.id: shakes[$0.id]] }

        let moved = layer.move(dragged, to: .top, at: 5)
        #expect(moved)
        #expect(layer.top.map { [$0.id: shakes[$0.id]] } == before)
        #expect(shakes[dragged] == 0)
    }
}
