// Run on a logged-in Mac with the desktop visible. This check uses separate
// temporary windows, with no changes to the user's wallpaper preferences.
import AppKit
import MetalKit

@main @MainActor struct PlaybackCheck {
    static func wait(_ seconds:Double) async {
        try? await Task.sleep(for:.seconds(seconds))
    }
    static func onScreen(_ window:NSWindow) -> Bool {
        let windows=CGWindowListCopyWindowInfo([.optionOnScreenOnly],kCGNullWindowID) as? [[String:Any]]
        let info=windows?.filter { ($0[kCGWindowNumber as String] as? Int)==window.windowNumber }
        return info?.first?[kCGWindowIsOnscreen as String] as? Bool == true
    }
    static func require(_ test:Bool, _ why:String) {
        if !test { print("FAIL",why); exit(1) }
    }
    static func main() throws {
        let app=NSApplication.shared
        app.setActivationPolicy(.regular)
        Task { @MainActor in
            do { try await check(app); exit(0) }
            catch { print("FAIL",error);exit(1) }
        }
        app.run()
    }
    static func check(_ app:NSApplication) async throws {
        let gpu=try MetalEngine(source:URL(fileURLWithPath:"Resources/Lights.metal"))
        guard let screen=NSScreen.main else { throw GraphicsError.metal }
        let wallpaper=Desktop()
        let sample=Field.vortex.demo
        wallpaper.clock.set(speed:sample.speed,paused:false)
        wallpaper.show(scene:sample,on:[screen],engine:gpu,fps:30,cap:1440,paused:false)
        defer { wallpaper.clear() }
        let editor=NSWindow(contentRect:NSRect(x:100,y:100,width:115,height:45),styleMask:[.titled],backing:.buffered,defer:false)
        editor.title="Hide test"
        editor.makeKeyAndOrderFront(nil)
        guard let desk=app.windows.first(where:{$0.contentView is LightView}), let view=desk.contentView as? LightView else {
            throw GraphicsError.render
        }
        // Stay above a wallpaper already running from another copy of Lumaform.
        desk.level = .init(rawValue:desk.level.rawValue+1)
        desk.orderFrontRegardless()
        await wait(0.65)
        require(onScreen(editor) && onScreen(desk),"Expected both windows before Hide")
        for i in 1...2 {
            app.activate(ignoringOtherApps:true)
            await wait(0.25)
            app.hide(nil)
            await wait(0.35)
            let start=view.presentedFrames
            await wait(0.65)
            let delta=view.presentedFrames-start
            print("Hide",i,"app hidden",app.isHidden,"editor onscreen",onScreen(editor),"wallpaper onscreen",onScreen(desk),"frames presented while hidden",delta)
            require(app.isHidden && !onScreen(editor),"Editor still visible")
            require(desk.isVisible && onScreen(desk),"Wallpaper disappeared")
            require(delta>1,"No motion during Hide")
            app.unhideWithoutActivation()
            await wait(0.25)
            require(onScreen(editor) && onScreen(desk),"Windows missing after Unhide")
        }
        editor.orderOut(nil)
        await wait(0.35)
        let start=view.presentedFrames
        await wait(0.35)
        require(onScreen(desk) && view.presentedFrames>start,"Wallpaper stopped without editor")
        wallpaper.clear()
        require(!desk.isVisible,"Stop did not remove desktop")
        print("PASS Hide, Unhide, dismiss editor and stop")
        var checked=0
        for field in Field.allCases {
            for style in Style.allCases {
                var scene=field.demo
                scene.style=style
                let one=try gpu.photo(scene,width:384,height:240,time:0)
                let two=try gpu.photo(scene,width:384,height:240,time:0.3)
                require(!CFEqual(one.dataProvider!.data!,two.dataProvider!.data!),"Unchanging frames for \(field) / \(style)")
                checked+=1
            }
        }
        print("PASS motion across",checked,"scene/style combinations")
    }
}
