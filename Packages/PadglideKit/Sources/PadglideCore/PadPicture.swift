import CoreGraphics
import Foundation

/// The picture of the trackpad on which the user arranges the fields: where the tiles lie and where a dragged one
/// would land. Lengths in points, the origin is at the top left.
///
/// The picture shows the arrangement and not the real proportions; those are the business of `FieldLocator`.
public struct PadPicture: Sendable {
    private static let padding = 6.0
    private static let gap = 5.0
    /// Height of the top and the bottom edge.
    private static let rowHeight = 44.0
    /// Width of the left and the right edge.
    private static let columnWidth = 52.0
    /// How far beside the picture a dragged field still counts as being over it.
    private static let tolerance = 12.0

    /// Where a "+" puts a new field: behind the last field of an edge, or before the first one.
    public struct AddPlace: Hashable, Sendable {
        public let edge: Edge
        public let atStart: Bool

        public init(edge: Edge, atStart: Bool = false) {
            self.edge = edge
            self.atStart = atStart
        }
    }

    public let size: CGSize
    /// The "+" that shows right now, because the pointer is near it. The fields of its edge make room for it; on
    /// every other edge the fields fill the whole length.
    public let adding: AddPlace?

    public init(size: CGSize, adding: AddPlace? = nil) {
        self.size = size
        self.adding = adding
    }

    /// Length of the "+" behind the fields of an edge.
    private static func addButtonLength(on edge: Edge) -> Double {
        edge.isHorizontal ? 34 : 30
    }

    /// Where a dragged field would land.
    public enum DropPlace: Equatable, Sendable {
        /// `index` is the one the field will have.
        case free(Edge, Int)
        case full(Edge)
    }

    /// The tile of a field, `.zero` if the edge has no field with this index.
    public func frame(of edge: Edge, index: Int, in layer: Layer) -> CGRect {
        guard layer[edge].indices.contains(index) else { return .zero }
        let strip = strip(of: edge)
        let makesRoom = edge == adding?.edge && layer.canAdd(to: edge)
        let length = tileLength(on: edge, fieldCount: layer[edge].count, makingRoom: makesRoom)
        let lead = makesRoom && adding?.atStart == true ? Self.addButtonLength(on: edge) + Self.gap : 0
        let offset = lead + Double(index) * (length + Self.gap)
        return edge.isHorizontal
            ? CGRect(x: strip.minX + offset, y: strip.minY, width: length, height: strip.height)
            : CGRect(x: strip.minX, y: strip.minY + offset, width: strip.width, height: length)
    }

    /// The "+" at one end of an edge. On an edge without fields it takes the whole length, on a full one there is
    /// none. The picture shows only the one that is `adding`, for which the fields make room.
    public func addButtonFrame(at place: AddPlace, in layer: Layer) -> CGRect {
        let edge = place.edge
        guard layer.canAdd(to: edge) else { return .zero }
        var frame = strip(of: edge)
        guard !layer[edge].isEmpty else { return frame }
        let length = Self.addButtonLength(on: edge)
        if edge.isHorizontal {
            if !place.atStart { frame.origin.x = frame.maxX - length }
            frame.size.width = length
        } else {
            if !place.atStart { frame.origin.y = frame.maxY - length }
            frame.size.height = length
        }
        return frame
    }

    public func field(at point: CGPoint, in layer: Layer) -> UUID? {
        for edge in Edge.allCases {
            for (index, field) in layer[edge].enumerated()
            where frame(of: edge, index: index, in: layer).contains(point) {
                return field.id
            }
        }
        return nil
    }

    /// `nil` over the middle and outside of the picture.
    ///
    /// Depends only on the pointer and on the arrangement before the drag, not on the tiles that are making way,
    /// so the place does not flicker. No "+" shows during a drag, so the places fill the whole edge.
    public func dropPlace(at point: CGPoint, moving id: UUID, in layer: Layer) -> DropPlace? {
        guard let edge = edge(at: point) else { return nil }
        let staysOnEdge = layer[edge].contains { $0.id == id }
        guard staysOnEdge || layer.canAdd(to: edge) else { return .full(edge) }

        let fieldCount = layer[edge].count + (staysOnEdge ? 0 : 1)
        let strip = strip(of: edge)
        let position = edge.isHorizontal ? point.x - strip.minX : point.y - strip.minY
        let index = Int(position / (tileLength(on: edge, fieldCount: fieldCount, makingRoom: false) + Self.gap))
        return .free(edge, min(max(index, 0), fieldCount - 1))
    }

    /// Where a finger on the trackpad lies in the picture. `x` and `y` run from 0 to 1 from the bottom left, as the
    /// trackpad reports them.
    ///
    /// A finger in a field lies at the same place of that field's tile. Any other finger lies between the edges of
    /// the picture, as far along as it is between the edges of the trackpad.
    public func point(atX x: Double, y: Double, in layer: Layer, edgeWidth: Double) -> CGPoint {
        let real: CGRect
        let shown: CGRect
        if let (edge, index, _) = FieldLocator.field(atX: x, y: y, in: layer, edgeWidth: edgeWidth) {
            real = FieldLocator.rect(of: edge, index: index, in: layer, edgeWidth: edgeWidth)
            shown = frame(of: edge, index: index, in: layer)
        } else {
            real = CGRect(x: edgeWidth, y: edgeWidth, width: 1 - 2 * edgeWidth, height: 1 - 2 * edgeWidth)
            shown = CGRect(origin: .zero, size: size)
                .insetBy(dx: Self.padding + Self.columnWidth + Self.gap, dy: Self.padding + Self.rowHeight + Self.gap)
        }
        let across = min(max((x - real.minX) / real.width, 0), 1)
        let up = min(max((y - real.minY) / real.height, 0), 1)
        return CGPoint(x: shown.minX + across * shown.width, y: shown.maxY - up * shown.height)
    }

    /// The "+" that a pointer at this point asks for: at the end of its edge that it is nearer to. An edge without
    /// fields has one place only. `nil` over the middle, over a full edge and beside the picture.
    ///
    /// Depends only on the pointer, not on the fields that are making room, so the "+" does not flicker.
    public func addPlace(under point: CGPoint, in layer: Layer) -> AddPlace? {
        guard CGRect(origin: .zero, size: size).contains(point), let edge = edge(at: point),
              layer.canAdd(to: edge) else { return nil }
        let strip = strip(of: edge)
        let isNearStart = edge.isHorizontal ? point.x < strip.midX : point.y < strip.midY
        return AddPlace(edge: edge, atStart: isNearStart && !layer[edge].isEmpty)
    }

    private func edge(at point: CGPoint) -> Edge? {
        let picture = CGRect(origin: .zero, size: size)
        guard picture.insetBy(dx: -Self.tolerance, dy: -Self.tolerance).contains(point) else { return nil }
        let row = Self.padding + Self.rowHeight + Self.gap / 2
        let column = Self.padding + Self.columnWidth + Self.gap / 2
        if point.y <= row { return .top }
        if point.y >= size.height - row { return .bottom }
        if point.x <= column { return .left }
        if point.x >= size.width - column { return .right }
        return nil
    }

    private func strip(of edge: Edge) -> CGRect {
        let area = CGRect(origin: .zero, size: size).insetBy(dx: Self.padding, dy: Self.padding)
        let sides = area.insetBy(dx: 0, dy: Self.rowHeight + Self.gap)
        return switch edge {
        case .top: CGRect(x: area.minX, y: area.minY, width: area.width, height: Self.rowHeight)
        case .bottom: CGRect(x: area.minX, y: area.maxY - Self.rowHeight, width: area.width, height: Self.rowHeight)
        case .left: CGRect(x: area.minX, y: sides.minY, width: Self.columnWidth, height: sides.height)
        case .right:
            CGRect(x: area.maxX - Self.columnWidth, y: sides.minY, width: Self.columnWidth, height: sides.height)
        }
    }

    /// All fields of an edge are equally long. Where they make room, the "+" takes its share as long as another
    /// field fits.
    private func tileLength(on edge: Edge, fieldCount: Int, makingRoom: Bool) -> Double {
        let strip = strip(of: edge)
        let length = edge.isHorizontal ? strip.width : strip.height
        let addButton = makingRoom && fieldCount < edge.maxFields ? Self.addButtonLength(on: edge) + Self.gap : 0
        return (length - addButton - Double(fieldCount - 1) * Self.gap) / Double(fieldCount)
    }
}

/// How often each field has shaken because its edge refused another one.
///
/// Counted by field and not by edge: a field that is dropped on an edge must not take over what happened there before.
public struct ShakeCounts: Equatable, Sendable {
    private var counts: [UUID: Int] = [:]

    public init() {}

    public subscript(id: UUID) -> Int { counts[id] ?? 0 }

    public mutating func refuse(on edge: Edge, in layer: Layer) {
        for field in layer[edge] { counts[field.id, default: 0] += 1 }
    }
}
