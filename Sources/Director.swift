import Foundation
import FoundationModels

enum Director {
    static var available: Bool { SystemLanguageModel.default.availability == .available }

    static var ideas = [
        "An ancient forest shrine bathed in blue moonlight with drifting golden pollen",
        "A glass diamond levitating over a frozen lake, blue moonlight and falling stars",
        "A tunnel of amber hexagons in deep space with softly pulsing fireflies",
        "Lime green silk ribbons floating through the northern lights in slow motion",
        "A black hole with rose-gold rings, violet dust and a passing meteor shower",
        "A silver eclipse over graphite dunes, grainy and monochrome with a soft halo",
        "A tiny tangerine sun beyond a valley of turquoise waves, alive with fireflies",
        "A vast luminous portal made of triangles, pink and indigo with orbiting lights"
    ]
    enum Issue: LocalizedError {
        case unavailable
        var errorDescription: String? {
            "Apple Intelligence is unavailable. Check Apple Intelligence in System Settings. You can still mix scenes, effects and colors."
        }
    }

    static func create(_ prompt:String, from base:Scene) async throws -> Scene {
        guard available else { throw Issue.unavailable }
        typealias Schema = DynamicGenerationSchema
        func choice(_ name:String, _ description:String, _ options:[String]) -> Schema.Property {
            .init(name:name, description:description, schema:Schema(name:name.capitalized, anyOf:options))
        }
        func number(_ name:String, _ description:String) -> Schema.Property {
            .init(name:name, description:description, schema:Schema(type:Int.self,guides:[.range(1...9)]))
        }
        let root = Schema(name:"Composition",description:"An original generative art composition",properties:[
            .init(name:"title",description:"A short, poetic title of two or three words",schema:Schema(type:String.self)),
            choice("field","Horizon is a sun, waves and mountains. Vortex is a polygon tunnel. Silk is flowing fabric or light trails. Prism is a rotating crystal above a lake. Orbit is a black hole. Spirit Grove is an enchanted forest with moonlight, ancient ruins and water.", Field.allCases.map(\.rawValue)),
            choice("palette","Match the requested hues. Gold and amber are Fire. Green is Solarpunk. Cold blues are Glacier. Silver or gray is Grunge. Pinks are Vaporwave.",Style.allCases.map(\.rawValue)),
            choice("effect","An extra animated element matching the user's imagery. Choose None for simplicity.",Effect.allCases.map(\.rawValue)),
            .init(name:"primary",description:"Six RGB hex digits representing the main requested color",schema:Schema(type:String.self)),
            .init(name:"secondary",description:"Harmonious contrasting color as six RGB hexadecimal digits",schema:Schema(type:String.self)),
            .init(name:"highlight",description:"Brightest accent color as six RGB hexadecimal digits",schema:Schema(type:String.self)),
            number("size","Scale of focal point. For Vortex choose 1 for triangles, 3 for squares, 5 for pentagons, 7 for hexagons or 9 for heptagons."),
            number("bend","Degree of geometric distortion, twist, or wave height"),
            number("density","Amount of stardust and fine detail"),
            number("speed","Pace, 1 is almost still, 3 is gentle, 9 is fast"),
            number("glow","Amount of radiant bloom"),
            number("brightness","Overall brightness, 4 is dark, 8 is luminous")
        ])
        let schema = try GenerationSchema(root:root,dependencies:[])
        let instructions = """
        You are an art director for original abstract animated desktop wallpapers. Interpret the user's imagery using the closest mathematical scene and a harmonious set of colors. Respect explicit colors and effects, otherwise use the chosen palette. Keep motion subtle by default. Always use 6-digit RGB hex for colors. Give unique evocative titles without punctuation.
        """
        let request = """
        Use \(base.style.rawValue) only when the request contains no colors or visual style.
        Design a new composition for this description: \(prompt.prefix(650))
        """
        let session = LanguageModelSession(instructions:instructions)
        let response = try await session.respond(to:request,schema:schema,options:GenerationOptions(temperature:0.75))
        try Task.checkCancellation()
        let answer = response.content
        func string(_ key:String) throws -> String { try answer.value(String.self,forProperty:key) }
        func fraction(_ key:String) throws -> Double {
            let value = try answer.value(Int.self,forProperty:key)
            return Double(min(9,max(1,value))-1)/8
        }
        let field = Field(rawValue:try string("field")) ?? base.field
        var scene = field.demo
        scene.prompt = prompt
        let title = try string("title").trimmingCharacters(in:.whitespacesAndNewlines)
        if !title.isEmpty { scene.name = String(title.replacingOccurrences(of:"([a-z])([A-Z])",with:"$1 $2",options:.regularExpression).prefix(35)) }
        scene.style = Style(rawValue:try string("palette")) ?? base.style
        scene.effect = Effect(rawValue:try string("effect")) ?? .none
        var colors = scene.style.colors
        for (i,key) in ["primary","secondary","highlight"].enumerated() {
            let token = try string(key).trimmingCharacters(in:CharacterSet(charactersIn:"# \n"))
            if token.count == 6, let rgb = Int(token, radix:16), rgb >= 0 && rgb <= 0xffffff {
                if !colors.prefix(i).contains(rgb) { colors[i]=rgb }
            }
        }
        scene.custom = colors
        scene.seed = .random(in:0...39)
        scene.scale = try fraction("size") * 0.88 + 0.06
        scene.bend = try fraction("bend")
        scene.detail = try fraction("density")
        scene.speed = try 0.06 + 0.46 * fraction("speed")
        scene.glow = try 0.18 + 0.82 * fraction("glow")
        scene.brightness = try 0.36 + 0.64 * fraction("brightness")
        return scene
    }
}
