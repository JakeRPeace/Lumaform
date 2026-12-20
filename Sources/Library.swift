import SwiftUI

struct Library:View {
    @ObservedObject var studio:Studio
    @State private var lovedOnly = false
    @State private var deleting:Entry?
    var items:[Entry] {studio.data.history.filter{!lovedOnly || $0.loved}}
    var body:some View {
        VStack(alignment:.leading,spacing:22) {
            HStack {
                Text("Library").font(.system(size:26,weight:.semibold))
                Spacer()
                Picker("Filter",selection:$lovedOnly) {
                    Text("All").tag(false)
                    Text("Favorites").tag(true)
                }.labelsHidden().pickerStyle(.segmented).frame(width:190)
            }
            if items.isEmpty {
                VStack(spacing:14) {
                    Spacer()
                    Glyph(lovedOnly ? "heart":"square.grid.2x2",43,.light).foregroundStyle(Color.lavender)
                    Text(lovedOnly ? "No favorites yet":"Your collection starts here").font(.title2).fontWeight(.semibold)
                    Text(lovedOnly ? "Click the heart on a preview to save it here.":"Generated wallpapers, favorites and applied scenes appear here.")
                        .foregroundStyle(Color.muted)
                    Button {studio.library=false} label:{
                        Label("Create a wallpaper",systemImage:"sparkles").fontWeight(.semibold).padding(.horizontal,18).frame(height:40).actionFill()
                    }.buttonStyle(HoverButton()).padding(.top,6)
                    Spacer()
                }.frame(maxWidth:.infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns:[GridItem(.adaptive(minimum:276),spacing:19)],spacing:19) {
                        ForEach(items) { entry in
                            VStack(spacing:0) {
                                Button {studio.choose(entry.scene)} label:{
                                    Thumbnail(engine:studio.engine,scene:entry.scene)
                                        .aspectRatio(1.72,contentMode:.fit).contentShape(Rectangle())
                                }.buttonStyle(HoverButton()).help("Open in Create")
                                HStack {
                                    Button {studio.choose(entry.scene)} label:{
                                        VStack(alignment:.leading,spacing:4) {
                                            Text(entry.scene.name).font(.system(size:15,weight:.semibold)).lineLimit(1)
                                            Text(entry.scene.field.rawValue+"  ·  "+(entry.scene.custom == nil ? entry.scene.style.rawValue:"Custom palette")).foregroundStyle(Color.muted).font(.caption)
                                        }
                                    }.buttonStyle(.plain)
                                    Spacer()
                                    Button {
                                        if let i=studio.data.history.firstIndex(where:{$0.id==entry.id}) {
                                            studio.data.history[i].loved.toggle()
                                            studio.persist()
                                        }
                                    } label:{Glyph(entry.loved ? "heart.fill":"heart").foregroundStyle(entry.loved ? Color(0xff609c):.muted).padding(5)}
                                        .buttonStyle(HoverButton()).help("Toggle favorite")
                                    Button {deleting=entry} label:{Glyph("trash",14).padding(5).foregroundStyle(Color.muted)}
                                        .buttonStyle(HoverButton()).help("Remove from Library")
                                }.padding(14)
                            }.background(Color.panel).clipShape(RoundedRectangle(cornerRadius:15))
                                .overlay(RoundedRectangle(cornerRadius:15).strokeBorder(Color.line))
                        }
                    }.padding(2)
                }
            }
        }.padding(28)
        .alert("Remove wallpaper?",isPresented:Binding(get:{deleting != nil},set:{if !$0{deleting=nil}}),presenting:deleting){item in
            Button("Remove",role:.destructive){studio.data.history.removeAll{$0.id == item.id}; studio.persist()}
            Button("Cancel",role:.cancel){}
        } message:{item in Text("Remove “\(item.scene.name)” from your library? Your desktop will stay as it is.")}
    }
}
