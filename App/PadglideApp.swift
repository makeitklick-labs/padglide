import PadglideCore
import PadglideInput
import SwiftUI

@main
enum Main {
    static func main() {
        if CommandLine.arguments.contains("--print-status") {
            printStatus()
        } else if let flag = CommandLine.arguments.firstIndex(of: "--render-previews") {
            renderPreviews(into: CommandLine.arguments.dropFirst(flag + 1).first)
        } else {
            PadglideApp.main()
        }
    }

    private static func renderPreviews(into folder: String?) {
        guard let folder else {
            fputs("--render-previews needs a folder\n", stderr)
            exit(1)
        }
        MainActor.assumeIsolated { PreviewRenderer.run(folder: URL(filePath: folder, directoryHint: .isDirectory)) }
    }

    /// One line for checks from the command line. Only reads: a broken configuration file stays where it is,
    /// so that the app itself can report it.
    private static func printStatus() {
        let store = ConfigStore(directory: AppInfo.supportDirectory)
        let config = ((try? store.importConfig(from: store.fileURL)) ?? .standard).sanitized().config
        let fields = config.layers.flatMap { layer in Edge.allCases.flatMap { layer[$0] } }
        let source = MultitouchSource()
        sendingOutputToStandardError { source.start() }
        print(
            "accessibility=\(Permissions.isAccessibilityGranted)",
            "layers=\(config.layers.count)",
            "fields=\(fields.count)",
            "touch=\(source.isRunning)"
        )
        source.stop()
    }

    /// Apple's framework prints a line of its own when a trackpad starts.
    private static func sendingOutputToStandardError(_ work: () -> Void) {
        let output = dup(STDOUT_FILENO)
        dup2(STDERR_FILENO, STDOUT_FILENO)
        work()
        fflush(stdout)
        dup2(output, STDOUT_FILENO)
        close(output)
    }
}

struct PadglideApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        // The interface sits in the menu bar, see `StatusItemController`. An app needs a scene all the same,
        // and with it come the standard menus, whose shortcuts such as ⌘V work in the popover.
        Settings { EmptyView() }
            .commands {
                // The settings have a window of their own, see `SettingsWindow`. The app has no menu bar, so this
                // only gives ⌘, its meaning while one of its windows or the popover has the focus.
                CommandGroup(replacing: .appSettings) {
                    Button("Settings…") { delegate.model.openSettings() }
                        .keyboardShortcut(",", modifiers: .command)
                }
            }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    private var statusItem: StatusItemController?
    /// Shows the same content as the popover, for when nobody can reach that.
    private var window: NSWindow?
    /// What is open in that window.
    private var windowState: GesturesState?

    func applicationDidFinishLaunching(_ notification: Notification) {
        model.start()
        let statusItem = StatusItemController(model: model)
        self.statusItem = statusItem
        Task { await showInterface(statusItem) }
    }

    /// The app was opened again while it runs, perhaps because the symbol is nowhere to be seen.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.stop()
    }

    /// Greets the user on the first start. On any other start, a window takes the popover's place if the symbol
    /// does not fit into the menu bar.
    private func showInterface(_ statusItem: StatusItemController) async {
        // macOS takes a moment to place the symbol.
        for _ in 0..<20 where !statusItem.isOnScreen {
            try? await Task.sleep(for: .milliseconds(100))
        }
        if model.isFirstStart {
            model.openWelcome()
        } else if !statusItem.isOnScreen {
            showWindow()
        }
    }

    private func showWindow() {
        let window = window ?? makeWindow()
        self.window = window
        windowState?.live.start()
        window.bringToFront()
    }

    func windowWillClose(_ notification: Notification) {
        windowState?.live.stop()
        NSApp.returnFocusAfterClosing()
    }

    private func makeWindow() -> NSWindow {
        let gestures = GesturesState(model: model)
        windowState = gestures
        let content = NSHostingController(rootView: PopoverRoot(gestures: gestures))
        let window = InterfaceWindow(contentViewController: content)
        window.onEscape = { [model] in
            // As in the popover: while a dialog is open, nothing may change behind it.
            if !model.keepsPopoverOpen { _ = gestures.escape() }
        }
        window.title = AppInfo.name
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.delegate = self
        // The window has no size of its own before it is shown, and would not end up in the centre.
        window.setContentSize(content.view.fittingSize)
        window.center()
        return window
    }
}

extension NSWindow {
    /// Shows the window in front of everything, also if the app may not become the active one.
    ///
    /// macOS only grants the wish to be active, it does not obey it: an app that was started from elsewhere, as at
    /// the first start, may stay inactive. Its windows then open behind those of the active app. Seen on
    /// 25 December 2026: the welcome window came up second in the order of windows, hidden by a larger one.
    func bringToFront() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
    }
}

extension NSApplication {
    /// Called while a window closes. If it was the last one, the app that was active before gets the focus back.
    /// Without this, key presses would go nowhere until the user clicks into another app.
    func returnFocusAfterClosing() {
        // Only then is the window gone.
        DispatchQueue.main.async { [self] in
            guard isActive, !windows.contains(where: { $0.isVisible && $0.canBecomeKey }) else { return }
            // Showing a window later, also the on-screen display, ends the hiding by itself.
            hide(nil)
        }
    }
}

/// Hands Escape to the interface before a text field gets it, as the popover does. Nothing closes the window but its
/// close button.
private final class InterfaceWindow: NSWindow {
    var onEscape: (() -> Void)?

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 { onEscape?() } else { super.sendEvent(event) }
    }
}
