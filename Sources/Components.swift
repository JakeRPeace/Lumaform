import SwiftUI

extension Color {
    init(_ rgb:Int) {
        self.init(.sRGB,red:Double((rgb>>16)&255)/255,green:Double((rgb>>8)&255)/255,blue:Double(rgb&255)/255,opacity:1)
    }
    var packed:Int {
        guard let c=NSColor(self).usingColorSpace(.sRGB) else { return 0xffffff }
        return (Int((c.redComponent*255).rounded())<<16) | (Int((c.greenComponent*255).rounded())<<8) | Int((c.blueComponent*255).rounded())
    }
    static let lavender = Color(0xb39aff)
    static let muted = Color(0xa09fae)
    static let line = Color.white.opacity(0.085)
    static let panel = Color(0x19191f)
    static let studio = Color(0x101015)
    static let faint = Color.white.opacity(0.052)
}
let glowGradient = LinearGradient(colors:[Color(0x7858f9),Color(0x9a53f6),Color(0xc054ee)],startPoint:.leading,endPoint:.trailing)

struct HoverButton:ButtonStyle {
    var radius:CGFloat = 10
    func makeBody(configuration:Configuration)->some View {
        Body(label:configuration.label,isPressed:configuration.isPressed,radius:radius)
    }
    struct Body<Content:View>:View {
        let label:Content
        let isPressed:Bool
        let radius:CGFloat
        @State private var hover = false
        @Environment(\.isEnabled) private var enabled
        var body:some View {
            label.contentShape(Rectangle()).opacity(enabled ? 1:0.46)
                .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).fill(.white.opacity(hover && enabled ? 0.085 : 0)).allowsHitTesting(false))
                .scaleEffect(isPressed ? 0.965 : 1)
                .onHover { hover = $0 }
                .animation(.easeOut(duration:0.13),value:hover)
                .animation(.easeOut(duration:0.09),value:isPressed)
        }
    }
}
extension View {
    func panelShape(_ fill:Color,radius:CGFloat = 12,line:Color = .line)->some View {
        background(RoundedRectangle(cornerRadius:radius,style:.continuous).fill(fill))
            .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).strokeBorder(line,lineWidth:1).allowsHitTesting(false))
    }
    func actionFill(radius:CGFloat = 11)->some View {
        background(RoundedRectangle(cornerRadius:radius,style:.continuous).fill(glowGradient))
            .overlay(RoundedRectangle(cornerRadius:radius,style:.continuous).strokeBorder(.white.opacity(0.16),lineWidth:1))
            .shadow(color:Color(0x7a3bea).opacity(0.28),radius:12,y:4)
    }
}
struct Glyph:View {
    let name:String
    var size:CGFloat
    var weight:Font.Weight
    init(_ name:String,_ size:CGFloat=15,_ weight:Font.Weight = .medium){self.name=name;self.size=size;self.weight=weight}
    var body:some View {Image(systemName:name).font(.system(size:size,weight:weight))}
}

struct Line:View {
    var body:some View { Rectangle().fill(Color.line).frame(height:1) }
}
struct Knob:View {
    let name:String
    let icon:String
    @Binding var value:Double
    var floor:Double=0
    var body:some View {
        VStack(spacing:4) {
            HStack(spacing:8) {
                Glyph(icon,13).foregroundStyle(Color.muted).frame(width:16)
                Text(name).font(.system(size:13,weight:.medium))
                Spacer()
                Text("\(Int((value*100).rounded()))%").monospacedDigit().font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
            }
            GeometryReader { proxy in
                let len=max(1,proxy.size.width-13)
                let v = (value-floor)/(1-floor)
                ZStack(alignment:.leading) {
                    Capsule().fill(.white.opacity(0.105)).frame(height:4)
                    Capsule().fill(LinearGradient(colors:[Color(0x785aff),Color(0xc086ff)],startPoint:.leading,endPoint:.trailing)).frame(width:max(0,6.5+v*len),height:4)
                    Circle().fill(Color.white).frame(width:13,height:13)
                        .shadow(color:Color(0x955bf9).opacity(0.6),radius:5).offset(x:v*len)
                }.frame(maxHeight:.infinity).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                    let ratio=max(0,min(1,(drag.location.x-6.5)/len))
                    value=(100*(floor+ratio*(1-floor))).rounded()/100
                })
            }.frame(height:16)
        }
        .accessibilityElement(children:.ignore).accessibilityLabel(name).accessibilityValue("\(Int(value*100)) percent")
        .accessibilityAdjustableAction { direction in
            value=min(1,max(floor,value+(direction == .increment ? 0.01 : -0.01)))
        }
    }
}

private final class ImageBank: @unchecked Sendable {
    static let shared = ImageBank()
    let cache = NSCache<NSString,NSImage>()
    init() { cache.countLimit=100 }
}

struct Thumbnail:View {
    let engine:MetalEngine
    let scene:Scene
    var swatch = false
    @State private var bitmap:NSImage?
    var body:some View {
        GeometryReader { proxy in
            ZStack {
                Color(scene.colors[3]).opacity(0.25)
                if let bitmap {
                    Image(nsImage:bitmap).resizable().aspectRatio(contentMode:.fill)
                        .frame(width:proxy.size.width,height:proxy.size.height).clipped()
                }
            }
        }.task(id:scene) {
            let key = "\(scene.hashValue)-\(swatch)" as NSString
            if let image=ImageBank.shared.cache.object(forKey:key) { bitmap=image; return }
            let original=scene
            let small=swatch
            let image = await Task.detached(priority:.userInitiated) { [engine] in
                try? engine.photo(original,width:small ? 420:528,height:small ? 195:320,time:small ? 2.3:0)
            }.value
            if let image, !Task.isCancelled {
                let ns = NSImage(cgImage:image,size:NSSize(width:image.width,height:image.height))
                ImageBank.shared.cache.setObject(ns,forKey:key)
                bitmap = ns
            }
        }
    }
}

struct Bubble:View {
    var symbol:String
    var hint:String
    var size:CGFloat = 34
    var color:Color = .white
    var action:()->Void
    var body:some View {
        Button(action:action) {
            Glyph(symbol,14,.semibold).foregroundStyle(color)
                .frame(width:size,height:size)
                .panelShape(.black.opacity(0.38),radius:size/2,line:.white.opacity(0.19))
        }.buttonStyle(HoverButton(radius:size/2)).help(hint).accessibilityLabel(hint)
    }
}
