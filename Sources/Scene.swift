import Foundation
import simd

enum Field: String, Codable, CaseIterable, Identifiable {
    case horizon = "Horizon", vortex = "Vortex", silk = "Silk", prism = "Prism", orbit = "Orbit", grove = "Spirit Grove"
    var id: String { rawValue }
    var index: Int { Self.allCases.firstIndex(of:self)! }
    var demo: Scene {
        switch self {
        case .horizon: return Scene()
        case .vortex: return Scene(name:"Pulse Engine", prompt:"A twisting tunnel of luminous polygons and high-speed stardust", field:self, style:.ember, seed:9, scale:0.48, bend:0.72)
        case .silk: return Scene(name:"Liquid Bloom", prompt:"Translucent ribbons of light drifting like silk in a solar wind", field:self, style:.solar, seed:4, scale:0.54, bend:0.54)
        case .prism: return Scene(name:"Crystal Lake", prompt:"A floating crystal above a lake of glacial light, under distant stars", field:self, style:.ice, seed:10, scale:0.65, bend:0.38)
        case .grove: return Scene(name:"Spirit Grove", prompt:"A moonlit forest with a mossy stone arch, wandering fireflies and shimmering water", field:self, style:.solar, seed:6.2, scale:0.55, bend:0.52, detail:0.78, speed:0.24, glow:0.76)
        case .orbit: return Scene(name:"Event Horizon", prompt:"A luminous black hole bending starlight into a burning ring", field:self, style:.haze, seed:17, scale:0.48, bend:0.54)
        }
    }
}

enum Style: String, Codable, CaseIterable, Identifiable {
    case cyber = "Cyberpunk", solar = "Solarpunk", grunge = "Grunge", ember = "Fire", ice = "Glacier", haze = "Vaporwave"
    var id: String { rawValue }
    var colors: [Int] {
        switch self {
        case .cyber:  return [0xff178c,0x0fcbff,0xff9656,0x6622ff]
        case .solar:  return [0xb2ff44,0x00f0b1,0xffd460,0x008577]
        case .grunge: return [0xbab4a6,0x97a2ac,0xfff1ca,0x66626a]
        case .ember:  return [0xff3506,0xff9b16,0xffda74,0xb40b24]
        case .ice:    return [0x5d94ff,0x3afff5,0xbfecff,0x3044c5]
        case .haze:   return [0xff53cb,0x8ba1ff,0xffb595,0x9b3dfa]
        }
    }
}

enum Effect: String, Codable, CaseIterable, Identifiable {
    case none = "None", aurora = "Aurora", meteors = "Meteors", halo = "Orbital rings", dust = "Fireflies"
    var id: String { rawValue }
    var index: Int { Self.allCases.firstIndex(of:self)! }
}

struct Scene: Codable, Equatable, Hashable {
    var name = "Neon Horizon"
    var prompt = "A glowing eclipse above rolling waves of neon light, drifting through a sea of stars"
    var field: Field = .horizon
    var style: Style = .cyber
    var custom: [Int]? = nil
    var seed: Double = 2.5
    var scale: Double = 0.56
    var bend: Double = 0.48
    var detail: Double = 0.68
    var speed: Double = 0.22
    var glow: Double = 0.70
    var brightness: Double = 0.90
    var effect: Effect = .none
    var colors: [Int] {
        if let custom, custom.count == 4 { return custom }
        return style.colors
    }
    func uniforms(width:Int, height:Int, time:Double) -> [SIMD4<Float>] {
        var values = [
            SIMD4(Float(width),Float(height),Float(time),Float(field.index)),
            SIMD4(Float(seed),Float(scale),Float(bend),Float(detail)),
            SIMD4(Float(glow),Float(brightness),style == .grunge ? 1:0,Float(effect.index))
        ]
        for hex in colors {
            values.append(SIMD4<Float>(Float((hex >> 16)&255)/255,Float((hex >> 8)&255)/255,Float(hex&255)/255,1))
        }
        return values
    }
}
