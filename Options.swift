import SwiftUI

struct WindowFilter {
    var visibleOnly: Bool
    var minimized: Bool
    var hidden: Bool
    var otherSpaces: Bool
    var windowless: Bool

    func include(onScreen:Bool, offScreen:Bool, isMinimized:Bool, isHidden:Bool, appOnly:Bool) -> Bool {
        if visibleOnly { return onScreen && !appOnly && !isMinimized && !isHidden }
        if isHidden && !hidden { return false }
        if isMinimized && !minimized { return false }
        if appOnly { return windowless }
        return onScreen || isMinimized || isHidden || (otherSpaces && offScreen)
    }

    func apply(_ entries:[Entry], stack:[CGWindowID], all:Set<CGWindowID>) -> [Entry] {
        let live = Set(stack)
        var seen = Set<CGWindowID>()
        var emptyApps = Set<pid_t>()
        let hasWindow = Set(entries.compactMap { item -> pid_t? in
            guard let number = item.number, live.contains(number) || all.contains(number) || item.minimized else { return nil }
            return item.app?.processIdentifier
        })
        var result = entries.filter { item in
            let onScreen = item.number.map(live.contains) ?? false
            let other = item.number.map(all.contains) ?? false
            let appOnly = item.number == nil && item.window == nil
            guard include(onScreen:onScreen,offScreen:other,isMinimized:item.minimized,
                          isHidden:item.app?.isHidden == true,appOnly:appOnly) else { return false }
            if let id = item.number { return seen.insert(id).inserted }
            guard let pid = item.app?.processIdentifier else { return false }
            return !hasWindow.contains(pid) && emptyApps.insert(pid).inserted
        }
        if !visibleOnly && windowless {
            // A desktop accessibility element alone does not make Finder a windowed app.
            for item in entries {
                guard let app = item.app, !hasWindow.contains(app.processIdentifier),
                      !app.isHidden || hidden, emptyApps.insert(app.processIdentifier).inserted else { continue }
                result.append(Entry(name:item.name,title:item.name,icon:item.icon,app:app))
            }
        }
        return result
    }
}

extension WindowAction {
    var bit:Int {
        switch self { case .minimize: return 1; case .close: return 2; case .quit: return 4; case .hide: return 8 }
    }
    var name:String {
        switch self { case .minimize: return "Minimize window"; case .close: return "Close window"; case .quit: return "Quit app"; case .hide: return "Hide app" }
    }
    var key:String {
        switch self { case .minimize: return "M"; case .close: return "W"; case .quit: return "Q"; case .hide: return "H" }
    }
}

struct Preference:View {
    let label:String
    @Binding var value:Bool
    init(_ label:String,_ value:Binding<Bool>) { self.label = label; _value = value }
    var body:some View {
        Toggle(isOn:$value) { HStack { Text(label); Spacer() } }.toggleStyle(.switch)
    }
}

struct WindowsPane:View {
    @ObservedObject var m:StateModel
    private func effective(_ preference:Binding<Bool>, needsWindows:Bool = true) -> Binding<Bool> {
        let enabled = m.individual ? !m.visibleOnly : !needsWindows
        return Binding(get: { enabled && preference.wrappedValue },set: { if enabled { preference.wrappedValue = $0 } })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:11) {
            Preference("Switch individual windows",$m.individual)
            if m.individual && !m.trusted {
                Text("Allow window control in Privacy to enable window filters.").foregroundStyle(.secondary)
            }
            Preference("Show only visible windows",$m.visibleOnly).disabled(!m.individual)
            Text(!m.individual ? "App mode shows one entry per running app." : m.visibleOnly
                 ? "Only windows on the current Space appear. Turn this off to use the saved filters below."
                 : "Choose which additional windows and apps appear alongside visible windows.")
                .foregroundStyle(.secondary).font(.callout).fixedSize(horizontal:false,vertical:true)
            Divider()
            Group {
                Preference("Include minimized windows",effective($m.minimized)).disabled(!m.individual)
                Preference("Include hidden apps",effective($m.hidden,needsWindows:false))
                Preference("Include windows on other Spaces",effective($m.otherSpaces)).disabled(!m.individual)
                Preference("Include apps without windows",effective($m.windowless)).disabled(!m.individual)
            }.disabled(m.individual && m.visibleOnly)
            Divider()
            Preference("Sort apps alphabetically",$m.alphabetical)
            Preference("Use recent window order",$m.recentOrder).disabled(m.alphabetical || !m.individual)
            Divider()
            Text("Excluded apps").font(.headline)
            TextField("Safari, Messages",text:$m.excluded)
            Text("Separate app names or bundle IDs with commas.").foregroundStyle(.secondary).font(.callout)
        }
    }
}

struct ActionsPane:View {
    @ObservedObject var m:StateModel
    private func flag(_ action:WindowAction, _ bits:Binding<Int>) -> Binding<Bool> {
        Binding(get:{ bits.wrappedValue & action.bit != 0 },set:{ enabled in
            bits.wrappedValue = enabled ? bits.wrappedValue | action.bit : bits.wrappedValue & ~action.bit
        })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:15) {
            Preference("Select windows on hover",$m.hoverSelect)
            Preference("Show action buttons",$m.actionButtons)
            Preference("Enable action shortcuts",$m.actionKeys)
            Divider()
            HStack {
                Text("While the switcher is open").font(.headline)
                Spacer()
                Text("Button").frame(width:86)
                Text("Shortcut").frame(width:86)
            }
            ForEach([WindowAction.minimize,.close,.hide,.quit],id:\.self) { action in
                HStack {
                    Image(systemName:action.symbol).foregroundStyle(.secondary).frame(width:22)
                    Text(action.name)
                    Spacer()
                    Text(action.key).font(.system(.body,design:.monospaced)).foregroundStyle(.secondary).frame(width:22,height:20).background(.quaternary,in:RoundedRectangle(cornerRadius:5))
                    Toggle(action.name+" button",isOn:flag(action,$m.buttonMask)).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        .frame(width:86).disabled(!m.actionButtons)
                    Toggle(action.name+" shortcut",isOn:flag(action,$m.keyMask)).labelsHidden().toggleStyle(.switch).controlSize(.small)
                        .frame(width:86).disabled(!m.actionKeys)
                }
            }
            Divider()
            Text("Close and minimize apply to one window. Hide and quit apply to the entire app. Unavailable buttons stay hidden.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }
    }
}
