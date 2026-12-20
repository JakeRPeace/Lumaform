import SwiftUI

struct Workspace:View {
    @ObservedObject var studio:Studio
    @State private var showPrefs = false
    @State private var showDisplays = false
    var body:some View {
        VStack(spacing:0) {
            header
            Line()
            if studio.library { Library(studio:studio) }
            else {
                GeometryReader { proxy in
                    HStack(spacing:22) {
                        Editor(studio:studio)
                        Inspector(studio:studio).frame(width:min(373,max(310,proxy.size.width*0.283)))
                    }.padding(23)
                }
            }
        }.frame(minWidth:1040,minHeight:690)
            .background(RadialGradient(colors:[Color(0x211934),Color.studio],center:UnitPoint(x:0.32,y:-0.2),startRadius:0,endRadius:570))
            .ignoresSafeArea(.container,edges:.top)
            .foregroundStyle(.white).tint(.lavender).preferredColorScheme(.dark)
            .overlay(alignment:.bottom) {
                if let message=studio.message {
                    Text(message).font(.system(size:13,weight:.medium)).lineLimit(1)
                        .padding(.horizontal,19).padding(.vertical,11).panelShape(Color(0x302d3c),radius:19)
                        .shadow(color:.black.opacity(0.5),radius:15,y:4)
                        .padding(.bottom,26).allowsHitTesting(false).transition(.opacity.combined(with:.move(edge:.bottom)))
                }
            }.animation(.easeInOut(duration:0.2),value:studio.message)
            .alert("Lumaform",isPresented:Binding(get:{studio.error != nil},set:{if !$0 {studio.error=nil}})) {
                Button("OK",role:.cancel) {studio.error=nil}
            } message:{Text(studio.error ?? "")}
    }
    private var header:some View {
        ZStack {
            HStack(spacing:10) {
                if let path=Bundle.main.path(forResource:"Mark",ofType:"png"),let image=NSImage(contentsOfFile:path) {
                    Image(nsImage:image).resizable().frame(width:36,height:36)
                }
                Text("Lumaform").font(.system(size:21,weight:.bold,design:.rounded)).tracking(-0.6)
                Spacer()
                Button {showDisplays.toggle()} label: {
                    HStack(spacing:8) {
                        Glyph("display",14)
                        Text(studio.targetName).lineLimit(1).font(.system(size:13,weight:.medium)).frame(maxWidth:155)
                            .fixedSize(horizontal:true,vertical:false)
                        Glyph("chevron.down",10,.semibold).foregroundStyle(Color.muted)
                    }.padding(8).foregroundStyle(.white.opacity(0.84))
                }.buttonStyle(HoverButton()).popover(isPresented:$showDisplays) { displayMenu }
                    .help("Select a display")
                Rectangle().fill(Color.line).frame(width:1,height:20).padding(.horizontal,3)
                Button {showPrefs.toggle()} label: {
                    Glyph("gearshape",17).foregroundStyle(.white.opacity(0.82)).frame(width:32,height:32)
                }.buttonStyle(HoverButton()).popover(isPresented:$showPrefs){Preferences(studio:studio)}
                    .help("Settings").accessibilityLabel("Settings").keyboardShortcut(",",modifiers:.command)
            }.padding(.leading,94).padding(.trailing,21)
            HStack(spacing:2) {
                tab("Create","sparkles",false)
                tab("Library","square.grid.2x2",true)
            }.padding(4).panelShape(Color(0x111016).opacity(0.89),radius:13)
        }.frame(height:68)
    }
    private func tab(_ label:String,_ icon:String,_ isLibrary:Bool)->some View {
        let selected=studio.library == isLibrary
        return Button {
            studio.library=isLibrary
        } label:{
            HStack(spacing:7) {
                Glyph(icon,14,.medium).foregroundStyle(selected ? Color.lavender:.muted)
                Text(label).font(.system(size:13,weight:.semibold))
            }.frame(width:103,height:31)
                .foregroundStyle(selected ? .white:Color.muted)
                .panelShape(selected ? Color(0x312b42):.clear,radius:9,line:selected ? .white.opacity(0.065):.clear)
        }.buttonStyle(HoverButton(radius:9)).keyboardShortcut(isLibrary ? "2":"1",modifiers:.command)
    }
    private var displayMenu:some View {
        VStack(alignment:.leading,spacing:9) {
            Text("Wallpaper display").font(.headline).padding(.horizontal,6)
            ForEach(studio.displays,id:\.displayID) { screen in
                Button {
                    studio.data.display=studio.displays.count == 1 ? nil:screen.displayID
                    showDisplays=false
                } label:{
                    HStack {
                        Glyph("display")
                        VStack(alignment:.leading) {
                            Text(screen.localizedName)
                            Text(screen.dimensions).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if studio.data.display == screen.displayID || studio.displays.count == 1 {Glyph("checkmark",13).foregroundStyle(Color.lavender)}
                    }.padding(7)
                }.buttonStyle(HoverButton())
            }
            if studio.displays.count>1 {
                Button {studio.data.display=nil;showDisplays=false} label:{
                    HStack {
                        Text("All displays"); Spacer()
                        if studio.data.display == nil {Glyph("checkmark",13).foregroundStyle(Color.lavender)}
                    }.padding(7)
                }.buttonStyle(HoverButton())
            }
        }.padding(12).frame(width:246)
    }
}

struct Preferences:View {
    @ObservedObject var studio:Studio
    var body:some View {
        VStack(alignment:.leading,spacing:16) {
            LoginPreference(login:studio.login)
            UpdatePreference(updates:studio.updates)
            Line()
            Text("Playback").font(.headline)
            Picker("Frame rate",selection:$studio.data.fps) {
                ForEach([15,24,30,60],id:\.self) {Text("\($0) fps").tag($0)}
            }.onChange(of:studio.data.fps){studio.refresh()}
            Toggle("Limit to 15 fps in Low Power Mode",isOn:$studio.data.efficient).onChange(of:studio.data.efficient){studio.refresh()}
            Toggle("Full-resolution desktop",isOn:$studio.data.fullSize).onChange(of:studio.data.fullSize){studio.refresh()}
            Text("Higher frame rates and resolutions use more energy. The default desktop render is capped at 2160 pixels on its longest side.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            if let scene=studio.data.desktop {
                Line()
                Text("On your desktop").font(.headline)
                Text(scene.name)
                HStack {
                    Button(studio.data.paused ? "Resume":"Pause"){studio.toggleDesktop()}
                    Button("Stop wallpaper"){studio.stopWallpaper()}
                }
            }
            Line()
            Label(Director.available ? "Apple Intelligence available":"Apple Intelligence unavailable",systemImage:"apple.intelligence").font(.subheadline)
            Text("Prompts are processed on this Mac. Closing the window keeps an applied wallpaper running. Quitting restores your original desktop.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(19).frame(width:318)
    }
}

struct Editor: View {
    @ObservedObject var studio:Studio
    @State private var showEffects=false
    var body:some View {
        GeometryReader { proxy in
            let thumbHeight = max(62,min(98,proxy.size.width*0.09))
            VStack(spacing:0) {
                Preview(studio:studio)
                controls.frame(height:88)
                Line()
                HStack {
                    Text("Scenes").font(.system(size:17,weight:.semibold))
                    Spacer()
                    Button {showEffects.toggle()} label:{
                        HStack(spacing:7) {
                            Glyph("slider.horizontal.3",13,.medium)
                            Text(studio.scene.effect == .none ? "Effects":studio.scene.effect.rawValue).font(.system(size:13,weight:.medium))
                            Glyph("chevron.down",10,.semibold)
                        }.foregroundStyle(studio.scene.effect == .none ? Color.muted:.lavender).padding(.vertical,5).padding(.horizontal,5)
                    }.buttonStyle(HoverButton(radius:7)).popover(isPresented:$showEffects,arrowEdge:.top) { Effects(studio:studio) }
                }.padding(.top,16).padding(.bottom,13)
                HStack(spacing:13) {
                    ForEach(Field.allCases) { field in
                        let selected = studio.scene.field == field
                        Button { studio.choose(field.demo) } label:{
                            VStack(spacing:9) {
                                Thumbnail(engine:studio.engine,scene:field.demo)
                                    .frame(height:thumbHeight)
                                    .clipShape(RoundedRectangle(cornerRadius:11,style:.continuous))
                                    .overlay(RoundedRectangle(cornerRadius:11,style:.continuous).strokeBorder(.white.opacity(0.11)))
                                    .overlay(RoundedRectangle(cornerRadius:14,style:.continuous).stroke(Color(0xb18aff),lineWidth:2).padding(-3).opacity(selected ? 1:0))
                                    .shadow(color:.lavender.opacity(selected ? 0.17:0),radius:10)
                                Text(field.rawValue).foregroundStyle(selected ? Color.lavender:Color(0xbdbcc6)).font(.system(size:13,weight:selected ? .semibold:.medium))
                            }.contentShape(Rectangle())
                        }.buttonStyle(HoverButton(radius:11)).accessibilityAddTraits(selected ? .isSelected:[])
                            .help("Load the \(field.rawValue) preset")
                    }
                }.padding(.horizontal,3).padding(.bottom,2)
            }
        }
    }
    private var controls:some View {
        HStack(spacing:11) {
            VStack(alignment:.leading,spacing:5) {
                Text(studio.scene.name).font(.system(size:23,weight:.semibold)).tracking(-0.5).lineLimit(1)
                HStack(spacing:8) {
                    Text(studio.scene.custom != nil ? "Custom palette":studio.scene.style.rawValue)
                    Circle().fill(Color.muted.opacity(0.65)).frame(width:3,height:3)
                    Text(studio.selectedScreen?.dimensions ?? "")
                }.font(.system(size:13,weight:.regular)).foregroundStyle(Color.muted)
            }
            Spacer(minLength:0)
            Button {studio.export()} label:{
                Group {
                    if studio.saving {ProgressView().controlSize(.small)} else {Glyph("square.and.arrow.down",16)}
                }.frame(width:43,height:42).panelShape(.faint,radius:11)
            }.buttonStyle(HoverButton()).help("Export current frame as PNG").accessibilityLabel("Export current frame").disabled(studio.saving)
                .keyboardShortcut("s",modifiers:.command)
            if studio.applied {
                Menu {
                    Button(studio.data.paused ? "Resume Wallpaper":"Pause Wallpaper"){studio.toggleDesktop()}
                    Button("Stop Wallpaper"){studio.stopWallpaper()}
                } label:{
                    HStack {Glyph("checkmark.circle.fill",15); Text("Wallpaper Set").fontWeight(.semibold); Glyph("chevron.down",10)}
                        .padding(.horizontal,18).frame(height:42).foregroundStyle(Color(0x75edce))
                        .panelShape(Color(0x1b3432),radius:11)
                }.menuStyle(.button).buttonStyle(.plain).fixedSize()
            } else {
                Button {studio.apply()} label: {
                    HStack(spacing:8) {
                        Glyph("display",15,.semibold)
                        Text("Set Wallpaper").font(.system(size:14,weight:.semibold))
                    }.padding(.horizontal,21).frame(height:42)
                        .background(RoundedRectangle(cornerRadius:11,style:.continuous).fill(Color(0x8b62f6)))
                        .overlay(RoundedRectangle(cornerRadius:11,style:.continuous).strokeBorder(.white.opacity(0.16)))
                        .shadow(color:Color(0x7a3bea).opacity(0.23),radius:11,y:3)
                }.buttonStyle(HoverButton())
            }
        }
    }
}

struct Preview:View {
    @ObservedObject var studio:Studio
    var body:some View {
        ZStack {
            LiveCanvas(engine:studio.engine,scene:studio.scene,clock:studio.playhead,paused:studio.pausePreview,fps:studio.currentFPS)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
            VStack {
                HStack {
                    let still = studio.pausePreview || studio.scene.speed == 0
                    HStack(spacing:6) {
                        Circle().fill(still ? .gray:Color(0x4bf9c1)).frame(width:6,height:6).shadow(color:.mint.opacity(0.7),radius:4)
                        Text(still ? "STILL":"LIVE").font(.system(size:10,weight:.bold)).tracking(1.2)
                    }.padding(.horizontal,11).frame(height:26).panelShape(.black.opacity(0.4),radius:13,line:.white.opacity(0.15))
                    Spacer()
                    Bubble(symbol:studio.loved ? "heart.fill":"heart",hint:studio.loved ? "Remove from Favorites":"Save to Favorites",size:36,color:studio.loved ? Color(0xff609c):.white) {
                        studio.favorite()
                    }
                }
                Spacer()
                HStack(spacing:9) {
                    Spacer()
                    Bubble(symbol:studio.pausePreview ? "play.fill":"pause.fill",hint:studio.pausePreview ? "Play preview":"Pause preview",size:36) { studio.togglePreview() }
                    Bubble(symbol:"arrow.up.left.and.arrow.down.right",hint:"Full-screen preview",size:36){ studio.onPreview?() }
                }
            }.padding(16)
        }.clipShape(RoundedRectangle(cornerRadius:18,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:18,style:.continuous).strokeBorder(.white.opacity(0.14)))
            .shadow(color:.black.opacity(0.19),radius:12,y:6)
    }
}
