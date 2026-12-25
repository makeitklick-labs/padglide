import Foundation

/// Everything the user can set up.
public struct Config: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var isEnabled: Bool
    public var layers: [Layer]
    public var edgeWidth: Double
    public var showsHUD: Bool
    public var hapticsEnabled: Bool

    public init(
        version: Int = Config.currentVersion,
        isEnabled: Bool = true,
        layers: [Layer],
        edgeWidth: Double = Thresholds.standard.defaultEdgeWidth,
        showsHUD: Bool = true,
        hapticsEnabled: Bool = true
    ) {
        self.version = version
        self.isEnabled = isEnabled
        self.layers = layers
        self.edgeWidth = edgeWidth
        self.showsHUD = showsHUD
        self.hapticsEnabled = hapticsEnabled
    }

    /// The setup of the first start: music keys on top, brightness left, volume right, all with ⌘.
    public static let standard: Config = {
        func field(_ id: String) -> Field {
            Field(action: ActionRef(id: ActionID(rawValue: id), parameter: .none))
        }
        return Config(layers: [
            Layer(
                modifiers: [.command],
                top: [field("previousTrack"), field("playPause"), field("nextTrack")],
                left: [field("brightness")],
                right: [field("volume")]
            )
        ])
    }()

    /// The layer for exactly these modifiers.
    public func layer(for modifiers: ModifierSet) -> Layer? {
        layers.first { $0.modifiers == modifiers }
    }

    public func field(_ id: UUID) -> (layer: Layer, edge: Edge, index: Int, field: Field)? {
        for layer in layers {
            for edge in Edge.allCases {
                if let index = layer[edge].firstIndex(where: { $0.id == id }) {
                    return (layer, edge, index, layer[edge][index])
                }
            }
        }
        return nil
    }
}
