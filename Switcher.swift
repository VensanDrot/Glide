import SwiftUI

struct Strip: View {
    @ObservedObject var model: StateModel
    var items: [Entry]
    var selected: Int
    var visible: (Range<Int>)->Void = { _ in }
    var scale: CGFloat = 1
    var sample = false
    var action: ((WindowAction,Int)->Void)? = nil
    var choose: (Int)->Void
    @Namespace private var focus
    private var fade: Animation? { model.animation == nil ? nil : .easeInOut(duration:0.18) }
    private var tiles: some View {
        let style = model.style
        let width: CGFloat = [108,190,380][style] * scale
        let height: CGFloat = [106,160,50][style] * scale
        let columns = sample ? (style == 2 ? 1 : items.count) : model.grid.columns
        return CenteredRows(columns:max(1,columns),gap:sample ? (style == 2 ? 4 : 6) : model.grid.gap) {
            ForEach(Array(items.enumerated()),id: \.element.id) { n,item in
                let active = selected == n
                Button { choose(n) } label: {
                    let icon = Image(nsImage:item.icon).resizable().interpolation(.high).aspectRatio(contentMode:.fit)
                    let title = Text(item.title).font(.system(size:12*scale,weight:.medium)).lineLimit(1).truncationMode(.middle)
                    Group {
                        if style == 2 {
                            HStack(spacing:10) {
                                icon.frame(width:32*scale,height:32*scale)
                                title
                                Spacer()
                                if item.label != item.title { Text(item.label).font(.caption).foregroundStyle(.secondary) }
                            }.padding(.horizontal,12)
                        } else {
                            VStack(spacing:6*scale) {
                                if style == 1 {
                                    ZStack {
                                        if let shot = item.shot {
                                            Image(nsImage:shot).resizable().scaledToFit().id(ObjectIdentifier(shot)).transition(.opacity).accessibilityLabel("Window preview")
                                        } else if sample {
                                            SampleWindow(name:item.name)
                                        } else { icon.frame(width:68*scale) }
                                    }.animation(fade,value:item.shot.map(ObjectIdentifier.init)).frame(width:170*scale,height:110*scale).clipShape(RoundedRectangle(cornerRadius:8))
                                } else { icon.frame(width:64*scale,height:64*scale) }
                                HStack(spacing:4) {
                                    if style == 1 { icon.frame(width:18*scale,height:18*scale) }
                                    if item.minimized || item.app?.isHidden == true { Image(systemName:"minus.circle").font(.caption) }
                                    title
                                }.padding(.horizontal,6)
                            }
                        }
                    }.frame(width:width,height:height)
                    .opacity(active ? 1 : 0.82).animation(fade,value:active)
                    .contentShape(Rectangle())
                    .background {
                        if active {
                            RoundedRectangle(cornerRadius:14,style:.continuous).fill(model.tint.opacity(0.27))
                                .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).strokeBorder(model.tint,lineWidth:2))
                                .matchedGeometryEffect(id:"focus",in:focus)
                                .allowsHitTesting(false)
                        }
                    }
                }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
                .overlay(alignment:.topTrailing) {
                    let commands = WindowAction.allCases.filter { model.hasButton($0) && $0.available(item) }
                    if !sample, active, let action, !commands.isEmpty {
                        HStack(spacing:0) {
                            ForEach(commands,id: \.self) { command in
                                Button {
                                    guard model.entries.indices.contains(n), model.entries[n].id == item.id else { return }
                                    action(command,n)
                                } label: {
                                    Image(systemName:command.symbol).font(.system(size:10,weight:.bold))
                                        .frame(width:min(23,(width-16)/CGFloat(max(1,commands.count))),height:22).contentShape(Rectangle())
                                }.buttonStyle(.plain).accessibilityLabel(command.name).help(model.hasKey(command) ? command.title : command.name)
                            }
                        }.padding(.horizontal,3).background(.black.opacity(0.8),in:Capsule())
                        .foregroundStyle(.white).padding(4).transition(.opacity.animation(fade))
                    }
                }
                .transition(.opacity)
                .id(n)
            }
        }
        .background {
            if !sample && model.hoverSelect { GridPointer(model:model) }
        }
        .animation(model.animation == nil ? nil : .timingCurve(0.2,1,0.3,1,duration:0.26),value:selected)
    }
    var body: some View {
        let grid = model.grid
        Group {
            if !sample && grid.scrolls {
                ScrollViewReader { proxy in
                    ScrollView(.vertical,showsIndicators:false) {
                        tiles.onGeometryChange(for:Range<Int>.self) { geo in
                            grid.visible(at:-geo.frame(in:.named("switcher")).minY)
                        } action: { visible($0) }
                    }
                    .coordinateSpace(name:"switcher")
                    .frame(width:grid.viewport.width,height:grid.viewport.height)
                    .onAppear { proxy.scrollTo(selected) }
                    .onChange(of:selected) {
                        guard !model.pointerSelection else { return }
                        withAnimation(model.animation) { proxy.scrollTo(selected) }
                    }
                }
            } else { tiles }
        }
        .padding(10)
        .background {
            if sample {
                if #available(macOS 26, *) {
                    Color.clear.glassEffect(.regular,in:RoundedRectangle(cornerRadius:28))
                } else {
                    RoundedRectangle(cornerRadius:26).fill(.regularMaterial)
                }
            }
        }
        .foregroundStyle(.primary)
    }
}

struct Overlay: View {
    @ObservedObject var model: StateModel
    let choose:(Int)->Void
    var action:((WindowAction,Int)->Void)? = nil
    var visible:(Range<Int>)->Void = { _ in }
    var body: some View {
        Strip(model:model,items:model.entries,selected:model.index,visible:visible,scale:model.grid.scale,action:action,choose:choose)
    }
}

// Mark the scrollable grid's coordinate space without intercepting buttons.
private struct GridPointer: NSViewRepresentable {
    let model: StateModel
    func makeNSView(context:Context) -> Marker { Marker(frame:.zero) }
    func updateNSView(_ view:Marker,context:Context) {
        view.model = model
        view.attach()
    }
    final class Marker: NSView {
        weak var model: StateModel?
        override var isFlipped: Bool { true }
        override func hitTest(_ point:NSPoint) -> NSView? { nil }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            attach()
        }
        func attach() {
            guard let panel = window as? Panel else { return }
            panel.gridView = self
            panel.hoverModel = model
        }
    }
}
