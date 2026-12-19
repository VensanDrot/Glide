#if REVIEW
import SwiftUI
extension Controller {
    func review() {
        let cache = PreviewCache()
        let fake = NSImage(size:NSSize(width:20,height:20))
        let entries = (1...28).map { Entry(name:"A",title:"Test",icon:fake,app:.current,number:UInt32($0),shot:fake) }
        cache.save(entries,refreshed:Set(entries.map { $0.id }))
        var fresh = entries.map { Entry(name:"A",title:"Test",icon:fake,app:.current,number:$0.number) }
        fresh[0].title = "Changed"
        fresh[1].minimized = true
        let start = ProcessInfo.processInfo.systemUptime
        cache.restore(&fresh,visible:Set(1...28).subtracting([3]))
        let elapsed = (ProcessInfo.processInfo.systemUptime-start)*1000
        precondition(fresh.indices.allSatisfy { (fresh[$0].shot != nil) == (3..<24).contains($0) })
        cache.clear()
        var cleared = [Entry(name:"A",title:"Test",icon:fake,app:.current,number:4)]
        cache.restore(&cleared,visible:[4])
        precondition(cleared[0].shot == nil)
        print("Preview cap, title, minimized, visibility and purge passed. Restored 21 test previews in",elapsed,"ms")
        var cases = 0
        for mask in 0..<32 {
            var flags:CGEventFlags = []
            for (bit,flag) in [CGEventFlags.maskCommand,.maskShift,.maskAlternate,.maskControl,.maskSecondaryFn].enumerated() where mask & (1 << bit) != 0 { flags.insert(flag) }
            for code:Int64 in 0...127 {
                let expected:Int? = code == 48 && mask == 1 ? 1 : code == 48 && mask == 3 ? -1 : nil
                precondition(CommandTab.direction(flags:flags,keyCode:code) == expected)
                cases += 1
            }
        }
        print(cases,"shortcut cases passed")
        let twinA = Entry(name:"Example",title:"Untitled",icon:NSImage(),number:19)
        let twinB = Entry(name:"Example",title:"Untitled",icon:NSImage(),number:20)
        let mini = Entry(name:"Other",title:"Minimized",icon:NSImage(),number:33,minimized:true)
        precondition(orderedEntries([mini,twinA,twinB],stack:[20,19]).map(\.number) == [20,19,33])
        let background = Entry(name:"Finder",title:"Finder",icon:NSImage())
        let strictFilter = WindowFilter(visibleOnly:true,minimized:true,hidden:true,otherSpaces:true,windowless:true)
        let filtered = strictFilter.apply([mini,twinA,background,twinA,twinB],stack:[20,19,33],all:[])
        precondition(filtered.map(\.number) == [19,20])
        precondition(strictFilter.apply([twinA,twinB],stack:[20],all:[]).map(\.number) == [20])
        precondition(WindowAction.allCases.map(\.rawValue) == [46,4,12,13])
        for flags in 0..<32 {
            let f = WindowFilter(visibleOnly:flags&1 != 0,minimized:flags&2 != 0,hidden:flags&4 != 0,otherSpaces:flags&8 != 0,windowless:flags&16 != 0)
            precondition(f.include(onScreen:true,offScreen:false,isMinimized:false,isHidden:false,appOnly:false))
            precondition(f.include(onScreen:false,offScreen:true,isMinimized:true,isHidden:false,appOnly:false) == (!f.visibleOnly && f.minimized))
            precondition(f.include(onScreen:false,offScreen:true,isMinimized:false,isHidden:true,appOnly:false) == (!f.visibleOnly && f.hidden))
            precondition(f.include(onScreen:false,offScreen:true,isMinimized:false,isHidden:false,appOnly:false) == (!f.visibleOnly && f.otherSpaces))
            precondition(f.include(onScreen:false,offScreen:false,isMinimized:false,isHidden:false,appOnly:true) == (!f.visibleOnly && f.windowless))
        }
        print("32 window preference combinations passed")
        let history = RecentWindows()
        history.touch(19)
        history.touch(20)
        precondition(orderedEntries([mini,twinA,twinB],stack:history.order([33,19,20])).map(\.number) == [33,20,19])
        print("Visible filter, recent order, duplicate title, action mapping and minimized checks passed")
        let view = settings.contentView!
        view.layoutSubtreeIfNeeded()
        if let rep = view.bitmapImageRepForCachingDisplay(in:view.bounds) {
            view.cacheDisplay(in:view.bounds,to:rep)
            try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/review.png"))
        }
        for (label,root) in [("windows",AnyView(WindowsPane(m:m))),("actions",AnyView(ActionsPane(m:m)))] {
            let v = NSHostingView(rootView:root.frame(width:560).background(Color(nsColor:.windowBackgroundColor)))
            v.setFrameSize(v.fittingSize)
            print(label,v.bounds)
            if let rep = v.bitmapImageRepForCachingDisplay(in:v.bounds) {
                v.cacheDisplay(in:v.bounds,to:rep)
                try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/"+label+".png"))
            }
        }
        m.entries = samples
        m.index = 0
        m.step(-1); precondition(m.index == 4)
        m.step(1); precondition(m.index == 0)
        for screen in [CGSize(width:390,height:844),CGSize(width:1280,height:720),CGSize(width:1440,height:900),CGSize(width:2560,height:1440)] {
            for style in 0...2 {
                for size in 0...2 {
                    for count in [1,2,5,9,13,23,42,120] {
                        let grid = WindowGrid(count:count,style:style,size:size,screen:screen)
                        precondition(grid.viewport.width+20 <= screen.width && grid.viewport.height+20 <= screen.height)
                        for i in 0..<count {
                            let row = i / grid.columns, col = i % grid.columns
                            let n = min(grid.columns,count-row*grid.columns)
                            let x = grid.viewport.width/2 + (CGFloat(col)-CGFloat(n-1)/2)*(grid.cell.width+grid.gap)
                            let y = CGFloat(row)*grid.pitch + grid.cell.height/2
                            precondition(grid.hoverIndex(at:CGPoint(x:x,y:y)) == i)
                            for delta:CGFloat in [-2,0,2] {
                                precondition(grid.hoverIndex(at:CGPoint(x:x+grid.cell.width/2+delta,y:y)) == nil)
                                precondition(grid.hoverIndex(at:CGPoint(x:x,y:y+grid.cell.height/2+delta)) == nil)
                            }
                            precondition((0..<count).contains(grid.vertical(i,1)))
                            precondition((0..<count).contains(grid.vertical(i,-1)))
                            precondition(grid.visible(at:CGFloat(i/grid.columns)*grid.pitch).contains(i))
                        }
                        if count == 9 && style == 1 && screen.width >= 1280 { precondition(!grid.scrolls) }
                    }
                }
            }
        }
        print("288 grid configurations passed including center, boundary and gap hover checks")
        m.grid = WindowGrid(count:samples.count,style:1,size:1,screen:CGSize(width:1440,height:900))
        if m.hoverSelect {
            for x in [189,190,192,195,198,200,202,199,197,193,190,189] {
                m.hover(at:CGPoint(x:x,y:80))
            }
            precondition(m.index == 1 && m.pointerSelection)
            m.step(1)
            precondition(m.index == 2 && !m.pointerSelection)
            print("Hover jitter and keyboard takeover passed")
        }
        m.entries = (0..<9).map { i in
            let item = samples[i%samples.count]
            return Entry(name:item.name,title:item.title,icon:item.icon)
        }
        m.grid = WindowGrid(count:9,style:m.style,size:m.size,screen:CGSize(width:1440,height:900))

        let host = NSHostingView(rootView:Overlay(model:m,choose:{ _ in }))
        host.sizingOptions = [.intrinsicContentSize]
        print("Switcher size",host.intrinsicContentSize)
        precondition(host.intrinsicContentSize.width > 300)
        present()
        if m.animation != nil {
            precondition(panel?.tiles.layer?.animation(forKey:"settle") is CASpringAnimation)
        }
        RunLoop.main.run(until:Date().addingTimeInterval(0.22))
        print("Panel visible, key, alpha",panel!.isVisible,panel!.isKeyWindow,panel!.alphaValue)
        if m.hoverSelect, let p = panel {
            let grid = m.grid
            let x = p.frame.width/2-grid.viewport.width/2
            let y = p.frame.height/2+grid.viewport.height/2-grid.cell.height/2
            let second = CGPoint(x:x+grid.cell.width*1.5+grid.gap,y:y)
            print("Grid marker",p.gridView?.bounds ?? .zero,"viewport",grid.viewport)
            p.trackPointer(CGPoint(x:x+grid.cell.width/2,y:y))
            precondition(m.index == 0)
            p.trackPointer(second)
            precondition(m.index == 1)
            m.step(1)
            p.trackPointer(second)
            precondition(m.index == 2,"Stationary pointer must not override keyboard")
            print("Rendered panel hover and stationary pointer checks passed")
        }
        m.index = m.grid.vertical(m.index,1)
        RunLoop.main.run(until:Date().addingTimeInterval(0.2))
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        if let p = panel, let material = p.surface.subviews.first {
            print("Settled glass",p.surface.frame,material.frame,p.tiles.frame)
            precondition(abs(material.frame.width - m.grid.viewport.width - 20) < 1.1)
            precondition(abs(material.frame.height - m.grid.viewport.height - 20) < 1.1)
        }
        if let v = panel?.contentView, let rep = v.bitmapImageRepForCachingDisplay(in:v.bounds) {
            v.cacheDisplay(in:v.bounds,to:rep)
            try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/grid.png"))
        }
        finish(false)
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        precondition(panel == nil && closingPanel == nil && m.entries.isEmpty)
        m.entries = samples
        m.index = 0
        present()
        RunLoop.main.run(until:Date().addingTimeInterval(0.05))
        finish(false)
        if let closingPanel { retire(closingPanel) }
        m.entries = samples
        present()
        RunLoop.main.run(until:Date().addingTimeInterval(0.22))
        precondition(panel?.isVisible == true && m.entries.count == samples.count)
        finish(false)
        RunLoop.main.run(until:Date().addingTimeInterval(0.3))
        precondition(closingPanel == nil && m.entries.isEmpty)
        print("Panel entry, dismissal, interrupted exit and reopen passed")
        for width in [390,1280] {
            let test = Panel(contentRect:NSRect(x:60,y:90,width:width,height:180),styleMask:.borderless,backing:.buffered,defer:false)
            let view = NSHostingView(rootView:Text("Glide").frame(width:CGFloat(width),height:180).background(.thinMaterial))
            view.wantsLayer = true
            test.install(view,size:test.frame.size,center:NSPoint(x:700,y:260))
            test.animationBehavior = .none
            test.orderFrontRegardless()
            for entering in [true,false] {
                test.transition(entering:entering,animated:m.animation != nil)
                RunLoop.main.run(until:Date().addingTimeInterval(0.06))
                let layer = test.tiles.layer!.presentation() ?? test.tiles.layer!
                print("Motion sample",width,entering,layer.opacity,layer.sublayerTransform.m11,test.surface.layer?.presentation()?.transform.m11 ?? 0)
                if m.animation == nil { precondition(layer.opacity == 1 && layer.sublayerTransform.m11 == 1) }
                RunLoop.main.run(until:Date().addingTimeInterval(0.16))
            }
            test.orderOut(nil)
        }
    }
}

#endif
