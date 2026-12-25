import PadglideActions
import PadglideCore
import SwiftUI

/// The picture of the trackpad: a tile for every field at its edge. The fields fill their edge, and make room for a
/// "+" at the end of an edge that the pointer is near.
struct TrackpadView: View {
    let layer: Layer
    @Binding var selection: UUID?
    /// What the fingers do, while the modifier keys of this layer are held.
    let live: LiveInput?
    let edgeWidth: Double
    let onAdd: (PadPicture.AddPlace) -> Void
    let onMove: (UUID, PadEdge, Int) -> Void

    @State private var drag: TileDrag?
    /// The "+" the pointer is near. Only this one shows, and not during a drag.
    @State private var pointed: PadPicture.AddPlace?
    /// The "+" that has the keyboard focus shows as well.
    @State private var focused: PadPicture.AddPlace?
    @State private var shakes = ShakeCounts()
    /// Also goes back to `false` when the system takes the drag away.
    @GestureState private var isDragging = false
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        GeometryReader { proxy in
            let picture = PadPicture(size: proxy.size, adding: drag == nil ? pointed ?? focused : nil)
            PadArrangement(
                layer: shownLayer, selection: $selection, picture: picture, drag: drag, shakes: shakes, live: live,
                onAdd: onAdd,
                onFocus: { place, isFocused in
                    withAnimation(.arranging(reducesMotion)) {
                        if isFocused { focused = place } else if focused == place { focused = nil }
                    }
                }
            )
            .id(arrangement)
            .transition(.crossfade)
            .contentShape(Rectangle())
            .highPriorityGesture(dragging(in: picture))
            .onContinuousHover { phase in
                var place: PadPicture.AddPlace?
                if case let .active(point) = phase { place = picture.addPlace(under: point, in: layer) }
                guard place != pointed else { return }
                withAnimation(.arranging(reducesMotion)) { pointed = place }
            }
            if let live, drag == nil {
                PadFingers(live: live, picture: picture, layer: layer, edgeWidth: edgeWidth)
            }
        }
        .frame(height: 236)
        .padSurface()
        .onChange(of: isDragging) {
            if !isDragging, drag != nil { withAnimation(.arranging(reducesMotion)) { drag = nil } }
        }
    }

    /// While a field is dragged, the others already make way for it.
    private var shownLayer: Layer {
        var shown = layer
        if let drag, case let .free(edge, index) = drag.place { shown.move(drag.id, to: edge, at: index) }
        return shown
    }

    /// Views with another identity are not moved but faded. That is right for another layer, and for every
    /// change if the user wants less motion. During a drag the identity stays, because another one would end it.
    private var arrangement: [UUID] {
        guard reducesMotion else { return [layer.id] }
        return PadEdge.allCases.reduce(into: [layer.id]) { ids, edge in
            // The layer's own identifier separates the edges.
            ids += layer[edge].map(\.id) + [layer.id]
        }
    }

    /// Not the system's drag and drop: that does not tell where the pointer is before the drop, nor that a drag
    /// ended elsewhere, so neither the gap nor the way back would work.
    private func dragging(in picture: PadPicture) -> some Gesture {
        DragGesture(minimumDistance: 4)
            .updating($isDragging) { _, isDragging, _ in isDragging = true }
            .onChanged { value in
                if drag == nil {
                    guard let id = picture.field(at: value.startLocation, in: layer),
                          let (edge, index) = layer.location(of: id) else { return }
                    drag = TileDrag(id: id, start: picture.frame(of: edge, index: index, in: layer))
                    // The pointer is not followed during a drag. Where it is afterwards shows when it moves again.
                    withAnimation(.arranging(reducesMotion)) { pointed = nil }
                }
                follow(value, in: picture)
            }
            .onEnded { _ in
                guard let ended = drag else { return }
                withAnimation(.arranging(reducesMotion)) {
                    drag = nil
                    if case let .free(edge, index) = ended.place { onMove(ended.id, edge, index) }
                }
            }
    }

    private func follow(_ value: DragGesture.Value, in picture: PadPicture) {
        guard let current = drag else { return }
        drag?.translation = value.translation
        let place = picture.dropPlace(at: value.location, moving: current.id, in: layer)
        guard place != current.place else { return }
        withAnimation(.arranging(reducesMotion)) { drag?.place = place }
        if case let .full(edge) = place, !reducesMotion {
            withAnimation(.linear(duration: 0.35)) { shakes.refuse(on: edge, in: layer) }
        }
    }
}

/// A field on its way with the pointer.
private struct TileDrag: Equatable {
    let id: UUID
    /// Where the tile was picked up.
    let start: CGRect
    var translation = CGSize.zero
    var place: PadPicture.DropPlace?

    var frame: CGRect { start.offsetBy(dx: translation.width, dy: translation.height) }

    var refusingEdge: PadEdge? {
        if case let .full(edge) = place { edge } else { nil }
    }
}

/// Everything in the picture, laid out by `PadPicture`. All tiles lie in one container, so that a tile stays the same
/// view, and glides, even on the way to another edge.
private struct PadArrangement: View {
    private struct Tile {
        let field: Field
        let edge: PadEdge
        let index: Int
        /// How many fields share the edge.
        let count: Int
    }

    let layer: Layer
    @Binding var selection: UUID?
    let picture: PadPicture
    let drag: TileDrag?
    let shakes: ShakeCounts
    let live: LiveInput?
    let onAdd: (PadPicture.AddPlace) -> Void
    let onFocus: (PadPicture.AddPlace, Bool) -> Void

    var body: some View {
        // A layer without any field would otherwise show nothing to begin with.
        let isEmpty = PadEdge.allCases.allSatisfy { layer[$0].isEmpty }
        ZStack {
            PadHint(modifiers: layer.modifiers, feedback: live?.feedback ?? .none)

            // Below the tiles: one that does not show lies under the field that fills its place.
            ForEach(addPlaces, id: \.self) { place in
                AddButton(place: place, isShown: isEmpty || place == picture.adding) {
                    onFocus(place, $0)
                } action: {
                    onAdd(place)
                }
                .placed(at: picture.addButtonFrame(at: place, in: layer))
                .transition(.opacity)
            }
            if let drag, let (edge, index) = layer.location(of: drag.id) {
                // The gap that waits for the dragged field. On every edge another one, so that it does not fly
                // across the picture.
                RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
                    .fill(Color.accentColor.opacity(0.16))
                    .placed(at: picture.frame(of: edge, index: index, in: layer))
                    .id(edge)
                    .transition(.opacity)
            }
            ForEach(tiles, id: \.field.id) { tile in
                let frame = picture.frame(of: tile.edge, index: tile.index, in: layer)
                let dragged = tile.field.id == drag?.id ? drag : nil
                view(of: tile, isLifted: dragged != nil)
                    .placed(at: dragged?.frame ?? frame)
                    .zIndex(dragged == nil ? 0 : 1)
                    // Out of the end of its edge, where the "+" was, and back.
                    .transition(
                        .scale(scale: 0.6, anchor: end(of: frame, on: tile.edge, isFirst: tile.index == 0 && tile.count > 1))
                            .combined(with: .opacity)
                    )
            }
        }
        .frame(width: picture.size.width, height: picture.size.height)
    }

    /// A "+" at the end of every edge that has room, and one at the start if there are fields to stand before.
    private var addPlaces: [PadPicture.AddPlace] {
        PadEdge.allCases.filter(layer.canAdd).flatMap { edge in
            [PadPicture.AddPlace(edge: edge)]
                + (layer[edge].isEmpty ? [] : [PadPicture.AddPlace(edge: edge, atStart: true)])
        }
    }

    private var tiles: [Tile] {
        PadEdge.allCases.flatMap { edge in
            layer[edge].enumerated().map { index, field in
                Tile(field: field, edge: edge, index: index, count: layer[edge].count)
            }
        }
    }

    private func view(of tile: Tile, isLifted: Bool) -> some View {
        let isSliding = tile.field.id == live?.slidingField
        return FieldTile(
            field: tile.field,
            edge: tile.edge,
            showsTitle: tile.edge.isHorizontal && tile.count <= 4,
            isSelected: tile.field.id == selection || isSliding,
            isLifted: isLifted,
            level: isSliding ? live?.level : nil,
            tapCount: live?.lastTap?.field == tile.field.id ? live?.lastTap?.count : nil
        ) {
            selection = tile.field.id == selection ? nil : tile.field.id
        }
        .accessibilityValue(tile.field.placeText(on: tile.edge, index: tile.index, of: tile.count))
        .opacity(drag?.refusingEdge == tile.edge && !isLifted ? 0.5 : 1)
        .modifier(Shake(progress: Double(shakes[tile.field.id])))
    }

    /// The outer end of a tile as a point of the whole picture, because that is what the transition scales. For the
    /// first field of several that is the start of the edge.
    private func end(of frame: CGRect, on edge: PadEdge, isFirst: Bool) -> UnitPoint {
        let point = edge.isHorizontal
            ? CGPoint(x: isFirst ? frame.minX : frame.maxX, y: frame.midY)
            : CGPoint(x: frame.midX, y: isFirst ? frame.minY : frame.maxY)
        return UnitPoint(x: point.x / picture.size.width, y: point.y / picture.size.height)
    }
}

extension View {
    func placed(at frame: CGRect) -> some View {
        self.frame(width: frame.width, height: frame.height).position(x: frame.midX, y: frame.midY)
    }
}

/// A tile that can be selected.
private struct FieldTile: View {
    let field: Field
    let edge: PadEdge
    let showsTitle: Bool
    let isSelected: Bool
    let isLifted: Bool
    var level: Double?
    var tapCount: Int?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            TileFace(field: field, edge: edge, showsTitle: showsTitle, isOpaque: isLifted, level: level)
                .overlay { TapFlash(count: tapCount) }
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
                            .strokeBorder(Color.accentColor, lineWidth: 2.5)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(isLifted ? 0.3 : 0), radius: 6, y: 3)
        .scaleEffect(isLifted ? 1.04 : 1)
        .help(field.action.fullTitle)
        .accessibilityLabel(field.action.fullTitle)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Keys look like keys. Sliders look like the ones in Control Center: a groove that is filled along the edge.
struct TileFace: View {
    /// How far a slider is filled as long as its action reports no level.
    private static let restingLevel = 0.6

    let field: Field
    let edge: PadEdge
    let showsTitle: Bool
    /// Tiles are translucent. A lifted one must not show what lies below it.
    var isOpaque = false
    var level: Double?

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
        ZStack {
            if isOpaque { shape.fill(Color(nsColor: .windowBackgroundColor)) }
            if field.action.isSlider {
                shape.fill(Color.groove)
                label
                // The same label again in a dark colour, but only where the filling lies.
                ZStack {
                    Rectangle().fill(.white.opacity(0.94))
                    label.foregroundStyle(.black.opacity(0.82))
                }
                .mask { filling }
                // Keeps the white filling apart from a light background.
                shape.strokeBorder(Color.tileEdge)
            } else {
                shape.fill(Color.tile)
                shape.strokeBorder(Color.tileEdge)
                label
            }
        }
        .clipShape(shape)
    }

    private var filling: some View {
        let level = min(max(level ?? Self.restingLevel, 0), 1)
        return Rectangle().scaleEffect(
            x: edge.isHorizontal ? level : 1, y: edge.isHorizontal ? 1 : level,
            anchor: edge.isHorizontal ? .leading : .bottom
        )
    }

    /// On the side edges the symbol sits at the lower end, where the filling begins.
    private var label: some View {
        let sitsAtEnd = field.action.isSlider && !edge.isHorizontal
        return VStack(spacing: 1) {
            Image(systemName: field.action.symbol)
                .font(.system(size: 13, weight: .medium))
                .frame(height: 15)
            if showsTitle { title }
        }
        .padding(2)
        .padding(.bottom, sitsAtEnd ? 7 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: sitsAtEnd ? .bottom : .center)
    }

    /// Long titles get smaller first and then a second line.
    private var title: some View {
        ViewThatFits(in: .horizontal) {
            Text(field.action.title).font(.system(size: 9.5))
            Text(field.action.title).font(.system(size: 8.5))
            Text(field.action.title).font(.system(size: 9)).lineLimit(2).multilineTextAlignment(.center)
        }
        .opacity(0.75)
    }
}

/// Lights up once for every tap on the field.
struct TapFlash: View {
    /// `nil` as long as the last tap was on another field.
    let count: Int?

    var body: some View {
        RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
            .fill(Color.accentColor)
            .phaseAnimator([false, true], trigger: count) { flash, isLit in
                flash.opacity(isLit ? 0.6 : 0)
            } animation: { isLit in
                isLit ? .easeOut(duration: 0.06) : .easeOut(duration: 0.5)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// What stands in the free middle: how to start, or what the last action reported.
struct PadHint: View {
    let modifiers: ModifierSet
    let feedback: ActionFeedback

    var body: some View {
        Group {
            switch feedback {
            case let .level(symbol, value):
                report(symbol, Text(value, format: .percent.precision(.fractionLength(0))).monospacedDigit())
            case let .label(symbol, titleKey):
                report(symbol, Text(LocalizedStringKey(titleKey)))
            case let .unavailable(symbol, reasonKey):
                report(symbol, Text(LocalizedStringKey(reasonKey))).foregroundStyle(.secondary)
            case .none:
                Text("Hold \(modifiers.symbols), then slide\nor tap at an edge.")
                    .font(.system(size: 12))
                    .lineSpacing(3)
                    .foregroundStyle(.tertiary)
            }
        }
        .multilineTextAlignment(.center)
        // Not wider than the middle.
        .frame(maxWidth: 190)
        .transition(.opacity)
    }

    private func report(_ symbol: String, _ text: Text) -> some View {
        VStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 20))
            text.font(.system(size: 13, weight: .medium))
        }
    }
}

/// A dot for every finger, where `PadPicture` places it.
struct PadFingers: View {
    private static let diameter = 22.0

    let live: LiveInput
    let picture: PadPicture
    let layer: Layer
    let edgeWidth: Double

    var body: some View {
        ZStack {
            ForEach(live.touches, id: \.id) { touch in
                let point = picture.point(atX: touch.x, y: touch.y, in: layer, edgeWidth: edgeWidth)
                FingerDot()
                    .frame(width: Self.diameter, height: Self.diameter)
                    .position(point)
            }
        }
        .frame(width: picture.size.width, height: picture.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct FingerDot: View {
    var body: some View {
        Circle()
            .fill(Color.accentColor)
            .overlay { Circle().strokeBorder(.white, lineWidth: 2.5) }
            .shadow(color: Color.accentColor.opacity(0.55), radius: 7)
    }
}

extension View {
    /// The surface of the trackpad, a little apart from what it lies on.
    func padSurface(cornerRadius: Double = Design.padRadius) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background {
            shape.fill(
                LinearGradient(
                    colors: [Color.primary.opacity(0.10), Color.primary.opacity(0.05)],
                    startPoint: .top, endPoint: .bottom
                )
            )
        }
        .overlay { shape.strokeBorder(Color.primary.opacity(0.10)) }
    }
}

/// A quiet "+" that gets a little clearer under the pointer, without a colour of its own. Unless it is shown it is
/// still there but not to be seen. VoiceOver reaches the one at the end of each edge, and one that has the keyboard
/// focus shows.
private struct AddButton: View {
    let place: PadPicture.AddPlace
    let isShown: Bool
    let onFocus: (Bool) -> Void
    let action: () -> Void

    @State private var isHovered = false
    @FocusState private var isFocused: Bool

    var body: some View {
        Button(action: action) {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isHovered ? .primary : .secondary)
                .frame(width: 22, height: 22)
                .background(Color.primary.opacity(isHovered ? 0.14 : 0.07), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(isShown || isFocused ? 1 : 0)
                .contentShape(Rectangle())
                .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(.plain)
        // Not made focusable here: that would give it the focus, and a ring, whenever the popover opens. It takes
        // the focus only for someone who moves through all controls with the keyboard.
        .focused($isFocused)
        .onChange(of: isFocused) { onFocus(isFocused) }
        .accessibilityHidden(place.atStart)
        .onHover { isHovered = $0 }
        .help(Text("Add an action"))
        // Joined first: an interpolated literal here would be looked up as "%@.add".
        .accessibilityLabel(Text(LocalizedStringKey(place.edge.titleKey + ".add")))
    }
}

/// Three swings to the side for every whole step of `progress`.
private struct Shake: GeometryEffect {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 4 * sin(progress * 6 * .pi), y: 0))
    }
}
