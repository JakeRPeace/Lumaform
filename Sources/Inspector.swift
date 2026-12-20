import SwiftUI

struct Inspector:View {
    @ObservedObject var studio:Studio
    @State private var showColors = false
    @FocusState private var editing:Bool
    var scene:Scene {studio.scene}
    var body:some View {
        GeometryReader { bounds in
            let space = max(0,min(1,(bounds.size.height-580)/115))
            let padding = 16+space*5
            let gap = 11+space*5
            VStack(alignment:.leading,spacing:0) {
                HStack(spacing:8) {
                    Glyph("sparkles",16,.semibold).foregroundStyle(Color.lavender)
                    Text("AI prompt").font(.system(size:16,weight:.semibold))
                    Spacer()
                    Button { studio.inspire(); editing=false } label: {
                        HStack(spacing:5) { Glyph("dice",14); Text("Inspire me").font(.system(size:12,weight:.medium)) }
                            .foregroundStyle(Color.lavender).padding(.vertical,3).padding(.horizontal,3)
                    }.buttonStyle(HoverButton(radius:6)).disabled(studio.generating)
                }
                ZStack(alignment:.topLeading) {
                    if studio.prompt.isEmpty {
                        Text("Describe the light, shapes and motion…").foregroundStyle(Color.muted).padding(.leading,14).padding(.top,12)
                    }
                    TextEditor(text:$studio.prompt).scrollContentBackground(.hidden).focused($editing)
                        .padding(.horizontal,9).padding(.vertical,11).disabled(studio.generating)
                        .onChange(of:studio.prompt) { _,text in
                            if text.count>650 {studio.prompt=String(text.prefix(650))}
                        }
                }.font(.system(size:14)).lineSpacing(3)
                    .frame(height:76+space*18).panelShape(Color(0x111116),radius:11,line:editing ? .lavender:.white.opacity(0.105))
                    .padding(.top,11)
                Button {
                    editing=false
                    studio.generate()
                } label: {
                    HStack(spacing:8) {
                        if studio.generating {ProgressView().controlSize(.small)} else { Glyph("wand.and.stars",16,.semibold) }
                        Text(studio.generating ? "Cancel generation" : "Generate").font(.system(size:15,weight:.semibold))
                    }.frame(maxWidth:.infinity).frame(height:39+3*space).actionFill()
                }.buttonStyle(HoverButton()).padding(.top,11)
                    .disabled(!studio.generating && studio.prompt.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    .keyboardShortcut(.return,modifiers:.command)
                Spacer(minLength:gap)
                Line()
                Spacer(minLength:gap)
                HStack {
                    Text("Visual style").font(.system(size:16,weight:.semibold))
                    Spacer()
                    Button {showColors.toggle()} label:{
                        HStack(spacing:-3) {
                            ForEach(scene.colors.indices,id:\.self) { i in
                                Circle().fill(Color(scene.colors[i])).frame(width:14,height:14).overlay(Circle().stroke(Color.panel,lineWidth:1.5))
                            }
                            Glyph("chevron.down",10,.semibold).foregroundStyle(Color.muted).padding(.leading,10)
                        }.padding(3)
                    }.buttonStyle(HoverButton(radius:6)).help("Customize the four colors").accessibilityLabel("Customize colors")
                        .popover(isPresented:$showColors,arrowEdge:.leading) { ColorPanel(studio:studio) }
                }
                VStack(spacing:8) {
                    ForEach(0..<3,id:\.self) { i in
                        HStack(spacing:8) {
                            styleButton(Style.allCases[i*2])
                            styleButton(Style.allCases[i*2+1])
                        }.frame(height:39+7*space)
                    }
                }.padding(.top,12).disabled(studio.generating)
                Spacer(minLength:gap)
                Line()
                Spacer(minLength:gap)
                HStack {
                    Text("Fine-tune").font(.system(size:16,weight:.semibold))
                    Spacer()
                    Button {
                        studio.scene.speed = Scene().speed
                        studio.scene.glow = Scene().glow
                        studio.scene.brightness = Scene().brightness
                    } label:{ Glyph("arrow.counterclockwise",13,.semibold).foregroundStyle(Color.muted).padding(4) }
                    .buttonStyle(HoverButton(radius:6)).help("Reset motion and lighting").accessibilityLabel("Reset motion and lighting")
                }
                Spacer(minLength:9)
                Knob(name:"Motion speed",icon:"speedometer",value:$studio.scene.speed)
                Spacer(minLength:7)
                Knob(name:"Glow",icon:"sparkle",value:$studio.scene.glow)
                Spacer(minLength:7)
                Knob(name:"Brightness",icon:"sun.max",value:$studio.scene.brightness,floor:0.1)
            }.padding(padding)
                .frame(width:bounds.size.width,height:bounds.size.height)
                .panelShape(Color.panel,radius:19)
        }
    }
    private func styleButton(_ style:Style)->some View {
        let selected=scene.style == style
        var sample=Field.silk.demo
        sample.style=style
        sample.seed=Double(Style.allCases.firstIndex(of:style)!)*3.25+0.42
        sample.scale=0.88
        sample.glow=1
        sample.brightness=1
        return Button {studio.style(style)} label:{
            ZStack {
                Thumbnail(engine:studio.engine,scene:sample,swatch:true)
                    .scaleEffect(1.45).saturation(1.45)
                LinearGradient(colors:[Color(0x0b0a12).opacity(0.86),Color(0x14131e).opacity(0.47),.clear],startPoint:.leading,endPoint:.trailing)
                Color(style.colors[0]).opacity(selected ? 0.11:0.06)
                HStack(spacing:3) {
                    Text(style.rawValue).font(.system(size:13,weight:.semibold)).shadow(color:.black,radius:3)
                    Spacer(minLength:0)
                    if selected {
                        Glyph("checkmark",9,.bold).foregroundStyle(.black).frame(width:16,height:16).background(.white,in:Circle())
                    }
                }.padding(.horizontal,11)
            }
            .clipShape(RoundedRectangle(cornerRadius:11,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:11,style:.continuous).strokeBorder(selected ? Color(0xc7acff):.white.opacity(0.12),lineWidth:selected ? 2 : 1))
        }.buttonStyle(HoverButton()).accessibilityAddTraits(selected ? .isSelected:[])
    }
}

struct ColorPanel:View {
    @ObservedObject var studio:Studio
    var body:some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("Palette").font(.headline)
                Spacer()
                Button("Reset"){studio.scene.custom=nil}.buttonStyle(.link).foregroundStyle(Color.lavender)
            }
            ForEach(0..<4,id:\.self) { i in
                HStack {
                    Text(["Primary","Secondary","Highlight","Shadow"][i])
                    Spacer()
                    Text(String(format:"#%06X",studio.scene.colors[i])).foregroundStyle(Color.muted).font(.system(size:12,design:.monospaced))
                    ColorPicker("Color",selection:Binding(get:{Color(studio.scene.colors[i])},set:{ color in
                        var c=studio.scene.colors
                        c[i]=color.packed
                        studio.scene.custom=c
                    }),supportsOpacity:false).labelsHidden()
                }
            }
        }.padding(20).frame(width:270)
    }
}

struct Effects: View {
    @ObservedObject var studio:Studio
    var body:some View {
        VStack(alignment:.leading,spacing:17) {
            HStack {
                Text("Scene effects").font(.headline)
                Spacer()
                Button("Reset") {
                    let base=studio.scene.field.demo
                    studio.scene.effect = .none
                    studio.scene.seed=base.seed
                    studio.scene.scale=base.scale
                    studio.scene.bend=base.bend
                    studio.scene.detail=base.detail
                }.buttonStyle(.link).foregroundStyle(Color.lavender)
            }
            Picker("Overlay",selection:$studio.scene.effect) {
                ForEach(Effect.allCases) { effect in Text(effect.rawValue).tag(effect) }
            }
            Knob(name:"Scale",icon:"viewfinder",value:$studio.scene.scale)
            Knob(name:"Distortion",icon:"waveform.path",value:$studio.scene.bend)
            Knob(name:"Detail",icon:"circle.dotted",value:$studio.scene.detail)
            Button {studio.scene.seed = .random(in:0...42)} label: {
                Label("New variation",systemImage:"shuffle").frame(maxWidth:.infinity).padding(9).panelShape(.faint,radius:9)
            }.buttonStyle(HoverButton())
        }.padding(20).frame(width:288)
    }
}
