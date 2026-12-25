import Foundation

/// Writes the configuration a moment after its last change, so that dragging a slider does not write
/// with every step. Used on the main thread.
public final class ConfigSaver {
    private static let delay: TimeInterval = 0.3

    /// Called after every attempt to write, with the error if it failed. The change is kept then
    /// and written with the next attempt.
    public var onResult: ((Error?) -> Void)?

    private let store: ConfigStore
    private let schedule: (TimeInterval, @escaping () -> Void) -> Void
    /// What has not been written yet.
    private var pending: Config?
    /// Counts changes, so that only the timer of the last one writes.
    private var generation = 0

    public convenience init(store: ConfigStore) {
        self.init(store: store, schedule: { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        })
    }

    init(store: ConfigStore, schedule: @escaping (TimeInterval, @escaping () -> Void) -> Void) {
        self.store = store
        self.schedule = schedule
    }

    public func save(_ config: Config) {
        pending = config
        generation += 1
        schedule(Self.delay) { [weak self, generation] in
            guard let self, generation == self.generation else { return }
            flush()
        }
    }

    /// Writes at once what is still waiting.
    public func flush() {
        guard let pending else { return }
        do {
            try store.save(pending)
            self.pending = nil
            onResult?(nil)
        } catch {
            onResult?(error)
        }
    }
}
