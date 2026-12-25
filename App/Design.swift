import PadglideCore
import SwiftUI

/// Lengths that all windows share.
enum Design {
    static let popoverWidth = 360.0
    static let cardRadius = 16.0
    static let tileRadius = 12.0
    static let padRadius = 20.0
}

extension Color {
    /// The fill of a card or a tile: a little of the text colour, so that it works on glass and on a window,
    /// in the light and in the dark.
    static let tile = Color.primary.opacity(0.08)
    static let tileEdge = Color.primary.opacity(0.07)
    /// The groove of a slider.
    static let groove = Color.primary.opacity(0.13)
}

extension View {
    func card() -> some View {
        background(Color.tile, in: RoundedRectangle(cornerRadius: Design.cardRadius, style: .continuous))
    }
}

/// A symbol on a coloured tile, as System Settings shows them.
struct SymbolBadge: View {
    let symbol: String
    var tint = Color.accentColor
    var size = 26.0

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .medium))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: size * 0.29, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Says at a glance whether something works.
struct StatusDot: View {
    let color: Color

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 7, height: 7)
            .accessibilityHidden(true)
    }
}

extension ActionGroup {
    /// Every group has its colour, in the action list and in the settings of a field.
    var tint: Color {
        switch self {
        case .slider: .blue
        case .music: .pink
        case .screen: .indigo
        case .mac: .gray
        case .edit: .orange
        case .tabsAndWindows: .teal
        case .open: .green
        case .other: .purple
        }
    }
}

extension EnvironmentValues {
    /// Set where pictures of the views are written. Glass is drawn by the window server and would be missing
    /// in them, so views that sit on glass of their own take a plain background then.
    @Entry var rendersPreview = false
}

extension AppInfo {
    /// The hand that draws a gesture stands for the app, in the menu bar and at the top of the popover.
    static let symbol = "hand.draw"
}

/// A large symbol on a round tile: what a step of the welcome window is about, and the app itself in the settings.
struct SymbolCircle: View {
    let symbol: String
    var symbolSize = 50.0
    var color = Color.primary
    /// The symbol hops once whenever this changes.
    var hops = 0

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: symbolSize, weight: .medium))
            .foregroundStyle(color)
            .symbolEffect(.bounce, value: hops)
            .frame(width: 104, height: 104)
            .background(Color.tile, in: Circle())
            .accessibilityHidden(true)
    }
}

// MARK: - Coming in

/// Tells its content when it is on screen, so that its parts can come in one after the other.
struct Staged<Content: View>: View {
    @ViewBuilder let content: (_ isShown: Bool) -> Content
    @State private var isShown = false

    var body: some View {
        content(isShown).onAppear { isShown = true }
    }
}

/// How a part of a `Staged` view comes in. With "Reduce motion" it is simply there.
private struct Entrance: ViewModifier {
    enum Kind {
        /// From a little below, for text and controls.
        case rise
        /// From small, with a bounce, for the symbol of a view.
        case pop
    }

    /// Before the first part, so that what stood there before has time to leave.
    private static let lead = 0.1
    /// Between one part and the next.
    private static let stagger = 0.07

    let kind: Kind
    let isShown: Bool
    /// The parts come in by their order from the top.
    let order: Int
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.rendersPreview) private var rendersPreview

    func body(content: Content) -> some View {
        // A picture is taken at once, and must not catch the parts on their way.
        let isShown = isShown || rendersPreview
        let isAway = !isShown && !reducesMotion
        content
            .opacity(isShown ? 1 : 0)
            .offset(y: isAway && kind == .rise ? 14 : 0)
            .scaleEffect(isAway && kind == .pop ? 0.6 : 1)
            .animation(reducesMotion ? nil : spring.delay(Self.lead + Self.stagger * Double(order)), value: isShown)
    }

    private var spring: Animation {
        switch kind {
        case .rise: .spring(response: 0.5, dampingFraction: 0.85)
        case .pop: .spring(response: 0.5, dampingFraction: 0.62)
        }
    }
}

extension View {
    /// Comes in from a little below once `isShown`, later the higher its `order`.
    func rises(in isShown: Bool, order: Int) -> some View {
        modifier(Entrance(kind: .rise, isShown: isShown, order: order))
    }

    /// Comes in from small, with a bounce.
    func pops(in isShown: Bool, order: Int = 0) -> some View {
        modifier(Entrance(kind: .pop, isShown: isShown, order: order))
    }
}

extension Animation {
    /// For going from one step or part of a window to the next. `nil` if the user wants less motion.
    static func stepping(_ reducesMotion: Bool) -> Animation? {
        reducesMotion ? nil : .smooth(duration: 0.32)
    }
}

/// A round button as the popover has them: the "+" for a layer, the settings, the menu.
struct RoundSymbol: View {
    let symbol: String
    var size = 28.0

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.46, weight: .medium))
            .foregroundStyle(.secondary)
            .frame(width: size, height: size)
            .background(Color.tile, in: Circle())
            .contentShape(Circle())
    }
}

/// What the popover is made of, for a window that is to look like it. The desktop shows through.
struct PopoverMaterial: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        // Also while another app is in front, as the popover does.
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
