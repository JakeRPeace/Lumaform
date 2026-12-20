import AppKit
let dir=URL(fileURLWithPath:CommandLine.arguments[1])
let space=CGColorSpace(name:CGColorSpace.sRGB)!
func draw(_ size:Int,_ logo:Bool,_ path:String) throws {
    let context=CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:size*4,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale=CGFloat(size)/1024
    context.scaleBy(x:scale,y:scale)
    func color(_ r:CGFloat,_ g:CGFloat,_ b:CGFloat,_ a:CGFloat=1)->CGColor {CGColor(colorSpace:space,components:[r,g,b,a])!}
    if !logo {
        let tile = CGPath(roundedRect:CGRect(x:86,y:86,width:852,height:852),cornerWidth:192,cornerHeight:192,transform:nil)
        context.saveGState()
        context.setShadow(offset:CGSize(width:0,height:-15*scale),blur:23*scale,color:color(0,0,0,0.32))
        context.addPath(tile);context.setFillColor(color(0.06,0.04,0.1));context.fillPath()
        context.restoreGState()
        context.addPath(tile); context.clip()
        let background=CGGradient(colorsSpace:space,colors:[color(0.04,0.03,0.1),color(0.13,0.054,0.25),color(0.07,0.04,0.18)] as CFArray,locations:nil)!
        context.drawLinearGradient(background,start:CGPoint(x:300,y:930),end:CGPoint(x:724,y:80),options:[.drawsAfterEndLocation,.drawsBeforeStartLocation])
        context.addPath(tile);context.setStrokeColor(color(0.71,0.53,0.99,0.37)); context.setLineWidth(8); context.strokePath()
    }
    context.translateBy(x:512,y:512)
    context.rotate(by:.pi*0.195)
    if logo {context.scaleBy(x:1.38,y:1.38)}
    context.setLineCap(.round)
    for pass in 0...1 {
        if logo && pass==0 {continue}
        for i in 0...94 {
            let f=CGFloat(i)/94
            let curve=CGMutablePath()
            curve.move(to:CGPoint(x:-354+67*f,y:-119+125*f))
            curve.addCurve(to:CGPoint(x:-26+111*f,y:154*f-92),control1:CGPoint(x:-309+64*f,y:310+40*f),control2:CGPoint(x:-92+115*f,y:318+54*f))
            curve.addCurve(to:CGPoint(x:354-33*f,y:10+110*f),control1:CGPoint(x:65+43*f,y:-448+146*f),control2:CGPoint(x:300-64*f,y:-256+76*f))
            context.addPath(curve)
            context.setLineWidth(pass==0 ? 94:(i%8==0 ? 7:4.2))
            context.replacePathWithStrokedPath()
            context.saveGState()
            context.clip()
            let a:CGFloat = pass==0 ? 0.014:(i%8==0 ? 1:0.88)
            let gain:CGFloat = i%8==0 ? 1:0.84
            let grad=CGGradient(colorsSpace:space,colors:[
                color(0.16+f*0.48,0.85+f*0.13,1,a),color(0.18+f*0.36,0.31+f*0.44,gain,a),
                color(0.42+f*0.38,0.11+f*0.34,gain,a),color(0.8+f*0.19,0.15+f*0.35,gain,a),
                color(1,0.22+f*0.45,0.68+f*0.27,a)] as CFArray,locations:nil)!
            context.drawLinearGradient(grad,start:CGPoint(x:-310,y:0),end:CGPoint(x:310,y:0),options:[.drawsAfterEndLocation,.drawsBeforeStartLocation])
            context.restoreGState()
        }
    }
    let data=NSBitmapImageRep(cgImage:context.makeImage()!).representation(using:.png,properties:[:])!
    try data.write(to:dir.appendingPathComponent(path))
}
try draw(256,true,"Mark.png")
for n in [16,32,128,256,512] {
    try draw(n,false,"Lumaform.iconset/icon_\(n)x\(n).png")
    try draw(n*2,false,"Lumaform.iconset/icon_\(n)x\(n)@2x.png")
}
