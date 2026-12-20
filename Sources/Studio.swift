import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct Entry:Identifiable,Codable {
    var id = UUID()
    var scene:Scene
    var loved = false
}
struct StateFile:Codable {
    var scene = Scene()
    var history:[Entry] = []
    var desktop:Scene?
    var paused = false
    var display:UInt32? = nil
    var appliedDisplay:UInt32? = nil
    var fps = 30
    var efficient = true
    var fullSize = false
}

extension NSScreen {
    var displayID:UInt32 { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0 }
    var pixels:CGSize { convertRectToBacking(frame).size }
    var dimensions:String { "\(Int(pixels.width)) × \(Int(pixels.height))" }
}

@MainActor final class Studio:ObservableObject {
    let updates = Updates()
    let login:LoginItem
    let engine:MetalEngine
    let playhead = Playhead()
    let desktop = Desktop()
    @Published var data:StateFile
    @Published var prompt:String
    @Published var library = false
    @Published var pausePreview = false
    @Published var generating = false
    @Published var message:String?
    @Published var error:String?
    @Published var displays = NSScreen.screens
    @Published var saving = false
    private var task:Task<Void,Never>?
    private var dismiss:Task<Void,Never>?
    private var asleep = false
    var onPreview:(()->Void)?
    var onOpen:(()->Void)?
    var scene:Scene {
        get { data.scene }
        set {
            data.scene = newValue
            playhead.set(speed:scene.speed,paused:pausePreview)
        }
    }
    var selectedScreen:NSScreen? {
        displays.first(where:{ $0.displayID == data.display }) ?? displays.first
    }
    var targetName:String {
        data.display == nil && displays.count>1 ? "All displays" : selectedScreen?.localizedName ?? "Display"
    }
    var applied:Bool { data.desktop == scene && data.display == data.appliedDisplay }
    var loved:Bool { data.history.first(where:{$0.scene == scene})?.loved == true }
    var currentFPS:Int { data.efficient && ProcessInfo.processInfo.isLowPowerModeEnabled ? 15 : data.fps }
    var renderCap:CGFloat { data.fullSize ? 8192 : 2160 }
    var desktopPaused:Bool { data.paused || asleep }

    init(engine:MetalEngine, login:LoginItem, resumeWallpaper:Bool) {
        self.login = login
        self.engine = engine
        var restored = StateFile()
        if let raw = UserDefaults.standard.data(forKey:"studio"),
           let state = try? JSONDecoder().decode(StateFile.self,from:raw) {
            restored = state
        }
        if let id = restored.display, !NSScreen.screens.contains(where:{$0.displayID == id}) {
            restored.display = nil
        }
        // Pause is temporary at login. An explicit Stop clears the applied scene.
        if resumeWallpaper && restored.desktop != nil { restored.paused = false }
        data = restored
        prompt = restored.scene.prompt
        playhead.set(speed:scene.speed,paused:false)
        if let active = data.desktop {
            desktop.clock.set(speed:active.speed,paused:desktopPaused)
            rebuildDesktop()
            if resumeWallpaper { persist() }
        }
    }
    func persist() {
        if let raw = try? JSONEncoder().encode(data) { UserDefaults.standard.set(raw,forKey:"studio") }
    }
    func notify(_ text:String) {
        dismiss?.cancel()
        message = text
        dismiss = Task {
            try? await Task.sleep(for:.seconds(2.7))
            if !Task.isCancelled { message = nil }
        }
    }
    func choose(_ item:Scene) {
        cancel()
        scene = item
        prompt = item.prompt
        playhead.set(speed:scene.speed,paused:pausePreview,start:0)
        library = false
    }
    func style(_ selection:Style) {
        scene.style = selection
        scene.custom = nil
    }
    func inspire() {
        prompt = Director.ideas.filter{$0 != prompt}.randomElement() ?? Scene().prompt
    }
    func generate() {
        if generating { cancel(); return }
        let query = prompt.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        generating = true
        let base = scene
        task = Task {
            defer { if !Task.isCancelled { generating = false; task = nil } }
            do {
                let result = try await Director.create(query,from:base)
                try Task.checkCancellation()
                scene = result
                playhead.set(speed:result.speed,paused:pausePreview,start:0)
                remember()
                notify("Generated and saved to Library")
            } catch {
                if !Task.isCancelled { self.error = error.localizedDescription }
            }
        }
    }
    func cancel() {
        task?.cancel()
        task = nil
        generating = false
    }
    func remember(favorite:Bool? = nil) {
        var entry = Entry(scene:scene)
        if let i=data.history.firstIndex(where:{$0.scene == scene}) { entry = data.history.remove(at:i) }
        if let favorite { entry.loved = favorite }
        data.history.insert(entry,at:0)
        if data.history.filter({!$0.loved}).count > 80, let i=data.history.lastIndex(where:{!$0.loved}) {
            data.history.remove(at:i)
        }
        persist()
    }
    func favorite() {
        remember(favorite:!loved)
        notify(loved ? "Added to Favorites" : "Removed from Favorites")
    }
    func togglePreview() {
        pausePreview.toggle()
        playhead.set(speed:scene.speed,paused:pausePreview)
    }
    func apply() {
        data.desktop = scene
        data.paused = false
        data.appliedDisplay = data.display
        desktop.clock.set(speed:scene.speed,paused:desktopPaused,start:playhead.time)
        rebuildDesktop()
        remember()
        notify("Live wallpaper set on \(targetName)")
    }
    func rebuildDesktop() {
        guard let active = data.desktop else { return }
        let screens = displays.filter { data.appliedDisplay == nil || $0.displayID == data.appliedDisplay }
        desktop.show(scene:active,on:screens,engine:engine,fps:currentFPS,cap:renderCap,paused:desktopPaused)
    }
    func refresh() {
        if let active = data.desktop {
            desktop.clock.set(speed:active.speed,paused:desktopPaused)
            desktop.update(scene:active,fps:currentFPS,cap:renderCap,paused:desktopPaused)
        }
        objectWillChange.send()
        persist()
    }
    func wake(_ awake:Bool) {
        asleep = !awake
        refresh()
    }
    func stopWallpaper() {
        desktop.clear()
        data.desktop = nil
        data.paused = false
        notify("Original desktop restored")
        persist()
    }
    func toggleDesktop() {
        data.paused.toggle()
        refresh()
    }
    func export() {
        guard !saving else { return }
        let panel = NSSavePanel()
        panel.title = "Export Current Frame"
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = scene.name.replacingOccurrences(of:"/",with:"-")+".png"
        let item = scene, time = playhead.time
        let size = selectedScreen?.pixels ?? CGSize(width:3840,height:2160)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        saving = true
        Task {
            defer {saving = false}
            do {
                try await Task.detached(priority:.userInitiated) { [engine] in
                    let image = try engine.photo(item,width:Int(size.width),height:Int(size.height),time:time)
                    guard let png = NSBitmapImageRep(cgImage:image).representation(using:.png,properties:[:]) else { throw GraphicsError.render }
                    try png.write(to:url,options:.atomic)
                }.value
                notify("Saved \(url.lastPathComponent)")
            } catch { self.error = error.localizedDescription }
        }
    }
}
