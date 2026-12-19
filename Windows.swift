import SwiftUI
@preconcurrency import ScreenCaptureKit

// The system window number links Accessibility and ScreenCaptureKit even when
// several windows have identical titles. Fall back if this private API disappears.
private typealias WindowNumber = @convention(c) (AXUIElement, UnsafeMutablePointer<CGWindowID>) -> AXError
private let lookupNumber: WindowNumber? = {
    guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_AXUIElementGetWindow") else { return nil }
    return unsafeBitCast(symbol, to:WindowNumber.self)
}()
func windowNumber(_ window: AXUIElement) -> CGWindowID? {
    var id: CGWindowID = 0
    guard lookupNumber?(window,&id) == .success, id != 0 else { return nil }
    return id
}

func orderedEntries(_ entries:[Entry], stack:[CGWindowID]) -> [Entry] {
    var rank = [CGWindowID:Int]()
    for (i,id) in stack.enumerated() where rank[id] == nil { rank[id] = i }
    return entries.sorted { a,b in
        (a.number.flatMap { rank[$0] } ?? Int.max) < (b.number.flatMap { rank[$0] } ?? Int.max)
    }
}

func stackingOrder(includeOffscreen:Bool = false) -> [CGWindowID] {
    let options:CGWindowListOption = includeOffscreen ? [.optionAll,.excludeDesktopElements] : [.optionOnScreenOnly,.excludeDesktopElements]
    let rows = CGWindowListCopyWindowInfo(options,kCGNullWindowID) as? [[String:Any]] ?? []
    return rows.compactMap { row in
        guard row[kCGWindowLayer as String] as? Int == 0,
              (row[kCGWindowAlpha as String] as? Double ?? 1) > 0,
              let bounds = row[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(dictionaryRepresentation:bounds),
              frame.width >= 60, frame.height >= 60 else { return nil }
        return (row[kCGWindowNumber as String] as? NSNumber)?.uint32Value
    }
}

struct Entry: Identifiable {
    let id = UUID()
    var name: String
    var title: String
    var icon: NSImage
    var app: NSRunningApplication?
    var window: AXUIElement?
    var number: CGWindowID?
    var minimized = false
    var shot: NSImage?
    var label: String { minimized ? "Minimized" : app?.isHidden == true ? "Hidden" : name }

    func activate() {
        guard let app else { return }
        app.unhide()
        if let window {
            if minimized { AXUIElementSetAttributeValue(window, kAXMinimizedAttribute as CFString, kCFBooleanFalse) }
            let root = AXUIElementCreateApplication(app.processIdentifier)
            AXUIElementSetMessagingTimeout(root,0.15)
            AXUIElementSetAttributeValue(root,kAXFrontmostAttribute as CFString,kCFBooleanTrue)
        }
        if let window {
            AXUIElementSetAttributeValue(window, kAXMainAttribute as CFString, kCFBooleanTrue)
            AXUIElementPerformAction(window, kAXRaiseAction as CFString)
        }
        app.activate(options: [])
    }
}

func attribute<T>(_ element: AXUIElement, _ key: String) -> T? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value as? T
}

func windows(_ base: Entry, minimized: Bool) -> [Entry] {
    guard let app = base.app else { return [base] }
    let root = AXUIElementCreateApplication(app.processIdentifier)
    AXUIElementSetMessagingTimeout(root, 0.12)
    guard let list: [AXUIElement] = attribute(root, kAXWindowsAttribute), !list.isEmpty else { return [base] }
    let focused: AXUIElement? = attribute(root, kAXFocusedWindowAttribute)
    var ordered = list
    if let focused, let i = ordered.firstIndex(where:{ CFEqual($0,focused) }), i > 0 {
        ordered.insert(ordered.remove(at:i),at:0)
    }
    return ordered.compactMap { w -> Entry? in
        AXUIElementSetMessagingTimeout(w, 0.12)
        var raw: CFArray?
        AXUIElementCopyMultipleAttributeValues(w,[kAXMinimizedAttribute,kAXTitleAttribute] as CFArray,[],&raw)
        let values = raw as? [Any] ?? []
        let small = values.first as? Bool ?? false
        if small && !minimized { return nil }
        let title = values.count > 1 ? (values[1] as? String ?? "") : ""

        return Entry(name: base.name, title: title.isEmpty ? base.name : title, icon: base.icon, app: app, window: w, number:windowNumber(w), minimized: small)
    }
}

struct PreviewTarget: Sendable {
    let id: UUID
    let pid: pid_t
    let appOnly: Bool
    let number: CGWindowID?
    let title: String

    init?(_ item: Entry) {
        guard let app = item.app, !app.isHidden, !app.isTerminated, !item.minimized else { return nil }
        id = item.id
        pid = app.processIdentifier
        appOnly = item.window == nil
        number = item.number
        title = item.title
    }
}

// Start metadata lookup while Accessibility is resolving the window list.
// No image request is made until the selected display and filters are known.
typealias PreviewCatalog = Task<SCShareableContent?,Never>
func previewCatalog() -> PreviewCatalog {
    Task.detached(priority:.userInitiated) {
        guard !Task.isCancelled, CGPreflightScreenCaptureAccess() else { return nil }
        return try? await SCShareableContent.excludingDesktopWindows(true,onScreenWindowsOnly:true)
    }
}

func thumbnails(_ items: [PreviewTarget], catalog: PreviewCatalog, limit:Int = .max,
                update: @MainActor (UUID,NSImage)->Void) async {
    guard !Task.isCancelled, let content = await catalog.value, !Task.isCancelled else { return }
    let candidates = content.windows.filter { $0.windowLayer == 0 && $0.frame.width > 1 && $0.frame.height > 1 }
    var front = [pid_t:CGWindowID]()
    if items.contains(where: { $0.appOnly }) {
        let ids = Set(candidates.map { $0.windowID })
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements],kCGNullWindowID) as? [[String:Any]] ?? []
        for row in info {
            guard let pid = row[kCGWindowOwnerPID as String] as? pid_t, front[pid] == nil,
                  let id = row[kCGWindowNumber as String] as? CGWindowID, ids.contains(id) else { continue }
            front[pid] = id
        }
    }
    var jobs = [(UUID, SCWindow)]()
    for item in items {
        guard !Task.isCancelled else { return }
        let pid = item.pid
        let target = item.appOnly ? front[pid] : item.number
        let matches = candidates.filter {
            guard $0.owningApplication?.processID == pid else { return false }
            if let target { return $0.windowID == target }
            return !item.appOnly && $0.title == item.title
        }
        guard matches.count == 1, let win = matches.first else { continue }
        jobs.append((item.id,win))
    }

    // Submit the selection first and refill the queue as each image arrives.
    // Keep settings' three-image budget even when some requests fail.
    await withTaskGroup(of: (UUID, CGImage?).self) { group in
        var next = 0, pending = 0, delivered = 0
        while !Task.isCancelled {
            while pending < 8 && pending + delivered < limit && next < jobs.count {
                let (id,win) = jobs[next]
                next += 1
                pending += 1
                group.addTask(priority:.userInitiated) {
                    guard !Task.isCancelled else { return (id,nil) }
                    let scale = min(360 / win.frame.width, 228 / win.frame.height, 1)
                    let width = max(1, Int(win.frame.width * scale))
                    let height = max(1, Int(win.frame.height * scale))
                    if #available(macOS 26, *) {
                        let shot = SCScreenshotConfiguration()
                        shot.width = width
                        shot.height = height
                        shot.dynamicRange = .sdr
                        shot.ignoreShadows = true
                        shot.showsCursor = false
                        shot.includeChildWindows = false
                        if let image = try? await SCScreenshotManager.captureScreenshot(
                            contentFilter:SCContentFilter(desktopIndependentWindow:win),configuration:shot).sdrImage {
                            return (id,image)
                        }
                    }
                    guard !Task.isCancelled else { return (id,nil) }
                    let config = SCStreamConfiguration()
                    config.width = width
                    config.height = height
                    config.showsCursor = false
                    config.ignoreShadowsSingleWindow = true
                    let image = try? await SCScreenshotManager.captureImage(
                        contentFilter: SCContentFilter(desktopIndependentWindow:win), configuration:config)
                    return (id,image)
                }
            }
            guard let (id,image) = await group.next(), !Task.isCancelled else { break }
            pending -= 1
            if let image {
                delivered += 1
                await MainActor.run { update(id, NSImage(cgImage:image,size:.zero)) }
            }
        }
    }
}

// Query separate processes concurrently. A hung app must not stall the shortcut.
final class WindowBatch: @unchecked Sendable {
    private let lock = NSLock()
    private var results: [[Entry]]
    init(_ apps: [Entry]) { results = apps.map { [$0] } }
    func collect(_ apps: [Entry], minimized: Bool) -> [Entry] {
        let group = DispatchGroup()
        for (i, app) in apps.enumerated() {
            DispatchQueue.global(qos:.userInitiated).async(group:group) {
                let found = windows(app,minimized:minimized)
                self.lock.lock()
                self.results[i] = found
                self.lock.unlock()
            }
        }
        _ = group.wait(timeout:.now()+0.12)
        lock.lock()
        defer { lock.unlock() }
        return results.flatMap { $0 }
    }
}
