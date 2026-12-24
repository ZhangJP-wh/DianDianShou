for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let n=size*scale
        let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:n,pixelsHigh:n,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
        NSGraphicsContext.current!.cgContext.scaleBy(x:CGFloat(n)/100,y:CGFloat(n)/100)
        drawIcon(menu:false)
        NSGraphicsContext.current=nil
        let name="build/AppIcon.iconset/icon_\(size)x\(size)"+(scale==2 ? "@2x":"")+".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:name))
    }
}
