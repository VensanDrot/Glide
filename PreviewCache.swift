import AppKit

// Main-thread only. Keep at most 24 small thumbnails from the last switch.
final class PreviewCache {
    struct Key: Hashable {
        let pid: pid_t
        let window: CGWindowID
        let titleHash: Int
        init?(_ entry: Entry) {
            guard let app = entry.app, !app.isHidden, !app.isTerminated,
                  !entry.minimized, let id = entry.number else { return nil }
            pid = app.processIdentifier
            window = id
            titleHash = entry.title.hashValue
        }
    }
    var preload: Task<Void,Never>?
    private var images = [Key:NSImage]()
    private var deadline: TimeInterval = 0
    private var expiry: Timer?

    func clear() {
        preload?.cancel()
        preload = nil
        expiry?.invalidate()
        expiry = nil
        images.removeAll()
    }

    func restore(_ entries: inout [Entry], visible: Set<CGWindowID>) {
        guard ProcessInfo.processInfo.systemUptime < deadline else { clear(); return }
        var retained = [Key:NSImage]()
        for i in entries.indices {
            guard let key = Key(entries[i]), visible.contains(key.window) else { continue }
            entries[i].shot = images[key]
            retained[key] = images[key]
        }
        images = retained
    }

    func save(_ entries: [Entry], refreshed: Set<UUID>) {
        guard !refreshed.isEmpty else { return } // Quick taps keep the original expiry.
        clear()
        for item in entries where refreshed.contains(item.id) {
            guard let key = Key(item), let image = item.shot else { continue }
            images[key] = image
            if images.count == 24 { break }
        }
        guard !images.isEmpty else { return }
        deadline = ProcessInfo.processInfo.systemUptime + 30
        expiry = Timer.scheduledTimer(withTimeInterval:30, repeats:false) { [weak self] _ in self?.clear() }
    }
}
