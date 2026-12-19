import SwiftUI
import AppKit
import Carbon

enum WindowAction: Int, CaseIterable {
    case minimize = 46, hide = 4, quit = 12, close = 13
    var title: String {
        switch self {
        case .minimize: return "Minimize window (M)"
        case .hide: return "Hide app (H)"
        case .quit: return "Quit app (Q)"
        case .close: return "Close window (W)"
        }
    }
    var symbol: String {
        switch self {
        case .minimize: return "minus"
        case .hide: return "eye.slash"
        case .quit: return "power"
        case .close: return "xmark"
        }
    }
    var wholeApp:Bool { self == .hide || self == .quit }

    func available(_ entry:Entry) -> Bool {
        guard let app = entry.app, !app.isTerminated else { return false }
        switch self {
        case .close: return entry.window != nil
        case .minimize: return entry.window != nil && !entry.minimized
        case .quit: return app.bundleIdentifier != "com.apple.finder"
        case .hide: return !app.isHidden
        }
    }

    func perform(_ entry:Entry) -> Bool {
        guard available(entry), let app = entry.app else { return false }
        switch self {
        case .hide: return app.hide()
        case .quit: return app.terminate()
        case .minimize:
            guard let w = entry.window else { return false }
            return AXUIElementSetAttributeValue(w,kAXMinimizedAttribute as CFString,kCFBooleanTrue) == .success
        case .close:
            guard let w = entry.window, let b:AXUIElement = attribute(w,kAXCloseButtonAttribute) else { return false }
            return AXUIElementPerformAction(b,kAXPressAction as CFString) == .success
        }
    }
}

extension Controller {
    func perform(_ action:WindowAction, at index:Int) {
        guard let p = panel, m.entries.indices.contains(index) else { return }
        let item = m.entries[index]
        guard action.perform(item) else { NSSound.beep(); return }
        let remaining = m.entries.filter {
            action.wholeApp ? $0.app?.processIdentifier != item.app?.processIdentifier : $0.id != item.id
        }
        guard !remaining.isEmpty else { finish(false); return }
        capture?.cancel()
        let screen = p.screen?.visibleFrame ?? p.frame
        let grid = WindowGrid(count:remaining.count,style:m.style,size:m.size,screen:screen.size)
        m.grid = grid
        m.index = min(index,remaining.count-1)
        withAnimation(m.animation == nil ? nil : .easeInOut(duration:0.14)) { m.entries = remaining }
        let gridSize = CGSize(width:ceil(grid.viewport.width)+20,height:ceil(grid.viewport.height)+20)
        let size = p.outerSize(gridSize)
        p.tiles.subviews.first?.frame = NSRect(x:(p.tiles.bounds.width-gridSize.width)/2,y:(p.tiles.bounds.height-gridSize.height)/2,width:gridSize.width,height:gridSize.height)
        let frame = NSRect(x:screen.midX-size.width/2,y:screen.midY-size.height/2,width:size.width,height:size.height).integral
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = m.animation == nil ? 0 : 0.14
            p.animator().setFrame(frame,display:true)
        }
        loadSnapshots(grid.scrolls ? grid.visible(at:CGFloat(m.index / grid.columns)*grid.pitch) : remaining.indices)
    }
}
