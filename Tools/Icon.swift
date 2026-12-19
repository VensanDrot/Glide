import AppKit
let folder = ".build/Glide.iconset"
try FileManager.default.createDirectory(atPath:folder,withIntermediateDirectories:true)
for base in [16,32,128,256,512] {
    for factor in [1,2] {
        let n = base*factor
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let t = NSAffineTransform()
        t.scale(by:CGFloat(n)/1024)
        t.concat()
        let shape = NSBezierPath(roundedRect:NSRect(x:92,y:92,width:840,height:840),xRadius:190,yRadius:190)
        NSGradient(starting:NSColor(srgbRed:0.27,green:0.18,blue:0.76,alpha:1),ending:NSColor(srgbRed:0.62,green:0.55,blue:1,alpha:1))!.draw(in:shape,angle:70)
        for i in 0...2 {
            let p = NSBezierPath(roundedRect:NSRect(x:214+i*101,y:257+i*83,width:396,height:344),xRadius:64,yRadius:64)
            NSColor.white.withAlphaComponent([0.32,0.58,1][i]).setFill()
            p.fill()
        }
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"\(folder)/icon_\(base)x\(base)\(factor == 2 ? "@2x" : "").png"))
    }
}
