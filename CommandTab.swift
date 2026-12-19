import AppKit
import Carbon

// Main-thread ownership. A separate run loop keeps window queries and rendering
// out of the system's event delivery path.
final class CommandTab {
    private var worker:ShortcutWorker?
    private let guardProcess = ShortcutGuard()
    var onStep: ((Int) -> Void)?
    var onRelease: (() -> Void)?
    var onFailure: (() -> Void)?

    static func direction(flags: CGEventFlags, keyCode: @autoclosure () -> Int64) -> Int? {
        guard flags.contains(.maskCommand),
              flags.intersection([.maskControl,.maskAlternate,.maskSecondaryFn]).isEmpty,
              keyCode() == Int64(kVK_Tab) else { return nil }
        return flags.contains(.maskShift) ? -1 : 1
    }

    func start() -> Bool {
        stop()
        guard AXIsProcessTrusted() else { return false }
        let next = ShortcutWorker()
        next.deliver = { [weak self,weak next] event in
            guard let self, let next, self.worker === next else { return }
            switch event {
            case .step(let n): self.onStep?(n)
            case .release: self.onRelease?()
            case .failed: self.onFailure?()
            }
        }
        worker = next
        guardProcess.onFailure = { [weak self] in self?.onFailure?() }
        guard next.start(), guardProcess.start() else { stop(); return false }
        return true
    }

    func refresh() -> Bool {
        guard let worker, worker.enabled, AXIsProcessTrusted() else { return false }
        return guardProcess.refresh()
    }

    func stop() {
        guardProcess.stop()
        worker?.stop()
        worker = nil
    }
    deinit { stop() }
}

private final class ShortcutWorker: @unchecked Sendable {
    enum Event { case step(Int), release, failed }
    var deliver:((Event)->Void)?
    private var port:CFMachPort?
    private var loop:CFRunLoop?
    private let ready = DispatchSemaphore(value:0)
    private let ended = DispatchSemaphore(value:0)
    private var cycling = false
    private var swallowTabUp = false
    var enabled:Bool { port.map { CFMachPortIsValid($0) && CGEvent.tapIsEnabled(tap:$0) } ?? false }

    func start() -> Bool {
        let thread = Thread { [self] in run() }
        thread.name = "Glide Command-Tab"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        return enabled
    }

    private func run() {
        defer { ended.signal() }
        let mask = [CGEventType.keyDown,.keyUp,.flagsChanged].reduce(CGEventMask(0)) {
            $0 | (CGEventMask(1) << $1.rawValue)
        }
        guard let tap = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.headInsertEventTap,
            options:.defaultTap,eventsOfInterest:mask,callback:{ _,type,event,context in
                guard let context else { return Unmanaged.passUnretained(event) }
                let owner = Unmanaged<ShortcutWorker>.fromOpaque(context).takeUnretainedValue()
                return owner.consume(type,event) ? nil : Unmanaged.passUnretained(event)
            },userInfo:Unmanaged.passUnretained(self).toOpaque()),
            let source = CFMachPortCreateRunLoopSource(nil,tap,0) else { ready.signal(); return }
        let current = CFRunLoopGetCurrent()!
        loop = current
        port = tap
        CFRunLoopAddSource(current,source,.commonModes)
        CGEvent.tapEnable(tap:tap,enable:true)
        ready.signal()
        CFRunLoopRun()
        CGEvent.tapEnable(tap:tap,enable:false)
        CFMachPortInvalidate(tap)
        CFRunLoopRemoveSource(current,source,.commonModes)
        send(.failed)
    }

    private func send(_ event:Event) {
        DispatchQueue.main.async { [weak self] in self?.deliver?(event) }
    }

    private func consume(_ type:CGEventType,_ event:CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            cycling = false
            swallowTabUp = false
            if type == .tapDisabledByTimeout, let port {
                CGEvent.tapEnable(tap:port,enable:true)
                if enabled { return false }
            }
            send(.failed)
        case .flagsChanged:
            if cycling && !event.flags.contains(.maskCommand) {
                cycling = false
                send(.release)
            }
        case .keyUp:
            if swallowTabUp && event.getIntegerValueField(.keyboardEventKeycode) == Int64(kVK_Tab) {
                swallowTabUp = false
                return true
            }
        case .keyDown:
            if let step = CommandTab.direction(flags:event.flags,keyCode:event.getIntegerValueField(.keyboardEventKeycode)) {
                cycling = true
                swallowTabUp = true
                send(.step(step))
                return true
            }
        default: break
        }
        return false
    }

    func stop() {
        if let loop {
            CFRunLoopPerformBlock(loop,CFRunLoopMode.defaultMode.rawValue) { CFRunLoopStop(loop) }
            CFRunLoopWakeUp(loop)
        }
        ended.wait()
    }
}
