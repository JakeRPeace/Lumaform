import MetalKit
import AppKit

enum GraphicsError: LocalizedError {
    case metal, resource, render
    var errorDescription: String? {
        switch self {
        case .metal: return "Lumaform requires a Metal-capable display."
        case .resource: return "The app could not find its shader collection."
        case .render: return "Metal could not render this frame."
        }
    }
}

final class MetalEngine: @unchecked Sendable {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let pipeline: MTLRenderPipelineState

    init(source:URL? = Bundle.main.url(forResource:"Lights",withExtension:"metal")) throws {
        guard let gpu = MTLCreateSystemDefaultDevice(), let q = gpu.makeCommandQueue() else { throw GraphicsError.metal }
        guard let url = source else { throw GraphicsError.resource }
        device = gpu
        queue = q
        let lib = try gpu.makeLibrary(source:String(contentsOf:url,encoding:.utf8),options:nil)
        let state = MTLRenderPipelineDescriptor()
        state.vertexFunction = lib.makeFunction(name:"fullScreen")
        state.fragmentFunction = lib.makeFunction(name:"lightField")
        state.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try gpu.makeRenderPipelineState(descriptor:state)
    }

    func encode(scene:Scene,time:Double,texture:MTLTexture) throws -> MTLCommandBuffer {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let cb = queue.makeCommandBuffer(), let encoder = cb.makeRenderCommandEncoder(descriptor:pass) else { throw GraphicsError.render }
        encoder.setRenderPipelineState(pipeline)
        let data = scene.uniforms(width:texture.width, height:texture.height, time:time)
        data.withUnsafeBytes { encoder.setFragmentBytes($0.baseAddress!,length:$0.count,index:0) }
        encoder.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:3)
        encoder.endEncoding()
        return cb
    }

    func photo(_ scene:Scene, width:Int, height:Int, time:Double=0) throws -> CGImage {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:width,height:height,mipmapped:false)
        desc.storageMode = .shared
        desc.usage = .renderTarget
        guard let tex = device.makeTexture(descriptor:desc) else { throw GraphicsError.render }
        let cb = try encode(scene:scene,time:time,texture:tex)
        cb.commit()
        cb.waitUntilCompleted()
        if let error = cb.error { throw error }
        var bytes = Data(count:width*height*4)
        bytes.withUnsafeMutableBytes { ptr in
            tex.getBytes(ptr.baseAddress!, bytesPerRow:4*width, from:MTLRegionMake2D(0,0,width,height),mipmapLevel:0)
        }
        let info = CGBitmapInfo.byteOrder32Little.union(CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue))
        guard let provider = CGDataProvider(data:bytes as CFData),
              let image = CGImage(width:width,height:height,bitsPerComponent:8,bitsPerPixel:32,bytesPerRow:4*width,space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:info,provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
        else { throw GraphicsError.render }
        return image
    }
}
