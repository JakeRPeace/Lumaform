import SwiftUI
import AppKit

final class TheaterWindow:NSWindow {
    override var canBecomeKey:Bool { true }
    override func cancelOperation(_ sender:Any?) { close() }
    override func keyDown(with event:NSEvent) {
        if event.keyCode == 53 {close()} else {super.keyDown(with:event)}
    }
}
struct Theater:View {
    @ObservedObject var studio:Studio
    let close:()->Void
    @State private var visible = true
    @State private var hideTask:Task<Void,Never>?
    var body:some View {
        ZStack {
            LiveCanvas(engine:studio.engine,scene:studio.scene,clock:studio.playhead,paused:studio.pausePreview,fps:studio.currentFPS)
            VStack {
                HStack {
                    Bubble(symbol:"xmark",hint:"Exit full screen (Esc)",size:40,action:close)
                    Spacer()
                    Bubble(symbol:studio.pausePreview ? "play.fill":"pause.fill",hint:"Toggle preview",size:40){studio.togglePreview()}
                }
                Spacer()
            }.padding(43).opacity(visible ? 1:0)
        }.background(Color.black).ignoresSafeArea().preferredColorScheme(.dark)
            .onAppear{reveal()}.onContinuousHover{_ in reveal()}
            .onTapGesture(count:2,perform:close)
    }
    private func reveal(){
        hideTask?.cancel()
        visible=true
        hideTask=Task {
            try? await Task.sleep(for:.seconds(2))
            if !Task.isCancelled {withAnimation{visible=false}}
        }
    }
}

@MainActor final class AppDelegate:NSObject,NSApplicationDelegate,NSWindowDelegate,NSMenuDelegate {
    var studio:Studio!
    var main:NSWindow!
    var theater:NSWindow?
    var status:NSStatusItem?
    func applicationDidFinishLaunching(_ notification:Notification) {
        let login = LoginItem()
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--enable-login") && !login.needsApproval {
            login.setEnabled(true)
        }
        // Login Items and manual launches use the same executable. When login is
        // enabled, a cold start stays quiet. Reopening the running app shows Create.
        let quiet = (login.enabled || arguments.contains("--background")) && !arguments.contains("--show-editor")
        do {studio=Studio(engine:try MetalEngine(),login:login,resumeWallpaper:quiet && !arguments.contains("--after-update"))}
        catch {
            NSAlert(error:error).runModal()
            NSApp.terminate(nil)
            return
        }
        installMenus()
        NotificationCenter.default.addObserver(self,selector:#selector(displayChanged),name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NotificationCenter.default.addObserver(self,selector:#selector(powerChanged),name:.NSProcessInfoPowerStateDidChange,object:nil)
        let nc=NSWorkspace.shared.notificationCenter
        nc.addObserver(self,selector:#selector(sleeping),name:NSWorkspace.screensDidSleepNotification,object:nil)
        nc.addObserver(self,selector:#selector(waking),name:NSWorkspace.screensDidWakeNotification,object:nil)
        if arguments.contains("--preview-grove") { studio.choose(Field.grove.demo) }
        if !quiet { showWindow() }
        if arguments.contains("--enable-updates") {studio.updates.automatic=true}
        studio.updates.start(self)
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        studio?.login.refresh()
    }
    private func createEditor() {
        let screen=NSScreen.main?.visibleFrame ?? NSRect(x:0,y:0,width:1280,height:840)
        let rect=NSRect(x:0,y:0,width:min(1216,screen.width-40),height:min(802,screen.height-32))
        main=NSWindow(contentRect:rect,styleMask:[.titled,.closable,.miniaturizable,.resizable,.fullSizeContentView],backing:.buffered,defer:false)
        main.title="Lumaform"
        main.titleVisibility = .hidden
        main.titlebarAppearsTransparent=true
        main.isMovableByWindowBackground=true
        main.isReleasedWhenClosed=false
        main.minSize=NSSize(width:1040,height:690)
        main.appearance=NSAppearance(named:.darkAqua)
        main.backgroundColor=NSColor(Color.studio)
        main.contentView=NSHostingView(rootView:Workspace(studio:studio))
        main.setContentSize(rect.size)
        main.center()
        main.delegate=self
        studio.onPreview = { [weak self] in self?.fullScreen() }
        main.isRestorable = false
    }
    @objc func displayChanged() {
        studio.displays=NSScreen.screens
        if let id=studio.data.display, !studio.displays.contains(where:{$0.displayID==id}) {studio.data.display=nil}
        studio.rebuildDesktop()
    }
    @objc func powerChanged() {studio.refresh()}
    @objc func sleeping() {studio.wake(false)}
    @objc func waking() {studio.wake(true)}
    @objc func showWindow() {
        guard studio != nil else { return }
        if main == nil { createEditor() }
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
            // Give the Dock one run-loop turn to complete the transition.
            DispatchQueue.main.asyncAfter(deadline:.now()+0.12) { [weak self] in self?.presentEditor() }
            return
        }
        presentEditor()
    }
    private func presentEditor() {
        theater?.close()
        if NSApp.isHidden { NSApp.unhide(nil) }
        if main.isMiniaturized { main.deminiaturize(nil) }
        main.makeKeyAndOrderFront(nil)
        positionButtons()
        NSApp.activate(ignoringOtherApps:true)
    }
    func windowDidResize(_ notification:Notification) {positionButtons()}
    func windowDidBecomeKey(_ notification:Notification){positionButtons()}
    private func positionButtons() {
        guard main != nil,!main.styleMask.contains(.fullScreen) else {return}
        guard let anchor=main.standardWindowButton(.closeButton), let holder=anchor.superview, let bar=holder.superview else{return}
        if holder.frame.height < 68 {
            var rect = holder.frame
            rect.size.height=68
            rect.origin.y=bar.bounds.height-68
            holder.frame=rect
        }
        for (i,kind) in [NSWindow.ButtonType.closeButton,.miniaturizeButton,.zoomButton].enumerated() {
            if let b=main.standardWindowButton(kind) {
                b.setFrameOrigin(NSPoint(x:19+20*CGFloat(i),y:(holder.bounds.height-b.bounds.height)/2))
            }
        }
    }
    func fullScreen() {
        guard let screen=main.screen ?? NSScreen.main else {return}
        let window=TheaterWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
        window.isReleasedWhenClosed=false
        window.delegate=self
        window.level = .statusBar
        window.backgroundColor = .black
        window.collectionBehavior = [.fullScreenAuxiliary]
        window.setFrame(screen.frame,display:true)
        window.contentView = NSHostingView(rootView:Theater(studio:studio){ [weak window] in window?.close() })
        theater=window
        window.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification:Notification) {
        guard let window=notification.object as? NSWindow else {return}
        if window === theater {theater=nil}
        if window === main {
            studio.persist()
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.main.isVisible else { return }
                NSApp.setActivationPolicy(.accessory)
                self.studio.updates.installIfReady()
            }
        }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {showWindow();return true}
    func applicationWillTerminate(_ notification:Notification) {
        studio?.updates.cleanup()
        studio?.persist()
        studio?.desktop.clear()
    }
    @objc func toggleLogin() {
        studio.login.refresh()
        studio.login.setEnabled(!studio.login.enabled)
        if let failure=studio.login.failure, !studio.login.needsApproval {
            showWindow()
            studio.error=failure
        }
    }
    @objc func toggleDesktop(){studio.toggleDesktop()}
    @objc func removeDesktop(){studio.stopWallpaper()}
    func installMenus() {
        let menu=NSMenu()
        let app=NSMenu()
        app.addItem(withTitle:"About Lumaform",action:#selector(NSApplication.orderFrontStandardAboutPanel(_:)),keyEquivalent:"")
        app.addItem(.separator())
        app.addItem(withTitle:"Hide Lumaform",action:#selector(NSApplication.hide(_:)),keyEquivalent:"h")
        app.addItem(withTitle:"Quit Lumaform",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu=app
        let edit=NSMenu(title:"Edit")
        for (label,sel,key) in [("Undo","undo:","z"),("Redo","redo:","Z"),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a")] {
            edit.addItem(withTitle:label,action:Selector(sel),keyEquivalent:key)
        }
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu=edit
        let window=NSMenu(title:"Window")
        window.addItem(withTitle:"Show Lumaform",action:#selector(showWindow),keyEquivalent:"0").target=self
        window.addItem(withTitle:"Minimize",action:#selector(NSWindow.performMiniaturize(_:)),keyEquivalent:"m")
        window.addItem(withTitle:"Close",action:#selector(NSWindow.performClose(_:)),keyEquivalent:"w")
        menu.addItem(withTitle:"",action:nil,keyEquivalent:"").submenu=window
        NSApp.mainMenu=menu
        status=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
        status?.button?.image=NSImage(systemSymbolName:"waveform.path",accessibilityDescription:"Lumaform")
        status?.button?.toolTip="Lumaform"
        let tray=NSMenu()
        tray.delegate=self
        status?.menu=tray
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        menu.removeAllItems()
        menu.addItem(withTitle:"Show Lumaform",action:#selector(showWindow),keyEquivalent:"").target=self
        if let item=studio.data.desktop {
            menu.addItem(.separator())
            menu.addItem(withTitle:item.name,action:nil,keyEquivalent:"")
            menu.addItem(withTitle:studio.data.paused ? "Resume Wallpaper":"Pause Wallpaper",action:#selector(toggleDesktop),keyEquivalent:"").target=self
            menu.addItem(withTitle:"Stop Wallpaper",action:#selector(removeDesktop),keyEquivalent:"").target=self
        }
        menu.addItem(.separator())
        studio.login.refresh()
        let login = menu.addItem(withTitle:studio.login.needsApproval ? "Allow in Login Items…" : "Launch at Login",action:#selector(toggleLogin),keyEquivalent:"")
        login.target=self
        login.state=studio.login.enabled ? .on : .off
        menu.addItem(withTitle:"Quit Lumaform",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
    }
}
@main enum LumaformApp {
    @MainActor static func main(){
        if ProcessInfo.processInfo.arguments.contains("--login-status") {
            print(LoginItem.summary)
            return
        }
        let app=NSApplication.shared
        let delegate=AppDelegate()
        app.setActivationPolicy(.accessory)
        app.delegate=delegate
        withExtendedLifetime(delegate){app.run()}
    }
}
