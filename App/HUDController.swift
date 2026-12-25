import AppKit
import PadglideActions
import SwiftUI

/// Shows the feedback of an action for a moment, in a small panel below the menu bar at the top right. That is
/// where macOS shows the volume and the brightness, and the panel looks like those.
/// The panel never takes the focus or a mouse event.
@MainActor
final class HUDController {
    private static let visibleTime = Duration.seconds(1.2)
    private static let fadeTime = 0.25
    /// Between the glass and the edge of the screen's free area.
    private static let distanceFromEdge = 8.0

    private let clock: any Clock<Duration>
    private let content = NSHostingView(rootView: HUDView(feedback: .none))
    private let panel: NSPanel
    private var hiding: Task<Void, Never>?

    init(clock: any Clock<Duration> = ContinuousClock()) {
        self.clock = clock
        panel = NSPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true
        )
        panel.contentView = content
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The glass brings its own.
        panel.hasShadow = false
    }

    func show(_ feedback: ActionFeedback) {
        guard feedback != .none else { return }
        content.rootView = HUDView(feedback: feedback)
        place()
        setAlpha(1, duration: 0)
        panel.orderFrontRegardless()

        hiding?.cancel()
        hiding = Task { [weak self, clock] in
            try? await clock.sleep(for: Self.visibleTime)
            guard !Task.isCancelled else { return }
            self?.fadeOut()
        }
    }

    /// At the top right of the screen with the pointer, below the menu bar.
    private func place() {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        guard let screen else { return }
        let size = content.fittingSize
        // The view leaves room around the glass for its shadow.
        let inset = Self.distanceFromEdge - HUDView.margin
        let origin = NSPoint(
            x: screen.visibleFrame.maxX - size.width - inset, y: screen.visibleFrame.maxY - size.height - inset
        )
        let frame = NSRect(origin: origin, size: size)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func fadeOut() {
        setAlpha(0, duration: Self.fadeTime) { [weak self] in
            // Feedback that came during the fade has made it visible again.
            guard let self, panel.alphaValue == 0 else { return }
            panel.orderOut(nil)
        }
    }

    /// Goes through the animator in any case, because only that ends a fade that is still running.
    private func setAlpha(_ alpha: Double, duration: TimeInterval, completion: (@MainActor () -> Void)? = nil) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            panel.animator().alphaValue = alpha
        } completionHandler: {
            MainActor.assumeIsolated { completion?() }
        }
    }
}

struct HUDView: View {
    /// Room for the shadow of the glass, which the panel would cut off otherwise.
    static let margin = 14.0

    let feedback: ActionFeedback
    @Environment(\.rendersPreview) private var rendersPreview

    var body: some View {
        HStack(spacing: 10) {
            switch feedback {
            case let .level(symbol, value):
                icon(symbol)
                bar(value)
            case let .label(symbol, titleKey):
                icon(symbol)
                text(titleKey).foregroundStyle(.primary)
            case let .unavailable(symbol, reasonKey):
                icon(symbol).foregroundStyle(.secondary)
                text(reasonKey).foregroundStyle(.secondary)
            case .none:
                EmptyView()
            }
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 16)
        .frame(minWidth: 210, minHeight: 42)
        .background { surface }
        .padding(Self.margin)
    }

    @ViewBuilder private var surface: some View {
        if rendersPreview {
            Capsule().fill(Color.tile)
        } else {
            Color.clear.glassEffect(.regular, in: .capsule)
        }
    }

    private func icon(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .medium))
            .frame(width: 22, height: 22)
    }

    /// A long reason takes a second line before the panel gets wider than a notification.
    private func text(_ key: String) -> some View {
        Text(LocalizedStringKey(key))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: 240, alignment: .leading)
            .padding(.vertical, 8)
    }

    private func bar(_ value: Double) -> some View {
        Capsule()
            .fill(Color.groove)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(.primary)
                        .frame(width: proxy.size.width * min(max(value, 0), 1))
                }
            }
            .clipShape(Capsule())
            .frame(width: 140, height: 6)
    }
}
