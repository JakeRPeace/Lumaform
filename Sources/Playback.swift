import SwiftUI
import MetalKit

@MainActor final class Playhead {
    private var epoch = CACurrentMediaTime()
    private var anchor = 0.0
    private var rate = 0.0
    var time:Double { anchor + (CACurrentMediaTime()-epoch)*rate }
    func set(speed:Double, paused:Bool, start:Double? = nil) {
        anchor = start ?? time
        epoch = CACurrentMediaTime()
        rate = paused ? 0 : speed*1.12
    }
}

@MainActor final class LightView: NSView {
    let engine: MetalEngine
    private var scene: Scene
    private let clock: Playhead
    private let desktop: Bool
    private var timer: Timer?
    private var fps = 0
    private var frozen = false
    private var needsFrame = true
    private var cap: CGFloat = 2048
    private let surface = CAMetalLayer()
    private let frames = DispatchSemaphore(value:2)
    #if PLAYBACK_CHECK
    private(set) var presentedFrames = 0
    #endif
    init(engine:MetalEngine,scene:Scene,clock:Playhead,desktop:Bool = false) {
        self.engine = engine
        self.scene = scene
        self.clock = clock
        self.desktop = desktop
        super.init(frame:.zero)
        surface.device = engine.device
        surface.framebufferOnly = true
        surface.pixelFormat = .bgra8Unorm
        surface.colorspace = CGColorSpace(name:CGColorSpace.sRGB)
        surface.maximumDrawableCount = 3
        layer = surface
        wantsLayer = true
    }
    required init(coder:NSCoder){ fatalError() }
    override func layout() {
        super.layout()
        resizeSurface()
    }
    private func resizeSurface() {
        let size = convertToBacking(bounds).size
        guard size.width > 1 && size.height > 1 else { return }
        let scale = min(1,cap/max(size.width,size.height))
        let target = CGSize(width:(size.width*scale).rounded(),height:(size.height*scale).rounded())
        if surface.drawableSize != target {
            surface.drawableSize = target
            needsFrame = true
        }
    }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        needsFrame = true
        resizeSurface()
        restartTimer()
    }
    func configure(_ next:Scene, paused:Bool, fps:Int, cap:CGFloat) {
        if scene != next || self.cap != cap || paused != frozen {
            scene = next
            frozen = paused
            self.cap = cap
            needsFrame = true
            resizeSurface()
        }
        if self.fps != fps {
            self.fps = fps
            restartTimer()
        }
    }
    func stop() { timer?.invalidate(); timer = nil }
    private func restartTimer() {
        stop()
        guard window != nil, fps>0 else { return }
        let timer = Timer(timeInterval:1/Double(fps),repeats:true) { [weak self] _ in
            MainActor.assumeIsolated { self?.render() }
        }
        self.timer = timer
        RunLoop.main.add(timer,forMode:.common)
    }
    private func render() {
        guard let window, window.isVisible, (desktop || window.occlusionState.contains(.visible)),
              (needsFrame || (!frozen && scene.speed>0.0001)), bounds.width > 1, bounds.height > 1,
              frames.wait(timeout:.now()) == .success else { return }
        guard let drawable = surface.nextDrawable(),
              let cb = try? engine.encode(scene:scene,time:clock.time,texture:drawable.texture) else {
            frames.signal()
            return
        }
        cb.addCompletedHandler { [frames] _ in frames.signal() }
        #if PLAYBACK_CHECK
        drawable.addPresentedHandler { [weak self] frame in
            if frame.presentedTime > 0 {
                DispatchQueue.main.async { [weak self] in self?.presentedFrames += 1 }
            }
        }
        #endif
        cb.present(drawable)
        cb.commit()
        needsFrame = false

    }
}

struct LiveCanvas:NSViewRepresentable {
    let engine:MetalEngine
    let scene:Scene
    let clock:Playhead
    let paused:Bool
    let fps:Int
    func makeNSView(context:Context) -> LightView {
        LightView(engine:engine,scene:scene,clock:clock)
    }
    func updateNSView(_ view:LightView,context:Context) {
        view.configure(scene,paused:paused,fps:fps,cap:2160)
    }
    static func dismantleNSView(_ view:LightView,coordinator:()) { view.stop() }
}

private final class UnderlayWindow:NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor final class Desktop {
    private var layers:[(NSWindow,LightView)] = []
    let clock = Playhead()
    func clear() {
        for (panel,canvas) in layers {
            canvas.stop()
            panel.orderOut(nil)
            panel.contentView = nil
            panel.close()
        }
        layers.removeAll()
    }
    func show(scene:Scene, on screens:[NSScreen], engine:MetalEngine, fps:Int, cap:CGFloat, paused:Bool) {
        clear()
        for screen in screens {
            let panel = UnderlayWindow(contentRect:screen.frame,styleMask:.borderless,backing:.buffered,defer:false)
            panel.isReleasedWhenClosed = false
            // Hide and Hide Others should affect only the editor and preview.
            panel.canHide = false
            panel.hidesOnDeactivate = false
            panel.isExcludedFromWindowsMenu = true
            panel.level = .init(rawValue:Int(CGWindowLevelForKey(.desktopWindow))+1)
            panel.ignoresMouseEvents = true
            panel.isOpaque = true
            panel.hasShadow = false
            panel.backgroundColor = .black
            panel.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle]
            panel.sharingType = .readOnly
            panel.animationBehavior = .none
            panel.isRestorable = false
            let canvas = LightView(engine:engine,scene:scene,clock:clock,desktop:true)
            panel.contentView = canvas
            panel.setFrame(screen.frame,display:true)
            canvas.configure(scene,paused:paused,fps:fps,cap:cap)
            panel.orderFrontRegardless()
            layers.append((panel,canvas))
        }
    }
    func update(scene:Scene,fps:Int,cap:CGFloat,paused:Bool) {
        for (_,view) in layers { view.configure(scene,paused:paused,fps:fps,cap:cap) }
    }
}
