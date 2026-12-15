import Cocoa
let url = URL(fileURLWithPath:CommandLine.arguments[1])
for base in [16,32,128,256,512] {
    for scale in 1...2 {
        let width=base*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:width,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        let g=NSGraphicsContext(bitmapImageRep:rep)!
        NSGraphicsContext.current=g
        let c=g.cgContext
        c.scaleBy(x:CGFloat(width)/1024,y:CGFloat(width)/1024)
        let path=NSBezierPath(roundedRect:NSRect(x:75,y:75,width:874,height:874),xRadius:204,yRadius:204)
        c.saveGState()
        c.setShadow(offset:CGSize(width:0,height:-CGFloat(width)*0.02),blur:CGFloat(width)*0.04,color:NSColor(white:0,alpha:0.28).cgColor)
        NSColor.blue.setFill();path.fill()
        c.restoreGState()
        let start=NSColor(srgbRed:0.25,green:0.57,blue:1,alpha:1)
        let end=NSColor(srgbRed:0.07,green:0.18,blue:0.81,alpha:1)
        NSGradient(starting:start,ending:end)!.draw(in:path,angle:-72)
        c.setLineCap(.round);c.setLineJoin(.round)
        c.setStrokeColor(NSColor.white.cgColor);c.setLineWidth(69)
        for (x,b,t) in [(248,485,585),(380,473,675),(512,283,756),(644,473,675),(776,485,585)] {
            c.move(to:CGPoint(x:x,y:b));c.addLine(to:CGPoint(x:x,y:t));c.strokePath()
        }
        c.move(to:CGPoint(x:370,y:385));c.addLine(to:CGPoint(x:512,y:260));c.addLine(to:CGPoint(x:654,y:385));c.strokePath()
        g.flushGraphics()
        let name="icon_\(base)x\(base)"+(scale==2 ? "@2x":"")+".png"
        try rep.representation(using:.png,properties:[:])!.write(to:url.appendingPathComponent(name))
        NSGraphicsContext.current=nil
    }
}
