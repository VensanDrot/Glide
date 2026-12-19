import AppKit

// Only the frontmost application is observed. Keep window numbers in memory.
final class RecentWindows {
    private var observer:AXObserver?
    private var ids = [CGWindowID]()
    func stop() {
        if let observer {
            CFRunLoopRemoveSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(observer),.commonModes)
        }
        observer = nil
    }
    func touch(_ id:CGWindowID?) {
        guard let id, id != 0, ids.first != id else { return }
        ids.removeAll { $0 == id }
        ids.insert(id,at:0)
        if ids.count > 256 { ids.removeLast() }
    }
    func order(_ stack:[CGWindowID]) -> [CGWindowID] {
        touch(stack.first)
        let available = Set(stack)
        return ids.filter { available.contains($0) } + stack
    }
    func watch(_ app:NSRunningApplication?, settings:StateModel) {
        stop()
        guard settings.individual, settings.recentOrder, !settings.alphabetical, AXIsProcessTrusted(),
              let app, app.activationPolicy == .regular,
              !settings.exclusions.contains((app.localizedName ?? "").lowercased()),
              !settings.exclusions.contains((app.bundleIdentifier ?? "").lowercased()) else { return }
        let pid = app.processIdentifier
        var next:AXObserver?
        guard AXObserverCreate(pid,{ _,window,_,ptr in
            guard let ptr else { return }
            Unmanaged<RecentWindows>.fromOpaque(ptr).takeUnretainedValue().touch(windowNumber(window))
        },&next) == .success, let next else { return }
        let root = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(root,0.08)
        for name in [kAXFocusedWindowChangedNotification,kAXMainWindowChangedNotification] {
            AXObserverAddNotification(next,root,name as CFString,Unmanaged.passUnretained(self).toOpaque())
        }
        observer = next
        CFRunLoopAddSource(CFRunLoopGetMain(),AXObserverGetRunLoopSource(next),.commonModes)
        if let w:AXUIElement = attribute(root,kAXFocusedWindowAttribute) { touch(windowNumber(w)) }
    }
    deinit { stop() }
}
