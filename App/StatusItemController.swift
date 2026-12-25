import AppKit
import Observation
import PadglideCore
import SwiftUI

/// The symbol in the menu bar and the popover below it.
///
/// The popover's own rules for closing do not fit: they do not reach clicks in other apps reliably, and they
/// cannot be suspended while a file dialog is open. So this class decides about it alone.
@MainActor
final class StatusItemController: NSObject, NSPopoverDelegate {
    private let model: AppModel
    private let gestures: GesturesState
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let popover = NSPopover()

    /// Watch for reasons to close, while the popover is open.
    private var eventMonitors: [Any] = []
    private var observers: [any NSObjectProtocol] = []
    /// Gets the focus back when the popover closes.
    private var previousApp: NSRunningApplication?

    init(model: AppModel) {
        self.model = model
        gestures = GesturesState(model: model)
        super.init()
        item.button?.image = NSImage(systemSymbolName: AppInfo.symbol, accessibilityDescription: AppInfo.name)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        followModel()

        // Aligned to the top, so that the content stays where it is while the popover changes its height.
        let content = NSHostingController(
            rootView: PopoverRoot(gestures: gestures).frame(maxHeight: .infinity, alignment: .top)
        )
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        popover.behavior = .applicationDefined
        popover.delegate = self
    }

    /// Whether the symbol can be seen. macOS hides symbols that do not fit into the menu bar.
    var isOnScreen: Bool {
        item.button?.window?.occlusionState.contains(.visible) == true
    }

    func open() {
        guard !popover.isShown, let button = item.button else { return }
        let frontmost = NSWorkspace.shared.frontmostApplication
        previousApp = frontmost == .current ? nil : frontmost
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
        gestures.live.start()
        watch()
    }

    @objc private func toggle() {
        if popover.isShown { close() } else { open() }
    }

    private func close() {
        guard !model.keepsPopoverOpen else { return }
        popover.close()
    }

    func popoverDidClose(_ notification: Notification) {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        gestures.live.stop()
        returnFocus()
    }

    /// Without this, key presses would go nowhere until the user clicks into another app.
    private func returnFocus() {
        defer { previousApp = nil }
        let hasOtherWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeKey && !belongsToPopover($0) }
        guard NSApp.isActive, !hasOtherWindow, let previousApp else { return }
        NSApp.yieldActivation(to: previousApp)
        previousApp.activate()
    }

    /// Greyed while the gestures are paused.
    private func followModel() {
        withObservationTracking {
            item.button?.appearsDisabled = !model.config.isEnabled
        } onChange: { [weak self] in
            // Called before the change.
            Task { @MainActor in self?.followModel() }
        }
    }

    // MARK: Reasons to close

    private func watch() {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        let otherApps = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            // A click on the symbol may arrive here as well, and would then open the popover again.
            guard let self, item.button?.window?.frame.contains(NSEvent.mouseLocation) != true else { return }
            close()
        }
        let escape = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // While it stays open, Escape belongs to whatever keeps it open.
            guard let self, event.keyCode == 53, !model.keepsPopoverOpen,
                  event.window == popover.contentViewController?.view.window else { return event }
            if !gestures.escape() { close() }
            return nil
        }
        eventMonitors = [otherApps, escape].compactMap { $0 }

        observe(NSWindow.didBecomeKeyNotification) { controller, window in
            if let window = window as? NSWindow, !controller.belongsToPopover(window) { controller.close() }
        }
        observe(NSApplication.didResignActiveNotification) { controller, _ in controller.close() }
    }

    private func observe(_ name: Notification.Name, _ react: @escaping (StatusItemController, Any?) -> Void) {
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
            MainActor.assumeIsolated {
                if let self { react(self, notification.object) }
            }
        })
    }

    /// Whether it is the popover's window, or a sheet, menu or popover that came out of it.
    private func belongsToPopover(_ window: NSWindow) -> Bool {
        let own = popover.contentViewController?.view.window
        return sequence(first: window) { $0.sheetParent ?? $0.parent }.contains { $0 == own }
    }
}
