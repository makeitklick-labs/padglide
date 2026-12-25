import AppKit
import Observation
import PadglideCore
import PadglideInput
import SwiftUI

/// Three steps for the first start: what the app does, the permission it needs, and one try.
@MainActor
final class WelcomeWindow: NSObject, NSWindowDelegate {
    private let state: WelcomeState
    private let window: NSWindow

    init(model: AppModel) {
        state = WelcomeState(model: model)
        let content = NSHostingController(rootView: WelcomeView(state: state))
        window = NSWindow(contentViewController: content)
        super.init()
        window.title = String(localized: "Welcome to \(AppInfo.name)")
        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        // The view brings the background: the material of the popover, through which the desktop shows.
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The window has no size of its own before it is shown, and would not end up in the centre.
        window.setContentSize(content.view.fittingSize)
        window.center()
        state.onFinish = { [window] in window.close() }
    }

    /// Starts with the first step again, unless the window is open already.
    func show() {
        if !window.isVisible {
            state.restart()
            state.live.start()
        }
        window.bringToFront()
        // Only now, in the next turn of the run loop: the view exists long before the window is on screen, and
        // its parts would have come in unseen.
        DispatchQueue.main.async { [state] in state.isOnScreen = true }
    }

    func windowWillClose(_ notification: Notification) {
        state.isOnScreen = false
        state.live.stop()
        NSApp.returnFocusAfterClosing()
    }
}

@MainActor @Observable
final class WelcomeState {
    enum Step: Int, CaseIterable {
        case intro, permission, tryIt
    }

    let model: AppModel
    let live: LiveInput
    var step = Step.intro
    /// The user has slid or tapped once in the last step.
    var hasTried = false
    /// The window is open. Until then the parts of a step wait to come in.
    var isOnScreen = false
    @ObservationIgnored var onFinish: (() -> Void)?

    init(model: AppModel) {
        self.model = model
        live = LiveInput(model: model)
    }

    func restart() {
        step = .intro
        hasTried = false
    }

    /// The layer whose keys are held. While they have none, the first one.
    var layer: Layer {
        model.config.layer(for: live.modifiers) ?? model.config.layers[0]
    }
}

struct WelcomeView: View {
    @Bindable var state: WelcomeState
    @Environment(\.accessibilityReduceMotion) private var reducesMotion
    @Environment(\.rendersPreview) private var rendersPreview

    var body: some View {
        VStack(spacing: 0) {
            // One above the other, so that the step that leaves and the one that comes do not push each other.
            ZStack {
                switch state.step {
                case .intro: intro.transition(leaving)
                case .permission: permission.transition(leaving)
                case .tryIt: tryIt.transition(leaving)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // In a row of their own, so that they lie at the same place in every step.
            buttons
                .frame(height: 36)
                .padding(.bottom, 20)
            dots
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, 44)
        .padding(.top, 44)
        .padding(.bottom, 22)
        .frame(width: 520, height: 500)
        .background { if !rendersPreview { PopoverMaterial().ignoresSafeArea() } }
    }

    /// A step leaves to the left as a whole, and quickly, so that it does not stand in the way of the next one.
    /// That one is there at once, and its parts come in by themselves.
    private var leaving: AnyTransition {
        .asymmetric(
            insertion: .identity,
            removal: reducesMotion
                ? .opacity
                : .opacity.combined(with: .offset(x: -36)).animation(.easeIn(duration: 0.16))
        )
    }

    private func go(to step: WelcomeState.Step) {
        withAnimation(.stepping(reducesMotion)) { state.step = step }
    }

    /// The step that is open is a short line, the others are dots.
    private var dots: some View {
        HStack(spacing: 7) {
            ForEach(WelcomeState.Step.allCases, id: \.self) { step in
                Capsule()
                    .fill(Color.primary.opacity(step == state.step ? 0.8 : 0.2))
                    .frame(width: step == state.step ? 18 : 6, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Step \(state.step.rawValue + 1) of \(WelcomeState.Step.allCases.count)"))
    }

    private func title(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 24, weight: .bold))
            .accessibilityAddTraits(.isHeader)
    }

    private func explanation(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 380)
    }

    // MARK: Buttons

    private var isGranted: Bool { state.model.isAccessibilityGranted }

    /// The blue button is the same one in every step: only what it says and does changes. So nothing flickers
    /// where the next step has a button of the same name.
    private var buttons: some View {
        HStack(spacing: 12) {
            if state.step == .permission, !isGranted {
                Button("Later") { state.onFinish?() }
                    .controlSize(.large)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            }
            Button(action: proceed) {
                Text(proceedTitle)
                    .contentTransition(.opacity)
                    .frame(minWidth: 90)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .keyboardShortcut(.defaultAction)
        }
        // The permission may arrive while its step is open.
        .animation(.stepping(reducesMotion), value: isGranted)
    }

    private var proceedTitle: LocalizedStringKey {
        switch state.step {
        case .intro: "Continue"
        case .permission: isGranted ? "Continue" : "Open System Settings…"
        case .tryIt: "Done"
        }
    }

    private func proceed() {
        switch state.step {
        case .intro:
            go(to: .permission)
        case .permission where isGranted:
            go(to: .tryIt)
        case .permission:
            // Also puts the app on the list there.
            Permissions.requestAccessibility()
            Permissions.openAccessibilitySettings()
        case .tryIt:
            state.onFinish?()
        }
    }

    // MARK: Steps

    /// The symbol of a step, with room below it before the text begins.
    private func badge(_ symbol: String, size: Double, color: Color = .primary, hops: Int = 0) -> some View {
        SymbolCircle(symbol: symbol, symbolSize: size, color: color, hops: hops)
            .padding(.bottom, 16)
    }

    private var intro: some View {
        Staged { isStaged in
            let isShown = isStaged && state.isOnScreen
            VStack(spacing: 14) {
                // The same hand as in the menu bar and at the top of the popover.
                badge(AppInfo.symbol, size: 50)
                    .pops(in: isShown)
                title("Your trackpad has edges.")
                    .rises(in: isShown, order: 1)
                explanation("Hold a key and slide along one: volume, brightness, tabs and more.")
                    .rises(in: isShown, order: 2)
            }
        }
    }

    private var permission: some View {
        Staged { isStaged in
            let isShown = isStaged && state.isOnScreen
            VStack(spacing: 14) {
                // Hops when the permission arrives.
                badge("hand.raised.fill", size: 46, color: .green, hops: isGranted ? 1 : 0)
                    .pops(in: isShown)
                title("One permission")
                    .rises(in: isShown, order: 1)
                explanation("""
                \(AppInfo.name) needs Accessibility to notice the held key, to keep the pointer still during a gesture \
                and to press keys for you. Nothing you type is stored or sent.
                """)
                .rises(in: isShown, order: 2)
                HStack(spacing: 7) {
                    StatusDot(color: isGranted ? .green : .orange)
                    Text(isGranted ? "Granted" : "Not granted yet")
                        .contentTransition(.opacity)
                }
                .font(.system(size: 13))
                .padding(.horizontal, 14)
                .frame(height: 30)
                .background(Color.tile, in: Capsule())
                .animation(.stepping(reducesMotion), value: isGranted)
                .accessibilityElement(children: .combine)
                .padding(.top, 4)
                .rises(in: isShown, order: 3)
            }
        }
    }

    private var tryIt: some View {
        Staged { isStaged in
            let isShown = isStaged && state.isOnScreen
            VStack(spacing: 12) {
                title("Try it")
                    .rises(in: isShown, order: 0)
                explanation("Hold \(state.model.config.layers[0].modifiers.symbols), then slide along an edge or tap one.")
                    .rises(in: isShown, order: 1)
                WelcomePad(state: state)
                    .frame(height: 180)
                    .padding(.top, 4)
                    .rises(in: isShown, order: 2)
                ZStack {
                    if state.hasTried {
                        Label("That is all there is to it.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                            .symbolEffect(.bounce, value: state.hasTried)
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                    } else {
                        Text("The picture follows your fingers.")
                            .foregroundStyle(.tertiary)
                            .transition(.opacity)
                    }
                }
                .font(.system(size: 13))
                .frame(height: 20)
                .rises(in: isShown, order: 3)
                Text("\(AppInfo.name) lives in the menu bar. Click its symbol to change what the edges do.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .rises(in: isShown, order: 4)
            }
        }
        .onChange(of: state.live.slidingField) { if state.live.slidingField != nil { tried() } }
        .onChange(of: state.live.lastTap) { if state.live.lastTap != nil { tried() } }
    }

    /// The first slide or tap is answered with a little spring.
    private func tried() {
        guard !state.hasTried else { return }
        withAnimation(reducesMotion ? nil : .spring(response: 0.4, dampingFraction: 0.6)) { state.hasTried = true }
    }
}

/// The trackpad in its real proportions, with the fields where the engine looks for them, and the fingers.
private struct WelcomePad: View {
    let state: WelcomeState

    var body: some View {
        let live = state.live
        let layer = state.layer
        let isHeld = layer.modifiers == live.modifiers
        let edgeWidth = state.model.config.edgeWidth
        GeometryReader { proxy in
            ZStack {
                PadHint(modifiers: layer.modifiers, feedback: isHeld ? live.feedback : .none)
                ForEach(PadEdge.allCases, id: \.self) { edge in
                    ForEach(Array(layer[edge].enumerated()), id: \.element.id) { index, field in
                        let isSliding = field.id == live.slidingField
                        TileFace(field: field, edge: edge, showsTitle: false, level: isSliding ? live.level : nil)
                            .overlay { TapFlash(count: live.lastTap?.field == field.id ? live.lastTap?.count : nil) }
                            .overlay {
                                if isSliding {
                                    RoundedRectangle(cornerRadius: Design.tileRadius, style: .continuous)
                                        .strokeBorder(Color.accentColor, lineWidth: 2.5)
                                }
                            }
                            .placed(at: FieldLocator.frame(
                                of: edge, index: index, in: layer, edgeWidth: edgeWidth, size: proxy.size
                            ))
                    }
                }
                .opacity(isHeld ? 1 : 0.55)
                ForEach(live.touches, id: \.id) { touch in
                    FingerDot()
                        .frame(width: 22, height: 22)
                        .position(x: touch.x * proxy.size.width, y: (1 - touch.y) * proxy.size.height)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .aspectRatio(state.model.trackpadAspectRatio, contentMode: .fit)
        .padSurface()
        .accessibilityElement()
        .accessibilityLabel(Text("Trackpad"))
        .accessibilityValue(Text("\(live.touches.count) fingers"))
    }
}

extension FieldLocator {
    /// Where a field lies in a picture of this size, whose origin is at the top left.
    static func frame(of edge: PadEdge, index: Int, in layer: Layer, edgeWidth: Double, size: CGSize) -> CGRect {
        let rect = rect(of: edge, index: index, in: layer, edgeWidth: edgeWidth)
        let frame = CGRect(
            x: rect.minX * size.width, y: (1 - rect.maxY) * size.height,
            width: rect.width * size.width, height: rect.height * size.height
        )
        // A picture without a size yet has no room for the gap. Insetting would give the null rectangle then,
        // which lies at infinity, and a view placed there has no valid size.
        let gap = 2.5
        guard frame.width > 2 * gap, frame.height > 2 * gap else { return CGRect(origin: frame.origin, size: .zero) }
        return frame.insetBy(dx: gap, dy: gap)
    }
}
