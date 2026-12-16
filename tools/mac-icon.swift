import AppKit

let folder = URL(fileURLWithPath:"build/mac/AppIcon.iconset")
try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let side = size * scale
        let image = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:image)
        let transform = AffineTransform(scale:CGFloat(side)/1024)
        (transform as NSAffineTransform).concat()
        let tile = NSBezierPath(roundedRect:NSRect(x:85,y:85,width:854,height:854),xRadius:194,yRadius:194)
        NSGradient(starting:NSColor(srgbRed:0.31,green:0.65,blue:1,alpha:1),
                   ending:NSColor(srgbRed:0.07,green:0.26,blue:0.85,alpha:1))!.draw(in:tile,angle:-90)
        NSColor.white.set()
        let arch = NSBezierPath()
        arch.appendArc(withCenter:NSPoint(x:512,y:494),radius:229,startAngle:0,endAngle:180)
        arch.lineWidth = 65
        arch.lineCapStyle = .round
        arch.stroke()
        for x in [250,628] {
            NSBezierPath(roundedRect:NSRect(x:x,y:269,width:146,height:241),xRadius:54,yRadius:54).fill()
        }
        NSGraphicsContext.restoreGraphicsState()
        let filename = "icon_\(size)x\(size)" + (scale == 2 ? "@2x" : "") + ".png"
        try image.representation(using:.png,properties:[:])!.write(to:folder.appendingPathComponent(filename))
    }
}
