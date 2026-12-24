import Cocoa

// Coordinates in a 100-point square, origin at bottom left.
func drawIcon(menu: Bool) {
    func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ r:CGFloat)->NSBezierPath {
        NSBezierPath(roundedRect:NSRect(x:x,y:y,width:w,height:h), xRadius:r,yRadius:r)
    }
    func ink(_ hex:Int)->NSColor {
        NSColor(srgbRed:CGFloat(hex>>16)/255, green:CGFloat((hex>>8)&255)/255,blue:CGFloat(hex&255)/255,alpha:1)
    }
    func stroke(_ path:NSBezierPath,_ width:CGFloat) {
        path.lineWidth=width;path.lineCapStyle = .round;path.lineJoinStyle = .round;path.stroke()
    }
    if menu {
        NSColor.black.set()
        stroke(box(8,25,84,63,13),8)
        box(29,4,42,9,4.5).fill()
    } else {
        let tile=box(9,9,82,82,19)
        NSGraphicsContext.saveGraphicsState()
        let shadow=NSShadow()
        shadow.shadowColor=NSColor.black.withAlphaComponent(0.28)
        shadow.shadowBlurRadius=3;shadow.shadowOffset=NSSize(width:0,height:-2)
        shadow.set();ink(0x223cc0).set();tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors:[ink(0x41dbed),ink(0x2575ee),ink(0x3821ad)])!.draw(in:tile,angle:-70)
        NSColor.white.withAlphaComponent(0.42).set();stroke(tile,0.6)
        ink(0x2047be).set();box(20,30,60,44,8).fill()
        NSGradient(starting:NSColor.white,ending:ink(0xd1f3ff))!.draw(in:box(20,32,60,44,8),angle:-90)
        for i in 0...2 {ink(0x589ee9).set();box(26+CGFloat(i)*5,68,3,3,1.5).fill()}
        ink(0x70ffe6).set();box(34,19,32,6,3).fill()
        ink(0x245de2).set()
    }
    let arrow=NSBezierPath()
    arrow.move(to:NSPoint(x:50,y:menu ? 73:63))
    arrow.line(to:NSPoint(x:50,y:menu ? 41:42))
    arrow.move(to:NSPoint(x:menu ? 34:39,y:menu ? 56:52))
    arrow.line(to:NSPoint(x:50,y:menu ? 41:42))
    arrow.line(to:NSPoint(x:menu ? 66:61,y:menu ? 56:52))
    stroke(arrow,menu ? 9:6)
}
