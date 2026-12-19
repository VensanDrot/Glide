import SwiftUI
import QuartzCore

// Use AltSwitch's separate surface and content animations. Keep the hosted
// grid at its final size during the squeeze so text and rows never reflow.
final class Panel: NSPanel {
    var revealed = false
    override var canBecomeKey: Bool { true }
    weak var gridView: NSView?
    weak var hoverModel: StateModel?
    private var lastPoint = NSEvent.mouseLocation

    override func sendEvent(_ event:NSEvent) {
        if event.type == .mouseMoved { trackPointer(event.locationInWindow) }
        super.sendEvent(event)
    }

    func trackPointer(_ location:NSPoint) {
        guard revealed, !ignoresMouseEvents, let gridView, gridView.window === self else { return }
        let screenPoint = convertPoint(toScreen:location)
        guard screenPoint != lastPoint else { return }
        lastPoint = screenPoint
        let point = gridView.convert(location,from:nil)
        guard gridView.visibleRect.contains(point) else { return }
        hoverModel?.hover(at:point)
    }

    let surface = NSView()
    let tiles = NSView()
    private var margin = NSSize.zero

    func outerSize(_ size:NSSize) -> NSSize {
        NSSize(width:size.width + 2*margin.width,height:size.height + 2*margin.height)
    }

    func install(_ view:NSView, size:NSSize, center:NSPoint) {
        margin = NSSize(width:ceil(size.width*0.06)+4,height:ceil(size.height*0.04)+4)
        let outer = outerSize(size)
        let root = NSView(frame:NSRect(origin:.zero,size:outer))
        root.wantsLayer = true
        let frame = root.bounds.insetBy(dx:margin.width,dy:margin.height)
        surface.frame = frame
        surface.wantsLayer = true
        let material: NSView
        tiles.frame = surface.bounds
        tiles.autoresizingMask = [.width,.height]
        tiles.wantsLayer = true
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView(frame:surface.bounds)
            glass.cornerRadius = 28
            glass.style = .regular
            glass.contentView = tiles
            material = glass
        } else {
            let blur = NSVisualEffectView(frame:surface.bounds)
            blur.material = .hudWindow
            blur.blendingMode = .behindWindow
            blur.state = .active
            blur.wantsLayer = true
            blur.layer?.cornerRadius = 26
            blur.layer?.masksToBounds = true
            blur.addSubview(tiles)
            material = blur
        }
        material.autoresizingMask = [.width,.height]
        surface.addSubview(material)
        surface.autoresizingMask = [.width,.height]
        view.frame = tiles.bounds
        view.autoresizingMask = [.minXMargin,.maxXMargin,.minYMargin,.maxYMargin]
        tiles.addSubview(view)
        root.addSubview(surface)
        setFrame(NSRect(x:round(center.x-outer.width/2),y:round(center.y-outer.height/2),
                        width:outer.width,height:outer.height),display:false)
        contentView = root
    }

    // Animate the rendered glass without resizing its Auto Layout content.
    // Its model frame stays fixed, so pointer coordinates remain stable.
    private func spring(entering:Bool) {
        guard let layer = surface.layer else { return }
        let cx = layer.bounds.width * (0.5-layer.anchorPoint.x)
        let cy = layer.bounds.height * (0.5-layer.anchorPoint.y)
        var transform = CATransform3DMakeTranslation(cx,cy,0)
        transform = CATransform3DScale(transform,entering ? 1.08 : 0.94,0.94,1)
        transform = CATransform3DTranslate(transform,-cx,-cy,0)
        let spring = CASpringAnimation(perceptualDuration:entering ? 0.5 : 0.22,bounce:entering ? 0.32 : 0)
        spring.keyPath = "transform"
        let current = layer.presentation()?.transform ?? CATransform3DIdentity
        spring.fromValue = NSValue(caTransform3D:entering ? transform : current)
        spring.toValue = NSValue(caTransform3D:entering ? CATransform3DIdentity : transform)
        spring.duration = spring.settlingDuration
        layer.add(spring,forKey:"glassSpring")
    }

    func transition(entering:Bool, animated:Bool, completion:(()->Void)? = nil) {
        guard animated else {
            alphaValue = entering ? 1 : 0
            completion?()
            return
        }
        let full = surface.frame
        if !entering {
            spring(entering:false)
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name:.easeIn)
                self.animator().alphaValue = 0
            },completionHandler:completion)
            return
        }
        tiles.alphaValue = 0
        alphaValue = 0
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.1
            self.animator().alphaValue = 1
        }
        spring(entering:true)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.24
            ctx.timingFunction = CAMediaTimingFunction(name:.easeOut)
            tiles.animator().alphaValue = 1
        }
        let cx = full.width/2, cy = full.height/2
        var from = CATransform3DMakeTranslation(cx,cy,0)
        from = CATransform3DScale(from,1.05,0.96,1)
        from = CATransform3DTranslate(from,-cx,-cy,0)
        let settle = CASpringAnimation(keyPath:"sublayerTransform")
        settle.fromValue = NSValue(caTransform3D:from)
        settle.toValue = NSValue(caTransform3D:CATransform3DIdentity)
        settle.mass = 1
        settle.stiffness = 260
        settle.damping = 18
        settle.duration = settle.settlingDuration
        tiles.layer?.add(settle,forKey:"settle")
    }
}
