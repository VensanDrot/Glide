import SwiftUI
import ServiceManagement

struct Landscape: View {
    var body: some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            ctx.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(red:0.23,green:0.23,blue:0.58),Color(red:0.74,green:0.57,blue:0.93),Color(red:1,green:0.69,blue:0.51)]),startPoint:.zero,endPoint:CGPoint(x:w*0.2,y:h*0.82)))
            ctx.fill(Path(ellipseIn:CGRect(x:w*0.76,y:h*0.12,width:49,height:49)),with:.color(.white.opacity(0.75)))
            for i in 0..<3 {
                var p = Path()
                p.move(to:CGPoint(x:0,y:h))
                for x in stride(from:0.0,through:Double(w)+2,by:2) {
                    let y = 0.57 + Double(i)*0.14 + sin(x/91+Double(i)*2)*0.13 + cos(x/46)*0.04
                    p.addLine(to:CGPoint(x:x,y:h*y))
                }
                p.addLine(to:CGPoint(x:w,y:h))
                ctx.fill(p,with:.color([Color.indigo.opacity(0.5),Color(red:0.24,green:0.24,blue:0.55),Color(red:0.13,green:0.14,blue:0.34)][i]))
            }
        }
    }
}

let samples = ["Maps","Messages","Notes","Music","Mail"].map { name in
    Entry(name:name,title:name,icon:NSWorkspace.shared.icon(forFile:(name == "Safari" ? "/Applications/" : "/System/Applications/")+name+".app"))
}

struct SettingsView: View {
    @ObservedObject var m: StateModel
    var register: ()->Void
    var preview: ()->Void
    @State private var page = 0
    @State private var pick = 1
    @State private var previews = [Entry]()
    @State private var loading = false
    @State private var empty = false
    private var displayed:[Entry] {
        if m.style == 1 && !previews.isEmpty { return previews }
        return Array(samples.prefix(m.style == 0 ? 5 : 3))
    }
    private func clearPreviews() {
        loading = false
        previews = []
        empty = false
    }
    @MainActor private func loadPreviews() async {
        guard loading && m.recording && m.shots && m.style == 1 else { return }
        let excluded = Set(m.exclusions)
        let apps = NSWorkspace.shared.runningApplications.compactMap { app -> Entry? in
            let name = app.localizedName ?? "App"
            guard app.activationPolicy == .regular, !app.isHidden, !excluded.contains(name.lowercased()),
                  !excluded.contains((app.bundleIdentifier ?? "").lowercased()) else { return nil }
            return Entry(name:name,title:name,icon:app.icon ?? NSImage(),app:app)
        }
        var found = [Entry]()
        await thumbnails(apps.compactMap(PreviewTarget.init),catalog:previewCatalog(),limit:3) { id,image in
            if var item = apps.first(where: { $0.id == id }) {
                item.shot = image
                found.append(item)
            }
        }
        guard !Task.isCancelled, loading else { return }
        withAnimation(m.animation) {
            previews = found
            pick = min(pick,max(0,found.count-1))
            empty = found.isEmpty
            loading = false
        }
    }
    @State private var login = SMAppService.mainApp.status == .enabled
    @State private var warning = ""
    let pages = ["Appearance","Controls","Windows","Privacy","Actions"]
    let symbols = ["paintpalette","keyboard","macwindow.on.rectangle","lock.shield","cursorarrow.click"]
    var body: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:5) {
                HStack {
                    Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:40,height:40)
                    Text("Glide").font(.system(size:22,weight:.bold,design:.rounded))
                }.padding(.bottom,19)
                ForEach([0,1,2,4,3],id:\.self) { i in
                    Button { withAnimation(m.animation) { page = i }; m.refresh() } label: {
                        HStack { Image(systemName:symbols[i]).frame(width:23); Text(pages[i]); Spacer() }
                            .padding(9).contentShape(Rectangle()).background(page == i ? m.tint.opacity(0.21) : .clear,in:RoundedRectangle(cornerRadius:9))
                    }.buttonStyle(.plain).accessibilityAddTraits(page == i ? .isSelected : [])
                }
                Spacer()
                Button("Quit Glide") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary).padding(9)
            }.padding(.horizontal,14).padding(.vertical,24).frame(width:184).background(.thinMaterial)
            Divider()
            VStack(alignment:.leading,spacing:page == 3 ? 11 : 16) {
                HStack { Text(pages[page]).font(.system(size:24,weight:.bold,design:.rounded)); Spacer(); Button("Show Switcher",action:preview) }
                Group {
                    if page == 0 {
                        ZStack {
                            Landscape()
                            Strip(model:m,items:displayed,selected:pick,scale:[0.73,0.83,0.91][m.size],sample:true) { pick = $0 }.shadow(color:.black.opacity(0.32),radius:14,y:9)
                        }.frame(height:215).clipShape(RoundedRectangle(cornerRadius:18)).animation(m.animation,value:m.style).animation(m.animation,value:m.size)
                        HStack { Text("Layout"); Spacer(); Picker("Layout",selection:$m.style) {
                            Text("Icons").tag(0); Text("Thumbnails").tag(1); Text("List").tag(2)
                        }.labelsHidden().pickerStyle(.segmented).onChange(of:m.style) { clearPreviews(); pick = min(pick,2) }.frame(width:300) }
                        HStack { Text("Size"); Spacer()
                            Picker("Size",selection:$m.size) { Text("Small").tag(0); Text("Medium").tag(1); Text("Large").tag(2) }.labelsHidden().pickerStyle(.segmented).frame(width:240)
                        }
                        HStack { Text("Selection color"); Spacer()
                            HStack {
                                ForEach(0..<5) { i in
                                    Button { withAnimation(m.animation) { m.accent = i } } label: {
                                        Circle().fill(m.colors[i]).frame(width:24,height:24).overlay { if m.accent == i { Image(systemName:"checkmark").bold().foregroundStyle(.white) } }
                                    }.buttonStyle(.plain).accessibilityLabel(["Iris","Teal","Orange","Pink","Blue"][i]).accessibilityAddTraits(m.accent == i ? .isSelected : [])
                                }
                            }
                        }
                        HStack { Text("Animate transitions"); Spacer(); Toggle("Animate transitions",isOn:$m.motion).labelsHidden() }
                        if m.style == 1 {
                            HStack {
                                Text(!previews.isEmpty ? "Snapshots of your open apps" : empty ? "No windows available. Showing samples." : "Sample windows").foregroundStyle(.secondary)
                                Spacer()
                                if !m.recording || !m.shots {
                                    Button("Set up window previews…") { m.refresh(); withAnimation(m.animation) { page = 3 } }
                                } else if previews.isEmpty {
                                    Button(loading ? "Loading…" : "Preview my windows") { loading = true }.disabled(loading)
                                } else {
                                    Button("Hide previews") { withAnimation(m.animation) { clearPreviews() } }
                                }
                            }.task(id:loading) { await loadPreviews() }
                            .onDisappear { clearPreviews() }
                            .onReceive(NotificationCenter.default.publisher(for:NSWindow.didResignKeyNotification)) { _ in clearPreviews() }
                        } else {
                            Text("Click an icon to try the selection. Glide follows Reduce Motion.").foregroundStyle(.secondary)
                        }
                    } else if page == 1 {
                        Picker("Switch forward",selection:Binding(get:{ m.shortcut },set:{ value in
                            m.shortcut = value
                            register()
                        })) {
                            ForEach(m.keys.indices,id: \.self) { i in
                                Text(i == StateModel.commandIndex ? "⌘ Tab — Replace macOS switcher" : m.keys[i]).tag(i)
                            }
                        }
                        if m.commandUnavailable {
                            HStack {
                                Text(m.trusted ? "Glide couldn’t take over ⌘ Tab. Using \(m.keys[m.fallback]) while it retries." : "Using \(m.keys[m.fallback]) until ⌘ Tab is available. Allow window control in Privacy.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                                Spacer()
                                Button("Retry",action:register)
                                Button("Privacy…") { m.refresh(); withAnimation(m.animation) { page = 3 } }
                            }
                        } else {
                            Text(m.shortcut == StateModel.commandIndex ? "Choose another shortcut or quit Glide to restore the macOS switcher." : "Choosing ⌘ Tab replaces the macOS switcher using a keyboard filter. Glide never saves keystrokes.").foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                        }
                        if m.conflict { Text("Shortcut unavailable. Pause any other switcher or choose another shortcut.").foregroundStyle(.orange); Button("Try again",action:register) }
                        Divider()
                        LabeledContent("Switch backward",value:"Shift + "+m.keys[m.activeShortcut])
                        LabeledContent("Move selection",value:"Arrow keys")
                        LabeledContent("Open selection",value:"Release modifiers or press Return")
                        LabeledContent("Cancel",value:"Esc")
                        if m.shortcut == StateModel.commandIndex {
                            Preference("Also switch with ⌥ Tab",$m.secondaryOption)
                                .disabled(m.commandUnavailable).onChange(of:m.secondaryOption) { register() }
                        }
                        Divider()
                        Preference("Show on display with pointer",$m.pointer)
                        Preference("Start at login",$login).onChange(of:login) {
                            do {
                                if login { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                                warning = SMAppService.mainApp.status == .requiresApproval ? "Approve Glide in Login Items." : ""
                            } catch { warning = error.localizedDescription; login = SMAppService.mainApp.status == .enabled }
                        }
                        Text(warning)
                    } else if page == 2 {
                        WindowsPane(m:m)
                    } else if page == 4 {
                        ActionsPane(m:m)
                    } else {
                        Text("Glide works locally. App switching needs no special permissions. Preferences and your exclusion list are saved on this Mac.")
                        Divider()
                        permission(ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion:27,minorVersion:3,patchVersion:0)) ? "System & App Protection Override" : "Accessibility","For individual windows and ⌘ Tab, open this setting, click + and select Glide under Recently Requested. This grants broad control of other apps.",m.trusted,"Accessibility")
                        Toggle("Use individual windows",isOn:$m.individual)
                        Divider()
                        permission("Screen Recording","Allows access to screen contents. Glide requests still images for matching visible windows only in thumbnail mode.",m.recording,"ScreenCapture")
                        Toggle("Load window snapshots",isOn:$m.shots)
                        Toggle("Reuse window previews in memory for 30 seconds",isOn:$m.reusePreviews).disabled(!m.shots || !m.individual)
                        Toggle("Preload visible previews once at launch",isOn:$m.preloadAtLaunch)
                            .disabled(!m.shots || !m.individual || !m.reusePreviews || m.style != 1)
                        Button("Refresh permissions") { m.refresh(); if m.commandUnavailable { register() } }
                    }
                }.id(page).transition(.opacity)
                Spacer(minLength:0)
            }.animation(m.animation,value:m.shortcut).animation(m.animation,value:m.visibleOnly).animation(m.animation,value:m.individual).toggleStyle(.switch).controlSize(.regular).padding(28).frame(width:616,alignment:.leading).tint(m.tint)
        }.onChange(of:m.reusePreviews) { m.previewCache.clear() }
        .onChange(of:m.preloadAtLaunch) { m.previewCache.clear() }
        .onChange(of:m.shots) { m.previewCache.clear(); clearPreviews() }
        .onChange(of:m.individual) { m.previewCache.clear() }
        .onChange(of:m.excluded) { m.previewCache.clear() }
        .onChange(of:m.style) { m.previewCache.clear() }
        .onChange(of:m.recording) { if !m.recording { m.previewCache.clear(); clearPreviews() } }
        .frame(width:801,height:562).background(Color(nsColor:.windowBackgroundColor)).onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in m.refresh() }
    }
    func permission(_ title:String,_ detail:String,_ allowed:Bool,_ pane:String)->some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(title).font(.headline); Spacer()
                Text(allowed ? "Allowed" : "Off").foregroundStyle(.secondary)
                Button("Open Settings") {
                    if !allowed {
                        if pane == "Accessibility" { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String:true] as CFDictionary) }
                        else { _ = CGRequestScreenCaptureAccess() }
                    }
                    let modern = pane == "Accessibility" && ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(majorVersion:27,minorVersion:3,patchVersion:0))
                    let destination = modern ? "com.apple.settings.PrivacySecurity.extension" : "com.apple.preference.security?Privacy_"+pane
                    NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:"+destination)!)
                }
            }
            Text(detail).foregroundStyle(.secondary)
        }
    }
}
