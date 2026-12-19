import SwiftUI
import Carbon

final class Controller: NSObject, NSApplicationDelegate {
    let m = StateModel()
    var settings: NSWindow!
    var status: NSStatusItem!
    var panel: Panel?
    var closingPanel: Panel?
    let replaceItem = NSMenuItem()
    let visibleItem = NSMenuItem()
    let commandTab = CommandTab()
    let focusHistory = RecentWindows()
    var trigger:NSEvent.ModifierFlags = .option
    var keys = [EventHotKeyRef]()
    var recent = [pid_t]()
    var timer: Timer?
    var retry: Timer?
    var pinned = false
    var monitor: Any?
    var refreshed = Set<UUID>()
    var capture: Task<Void,Never>?
    func applicationDidFinishLaunching(_ notification: Notification) {
        settings = NSWindow(contentRect:NSRect(x:0,y:0,width:801,height:562),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
        settings.title = "Glide Settings"
        settings.isReleasedWhenClosed = false
        settings.contentView = NSHostingView(rootView:SettingsView(m:m,register:{ self.register() }, preview:{ self.showSwitcher() }))
        settings.center()
        #if REVIEW
        if CommandLine.arguments.contains("--review") {
            review()
            NSApp.terminate(nil)
            return
        }
        #endif
        if let id = Bundle.main.bundleIdentifier, let running = NSRunningApplication.runningApplications(withBundleIdentifier:id).first(where: { $0.processIdentifier != getpid() && !$0.isTerminated }) {
            running.activate(options:[])
            NSApp.terminate(nil)
            return
        }
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"square.stack.3d.up",accessibilityDescription:"Glide")
        let menu = NSMenu()
        menu.addItem(withTitle:"Show Switcher",action:#selector(showSwitcher),keyEquivalent:"").target = self
        replaceItem.title = "Replace ⌘ Tab"
        replaceItem.target = self
        replaceItem.action = #selector(toggleCommandTab)
        menu.addItem(replaceItem)
        visibleItem.title = "Show Only Visible Windows"
        visibleItem.target = self
        visibleItem.action = #selector(toggleVisible)
        menu.addItem(visibleItem)
        menu.delegate = self
        menu.addItem(.separator())
        menu.addItem(withTitle:"Glide Settings…",action:#selector(show),keyEquivalent:",").target = self
        menu.addItem(withTitle:"Quit Glide",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        status.menu = menu
        let edit = NSMenu()
        NSApp.mainMenu = NSMenu()
        NSApp.mainMenu?.addItem(withTitle:"Edit",action:nil,keyEquivalent:"").submenu = edit
        for (title,key) in [("Cut","x"),("Copy","c"),("Paste","v"),("Select All","a")] {
            edit.addItem(withTitle:title,action:NSSelectorFromString(title == "Select All" ? "selectAll:" : title.lowercased()+":"),keyEquivalent:key)
        }
        NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(activated),name:NSWorkspace.didActivateApplicationNotification,object:nil)
        for name in [NSWorkspace.didWakeNotification,NSWorkspace.sessionDidBecomeActiveNotification,NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(resumed),name:name,object:nil)
        }
        if let pid = NSWorkspace.shared.frontmostApplication?.processIdentifier { recent.append(pid) }
        focusHistory.watch(NSWorkspace.shared.frontmostApplication,settings:m)
        var spec = EventTypeSpec(eventClass:OSType(kEventClassKeyboard),eventKind:UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(),{ _,event,_ in
            var id = EventHotKeyID()
            guard GetEventParameter(event,EventParamName(kEventParamDirectObject),EventParamType(typeEventHotKeyID),nil,MemoryLayout<EventHotKeyID>.size,nil,&id) == noErr, id.signature == 0x474C4944 else { return OSStatus(eventNotHandledErr) }
            controller.invoke(id.id == 1 ? 1 : -1, using:controller.m.activeShortcut == StateModel.commandIndex ? .option : controller.m.flags)
            return noErr
        },1,&spec,nil,nil)
        register()
        if m.canPreload { preloadOnce() }
        if !UserDefaults.standard.bool(forKey:"opened") || m.conflict || m.commandUnavailable {
            show()
            UserDefaults.standard.set(true,forKey:"opened")
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool { show(); return true }
    @objc func show() { NSApp.activate(ignoringOtherApps:true); settings.makeKeyAndOrderFront(nil) }
    @objc func activated(_ note:Notification) {
        let active = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        focusHistory.watch(active, settings:m)
        guard let app = active, app.activationPolicy == .regular else { return }
        recent.removeAll { $0 == app.processIdentifier }
        recent.insert(app.processIdentifier,at:0)
        if recent.count > 128 { recent.removeLast() }
    }
    @objc func resumed() {
        guard m.shortcut == StateModel.commandIndex else { return }
        if !commandTab.refresh() { finish(false); register() }
    }
    func applicationWillTerminate(_ notification:Notification) { focusHistory.stop(); unregister() }
    func unregister() {
        retry?.invalidate()
        retry = nil
        commandTab.stop()
        for key in keys { UnregisterEventHotKey(key) }
        keys.removeAll()
    }
    @objc func toggleVisible() {
        m.visibleOnly.toggle()
        visibleItem.state = m.visibleOnly ? .on : .off
    }
    @objc func toggleCommandTab() {
        m.shortcut = m.shortcut == StateModel.commandIndex ? m.fallback : StateModel.commandIndex
        register()
        if m.commandUnavailable { show() }
    }
    func register() {
        unregister()
        replaceItem.state = m.shortcut == StateModel.commandIndex ? .on : .off
        m.commandUnavailable = false
        if m.shortcut == StateModel.commandIndex {
            commandTab.onStep = { [weak self] in self?.invoke($0) }
            commandTab.onRelease = { [weak self] in
                guard let self, !self.pinned, self.trigger == .command else { return }
                self.finish(true)
            }
            commandTab.onFailure = { [weak self] in
                guard let self else { return }
                self.finish(false)
                self.restoreStandard()
            }
            if commandTab.start() {
                m.conflict = false
                if m.secondaryOption { registerStandard(secondary:true) }
                return
            }
            restoreStandard()
            return
        }
        registerStandard()
    }
    private func restoreStandard() {
        unregister()
        // Keep the desired binding intact while the fallback stays usable.
        m.commandUnavailable = true
        m.refresh()
        registerStandard()
        if m.shortcut == StateModel.commandIndex {
            retry = Timer.scheduledTimer(withTimeInterval:m.trusted ? 10 : 2,repeats:true) { [weak self] _ in
                guard let self, self.panel == nil, AXIsProcessTrusted() else { return }
                self.m.refresh()
                self.register()
            }
            retry?.tolerance = 0.4
        }
    }
    private func registerStandard(secondary:Bool = false) {
        for id:UInt32 in [1,2] {
            var key:EventHotKeyRef?
            let result = RegisterEventHotKey(UInt32(kVK_Tab),(secondary ? UInt32(optionKey) : m.modifiers) | (id == 2 ? UInt32(shiftKey) : 0),EventHotKeyID(signature:0x474C4944,id:id),GetApplicationEventTarget(),0,&key)
            guard result == noErr, let key else {
                for ref in keys { UnregisterEventHotKey(ref) }
                keys.removeAll()
                m.conflict = true
                return
            }
            keys.append(key)
        }
        if !secondary && !m.commandUnavailable { m.standardShortcut = m.shortcut }
        m.conflict = false
    }
    @objc func showSwitcher() { invoke(1, stayOpen:true) }
    func advance(_ step:Int) {
        m.step(step)
    }
    func discover(front:pid_t?, preload:Bool = false) -> [Entry] {
        let excluded = Set(m.exclusions)
        let individual = m.individual && AXIsProcessTrusted()
        if preload && !individual { return [] }
        let strict = individual && (preload || m.visibleOnly)
        var apps = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular && ((m.hidden && !strict) || !$0.isHidden) && !excluded.contains(($0.localizedName ?? "").lowercased()) && !excluded.contains(($0.bundleIdentifier ?? "").lowercased())
        }
        apps.sort { a,b in
            if !m.alphabetical {
                let x = a.processIdentifier == front ? -1 : recent.firstIndex(of:a.processIdentifier) ?? 999
                let y = b.processIdentifier == front ? -1 : recent.firstIndex(of:b.processIdentifier) ?? 999
                if x != y { return x < y }
            }
            return (a.localizedName ?? "") < (b.localizedName ?? "")
        }
        let bases = apps.map { app in
            let name = app.localizedName ?? "App"
            return Entry(name:name,title:name,icon:app.icon ?? NSImage(),app:app)
        }
        var entries = individual ? WindowBatch(bases).collect(bases,minimized:!strict) : bases
        if individual {
            let stack = stackingOrder()
            let all = !strict && (m.otherSpaces || m.windowless) ? Set(stackingOrder(includeOffscreen:true)) : Set(stack)
            var filter = m.filter
            if preload { filter.visibleOnly = true }
            entries = filter.apply(entries,stack:stack,all:all)
            if !m.alphabetical {
                entries = orderedEntries(entries,stack:m.recentOrder ? focusHistory.order(stack) : stack)
            }
            if preload { return entries }
            if m.shots && m.style == 1 && m.reusePreviews && CGPreflightScreenCaptureAccess() {
                m.previewCache.restore(&entries,visible:Set(stack))
            } else { m.previewCache.clear() }
        } else { m.previewCache.clear() }
        return entries
    }

    func preloadOnce() {
        guard m.canPreload, AXIsProcessTrusted(), CGPreflightScreenCaptureAccess() else { return }
        let catalog = previewCatalog()
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        var candidates = Array(discover(front:front,preload:true).prefix(24))
        let targets = candidates.compactMap(PreviewTarget.init)
        guard !targets.isEmpty else { catalog.cancel(); return }
        m.previewCache.preload = Task { @MainActor [weak self] in
            guard !Task.isCancelled else { return }
            var done = Set<UUID>()
            await thumbnails(targets,catalog:catalog) { id,image in
                guard !Task.isCancelled, let i = candidates.firstIndex(where: { $0.id == id }) else { return }
                candidates[i].shot = image
                done.insert(id)
            }
            guard !Task.isCancelled, let self, self.m.canPreload, self.panel == nil else { return }
            self.m.previewCache.preload = nil
            self.m.previewCache.save(candidates,refreshed:done)
        }
    }
    func invoke(_ step:Int, stayOpen:Bool = false, using flags:NSEvent.ModifierFlags = .command) {
        if panel != nil { advance(step); return }
        if let closingPanel { retire(closingPanel) }
        let catalog = m.shots && m.style == 1 ? previewCatalog() : nil
        pinned = stayOpen
        trigger = flags
        let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
        refreshed.removeAll()
        m.previewCache.preload?.cancel()
        m.previewCache.preload = nil
        let entries = discover(front:front)
        m.entries = entries
        guard !m.entries.isEmpty else { catalog?.cancel(); NSSound.beep(); return }
        m.index = m.entries.firstIndex { $0.app?.processIdentifier == front } ?? (step > 0 ? -1 : 0)
        m.step(step)
        present(catalog:catalog)
    }
    func present(catalog:PreviewCatalog? = nil) {
        let screen = (m.pointer ? NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } : NSScreen.main) ?? NSScreen.screens[0]
        let frame = screen.visibleFrame
        m.grid = WindowGrid(count:m.entries.count,style:m.style,size:m.size,screen:frame.size)
        let p = Panel(contentRect:.zero,styleMask:[.nonactivatingPanel,.borderless],backing:.buffered,defer:false)
        panel = p
        if !m.grid.scrolls { loadSnapshots(m.entries.indices,catalog:catalog) }
        else { catalog?.cancel() }
        p.acceptsMouseMovedEvents = true
        p.isFloatingPanel = true
        p.level = .popUpMenu
        p.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.transient]
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.hidesOnDeactivate = false
        p.animationBehavior = .none
        let host = NSHostingView(rootView:Overlay(model:m,choose:{ [weak self, weak p] i in
            guard let self, let p, self.panel === p, self.m.entries.indices.contains(i) else { return }
            self.m.index = i
            self.finish(true)
        },action:{ [weak self,weak p] action,index in
            guard let self, let p, self.panel === p else { return }
            if self.m.hasButton(action) { self.perform(action,at:index) }
        },visible:{ [weak self,weak p] range in
            guard let self, let p, self.panel === p else { return }
            self.loadSnapshots(range)
        }))
        host.wantsLayer = true
        host.sizingOptions = [.intrinsicContentSize]
        p.install(host,size:host.intrinsicContentSize,center:NSPoint(x:frame.midX,y:frame.midY))
        monitor = NSEvent.addLocalMonitorForEvents(matching:[.keyDown,.flagsChanged]) { e in
            if e.type == .flagsChanged {
                if !self.pinned && !e.modifierFlags.isSuperset(of:self.trigger) { self.finish(true) }
                return e
            }
            if let action = WindowAction(rawValue:Int(e.keyCode)), e.modifierFlags.intersection([.control,.command,.option,.shift]).subtracting(self.pinned ? [] : self.trigger).isSubset(of:.shift) {
                if self.m.hasKey(action) && !e.isARepeat { self.perform(action,at:self.m.index) }
                return nil
            }
            switch e.keyCode {
            case 48: self.advance(e.modifierFlags.contains(.shift) ? -1 : 1)
            case 53: self.finish(false)
            case 36,76: self.finish(true)
            case 123: self.advance(-1)
            case 126: self.m.index = self.m.grid.vertical(self.m.index,-1)
            case 124: self.advance(1)
            case 125: self.m.index = self.m.grid.vertical(self.m.index,1)
            default: return e
            }
            return nil
        }
        // Let the first capture join the panel fade, without delaying keyboard
        // input or waiting indefinitely on a protected or unavailable window.
        let cold = capture != nil && m.recording && !m.entries.contains { $0.shot != nil }
        p.alphaValue = 0
        p.ignoresMouseEvents = cold
        p.makeKeyAndOrderFront(nil)
        if cold {
            DispatchQueue.main.asyncAfter(deadline:.now()+0.08) { [weak self, weak p] in
                if let p { self?.reveal(p) }
            }
        } else { reveal(p) }
        timer = Timer.scheduledTimer(withTimeInterval:0.08,repeats:true) { _ in
            #if REVIEW
            if CommandLine.arguments.contains("--review") { return }
            #endif
            if !p.isKeyWindow { self.finish(false) }
            else if !self.pinned && !NSEvent.modifierFlags.isSuperset(of:self.trigger) { self.finish(true) }
        }
    }
    func reveal(_ p:Panel) {
        guard panel === p, !p.revealed else { return }
        p.revealed = true
        p.ignoresMouseEvents = false
        p.transition(entering:true,animated:m.animation != nil)
    }
    func retire(_ p:Panel) {
        guard closingPanel === p else { return }
        closingPanel = nil
        p.orderOut(nil)
        p.contentView = nil
        if panel == nil { m.entries = [] }
    }
    func loadSnapshots(_ range:Range<Int>, catalog:PreviewCatalog? = nil) {
        capture?.cancel()
        capture = nil
        guard m.shots && m.style == 1 else { return }
        for i in m.entries.indices where !range.contains(i) && m.entries[i].shot != nil { m.entries[i].shot = nil; refreshed.remove(m.entries[i].id) }
        let order = range.contains(m.index) ? [m.index] + range.filter { $0 != m.index } : Array(range)
        let items = order.compactMap { i -> PreviewTarget? in
            let entry = m.entries[i]
            return refreshed.contains(entry.id) ? nil : PreviewTarget(entry)
        }
        guard !items.isEmpty else { return }
        let source = catalog ?? previewCatalog()
        capture = Task.detached(priority:.userInitiated) { [weak self] in
            await thumbnails(items,catalog:source) { [weak self] id,image in
                guard let self, !Task.isCancelled, let i = self.m.entries.firstIndex(where: { $0.id == id }),
                      self.m.entries[i].app?.isHidden == false else { return }
                self.refreshed.insert(id)
                self.m.entries[i].shot = image
                if let p = self.panel { self.reveal(p) }
            }
        }
    }
    func finish(_ commit:Bool) {
        guard let p = panel else { return }
        panel = nil
        timer?.invalidate(); timer = nil
        capture?.cancel(); capture = nil
        if let monitor { NSEvent.removeMonitor(monitor); self.monitor = nil }
        if m.reusePreviews && m.shots && m.individual && m.style == 1 {
            m.previewCache.save(m.entries,refreshed:refreshed)
        }
        let choice = m.entries[m.index]
        p.ignoresMouseEvents = true
        p.resignKey()
        closingPanel = p
        p.transition(entering:false,animated:p.revealed && m.animation != nil) { [weak self,weak p] in
            if let p { self?.retire(p) }
        }
        if commit { focusHistory.touch(choice.number); choice.activate() }
    }
}
extension Controller:NSMenuDelegate {
    func menuNeedsUpdate(_ menu:NSMenu) {
        visibleItem.state = m.visibleOnly ? .on : .off
        visibleItem.isHidden = !m.individual
    }
}
let controller = Controller()
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.delegate = controller
app.run()
