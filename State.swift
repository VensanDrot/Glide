import SwiftUI
import Carbon

final class StateModel: ObservableObject {
    @AppStorage("style") var style = 0
    @AppStorage("accent") var accent = 0
    @AppStorage("size") var size = 1
    @AppStorage("motion") var motion = true
    @AppStorage("windows") var individual = false
    @AppStorage("preloadAtLaunch") var preloadAtLaunch = false
    var canPreload: Bool { preloadAtLaunch && reusePreviews && shots && individual && style == 1 && recording && trusted }
    let previewCache = PreviewCache()
    @AppStorage("reusePreviews") var reusePreviews = true
    @AppStorage("shots") var shots = false
    @AppStorage("visibleOnly") var visibleOnly = true
    @AppStorage("hoverSelect") var hoverSelect = true
    @AppStorage("otherSpaces") var otherSpaces = true
    @AppStorage("windowless") var windowless = true
    @AppStorage("recentOrder") var recentOrder = true
    @AppStorage("secondaryOption") var secondaryOption = true
    @AppStorage("actionButtons") var actionButtons = true
    @AppStorage("actionKeys") var actionKeys = true
    @AppStorage("buttonMask") var buttonMask = 7
    @AppStorage("keyMask") var keyMask = 15
    var filter:WindowFilter { WindowFilter(visibleOnly:visibleOnly,minimized:minimized,hidden:hidden,otherSpaces:otherSpaces,windowless:windowless) }
    func hasKey(_ action:WindowAction) -> Bool { actionKeys && keyMask & action.bit != 0 }
    func hasButton(_ action:WindowAction) -> Bool { actionButtons && buttonMask & action.bit != 0 }
    @AppStorage("hidden") var hidden = true
    @AppStorage("minimized") var minimized = true
    @AppStorage("excluded") var excluded = ""
    @AppStorage("shortcut") var shortcut = 0
    @AppStorage("standardShortcut") var standardShortcut = 0
    @Published var commandUnavailable = false
    static let commandIndex = 3
    @AppStorage("pointer") var pointer = true
    @AppStorage("sort") var alphabetical = false
    @Published var entries = [Entry]()
    private(set) var pointerSelection = false
    @Published var index = 0 { didSet { pointerSelection = false } }
    func hover(at point:CGPoint) {
        guard hoverSelect, let next = grid.hoverIndex(at:point),
              entries.indices.contains(next), next != index else { return }
        index = next
        pointerSelection = true
    }
    var grid = WindowGrid(count:1,style:0,size:1,screen:CGSize(width:1280,height:800))
    @Published var trusted = AXIsProcessTrusted()
    @Published var recording = CGPreflightScreenCaptureAccess()
    @Published var conflict = false
    var colors: [Color] { [Color(red:0.54,green:0.47,blue:1),.teal,.orange,.pink,.blue] }
    var tint: Color { colors[accent] }
    var animation: Animation? { motion && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .easeOut(duration: 0.16) : nil }
    var fallback: Int { (0..<Self.commandIndex).contains(standardShortcut) ? standardShortcut : 0 }
    var activeShortcut: Int { commandUnavailable ? fallback : shortcut }
    var flags: NSEvent.ModifierFlags { [.option,.control,[.control,.option],.command][activeShortcut] }
    var modifiers: UInt32 { UInt32([optionKey,controlKey,controlKey | optionKey,cmdKey][activeShortcut]) }
    let keys = ["⌥ Tab","⌃ Tab","⌃ ⌥ Tab","⌘ Tab"]
    var exclusions: [String] { excluded.split(separator:",").map { $0.trimmingCharacters(in:.whitespaces).lowercased() }.filter { !$0.isEmpty } }
    func refresh() {
        trusted = AXIsProcessTrusted()
        recording = CGPreflightScreenCaptureAccess()
    }
    func step(_ delta: Int) {
        guard !entries.isEmpty else { return }
        index = ((index + delta) % entries.count + entries.count) % entries.count
    }
}
