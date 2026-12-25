import AppKit

/// Remembers which apps were active, from its creation on.
final class AppHistory {
    private var recent = RecentApps<NSRunningApplication>()
    private var observer: NSObjectProtocol?

    /// The app that was active before the current one and is still running.
    var previous: NSRunningApplication? {
        recent.previous { !$0.isTerminated }
    }

    init() {
        if let app = NSWorkspace.shared.frontmostApplication { note(app) }
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] notification in
            let key = NSWorkspace.applicationUserInfoKey
            guard let app = notification.userInfo?[key] as? NSRunningApplication else { return }
            self?.note(app)
        }
    }

    deinit {
        if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) }
    }

    /// Leaves out apps without a Dock icon, this one included: nobody switches back to those.
    private func note(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular else { return }
        recent.activated(app) { !$0.isTerminated }
    }
}

/// Apps in the order in which they were last active.
struct RecentApps<App: Equatable> {
    /// The active one first.
    private var apps: [App] = []

    /// Forgets the apps that are no longer running.
    mutating func activated(_ app: App, isRunning: (App) -> Bool) {
        apps.removeAll { $0 == app || !isRunning($0) }
        apps.insert(app, at: 0)
    }

    func previous(isRunning: (App) -> Bool) -> App? {
        apps.dropFirst().first(where: isRunning)
    }
}
