import CoreGraphics

/// Where the fields of a layer lie on the trackpad. Coordinates run from 0 to 1, the origin is at the bottom left.
public enum FieldLocator {
    /// The field at this place. Top and bottom win over left and right; an edge without fields does not count.
    public static func field(
        atX x: Double, y: Double, in layer: Layer, edgeWidth: Double
    ) -> (edge: Edge, index: Int, field: Field)? {
        let edge: Edge
        if isInBand(of: .top, x: x, y: y, edgeWidth: edgeWidth), !layer.top.isEmpty {
            edge = .top
        } else if isInBand(of: .bottom, x: x, y: y, edgeWidth: edgeWidth), !layer.bottom.isEmpty {
            edge = .bottom
        } else if isInBand(of: .left, x: x, y: y, edgeWidth: edgeWidth), !layer.left.isEmpty {
            edge = .left
        } else if isInBand(of: .right, x: x, y: y, edgeWidth: edgeWidth), !layer.right.isEmpty {
            edge = .right
        } else {
            return nil
        }

        let strip = strip(of: edge, in: layer, edgeWidth: edgeWidth)
        let fields = layer[edge]
        // Top and bottom count from the left, left and right from the top.
        let position = edge.isHorizontal ? (x - strip.minX) / strip.width : (strip.maxY - y) / strip.height
        let index = min(max(Int(position * Double(fields.count)), 0), fields.count - 1)
        return (edge, index, fields[index])
    }

    /// The field of the left or right edge that lies beside a corner which top or bottom takes:
    /// the first one beside a top corner, the last one beside a bottom corner.
    public static func fieldBesideCorner(
        atX x: Double, y: Double, in layer: Layer, edgeWidth: Double
    ) -> (edge: Edge, index: Int, field: Field)? {
        let isAtTop = isInBand(of: .top, x: x, y: y, edgeWidth: edgeWidth) && !layer.top.isEmpty
        let isAtBottom = isInBand(of: .bottom, x: x, y: y, edgeWidth: edgeWidth) && !layer.bottom.isEmpty
        guard isAtTop || isAtBottom,
              let edge = [Edge.left, .right].first(where: {
                  isInBand(of: $0, x: x, y: y, edgeWidth: edgeWidth) && !layer[$0].isEmpty
              })
        else { return nil }
        let fields = layer[edge]
        let index = isAtTop ? 0 : fields.count - 1
        return (edge, index, fields[index])
    }

    /// Whether the place is no farther from the edge than `edgeWidth`, corners included.
    static func isInBand(of edge: Edge, x: Double, y: Double, edgeWidth: Double) -> Bool {
        switch edge {
        case .top: y >= 1 - edgeWidth
        case .bottom: y <= edgeWidth
        case .left: x <= edgeWidth
        case .right: x >= 1 - edgeWidth
        }
    }

    /// The rectangle of a field, `.zero` if the edge has no field with this index.
    public static func rect(of edge: Edge, index: Int, in layer: Layer, edgeWidth: Double) -> CGRect {
        let fields = layer[edge]
        guard fields.indices.contains(index) else { return .zero }
        let strip = strip(of: edge, in: layer, edgeWidth: edgeWidth)
        if edge.isHorizontal {
            let width = strip.width / Double(fields.count)
            return CGRect(x: strip.minX + Double(index) * width, y: strip.minY, width: width, height: strip.height)
        } else {
            let height = strip.height / Double(fields.count)
            return CGRect(x: strip.minX, y: strip.maxY - Double(index + 1) * height, width: strip.width, height: height)
        }
    }

    /// Top and bottom span the whole width. Left and right lie between them and reach into a corner
    /// when the edge there has no fields.
    private static func strip(of edge: Edge, in layer: Layer, edgeWidth: Double) -> CGRect {
        let lowerEnd = layer.bottom.isEmpty ? 0 : edgeWidth
        let upperEnd = layer.top.isEmpty ? 1 : 1 - edgeWidth
        return switch edge {
        case .top: CGRect(x: 0, y: 1 - edgeWidth, width: 1, height: edgeWidth)
        case .bottom: CGRect(x: 0, y: 0, width: 1, height: edgeWidth)
        case .left: CGRect(x: 0, y: lowerEnd, width: edgeWidth, height: upperEnd - lowerEnd)
        case .right: CGRect(x: 1 - edgeWidth, y: lowerEnd, width: edgeWidth, height: upperEnd - lowerEnd)
        }
    }
}
