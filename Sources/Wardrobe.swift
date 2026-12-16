import Foundation

// The travel window stores the complete game. The desktop only needs enough
// information to display the current outfit and signal an unopened bag.
struct TravelSnapshot: Decodable {
    struct Journey: Decodable { let end: Double }
    let trip: Journey?
    let bag: [Journey]
    let shirt, hat: String
    let owned: [String:Int]

    var outfit: Outfit {
        Outfit(shirt:(owned[shirt] ?? 0) > 0 ? shirt : "",
               hat:(owned[hat] ?? 0) > 0 ? hat : "")
    }
    func hasGift(at date: Date) -> Bool {
        !bag.isEmpty || (trip?.end ?? .infinity) <= date.timeIntervalSince1970*1000
    }
}

struct Outfit: Equatable {
    var shirt = ""
    var hat = ""

    // Coordinates are measured on the original seated and walking sprites.
    // A hat turns with the head. The shirt follows the shoulders instead.
    struct Placement {
        let x, y, size, angle: Double
        init(_ x: Double, _ y: Double, _ size: Double, _ angle: Double = 0) {
            self.x=x; self.y=y; self.size=size; self.angle=angle
        }
    }
    static func anchors(_ frame: Int, _ motion: PugMotion?) -> (body: Placement, head: Placement) {
        typealias P = Placement
        switch frame {
        case 0,1,2,3:
            let dx = Double([0,1,2,1][frame]), dy = Double([0,2,1,2][frame])
            return (P(88+dx,205+dy,5),P(115+dx,136+dy,6))
        case 4: return (P(93,205,5),P(120,136,6))
        case 5: return (P(107,225,4),P(128,136,6))
        case 6: return (P(114,226,4),P(117,132,6,-0.35))
        case 7: return (P(113,224,4),P(145,134,6,0.23))
        case 8: return (P(119,262,5.2,-0.66),P(118,192,6,0.06))
        case 9: return (P(116,241,4.5),P(109,174,6))
        case 10: return (P(150,251,4.2),P(100,217,6))
        case 11: return (P(185,210,2.8,0.16),P(112,214,6,-0.16))
        case 12: return (P(109,251,4.7,-0.21),P(118,181,6))
        case 13: return (P(140,194,4,0.33),P(144,109,6,0.09))
        case 14: return (P(105,224,4.6,0.12),P(111,154,6,0.1))
        case 15: return (P(99,211,4.6),P(120,144,6))
        case 16:
            let angle = Double(motion?.attention ?? 0)*0.007
            return (P(83,207+Double(motion?.chest ?? 0),5),P(106+80*angle,134-53*angle,6,angle))
        default:
            let (move,step) = Fidget.drawings[frame-Fidget.firstIndex]
            if move == .sleeping || move == .curled { return anchors(move.base,nil) }
            let (angle,lift) = move.headPose(step)
            // Same pivot as the yawn and scratch animation.
            return (P(107,225,4),P(150-22*cos(angle)-84*sin(angle),
                                   220-Double(lift)+22*sin(angle)-84*cos(angle),6,-angle))
        }
    }
}

#if canImport(CoreGraphics)
import CoreGraphics

extension Outfit {
    // Rasterize the small shared patterns once, including a one-pixel outline.
    private static let sprites: [String:CGImage] = {
        struct Catalog: Decodable {
            struct Item: Decodable { let art: [String] }
            let palette: [String:String]
            let items: [String:Item]
        }
        guard let file = Bundle.main.url(forResource:"Items",withExtension:"json"),
              let data = try? Data(contentsOf:file),
              let catalog = try? JSONDecoder().decode(Catalog.self,from:data) else { return [:] }
        let colors = catalog.palette.compactMapValues { hex -> UInt32? in
            guard let color = UInt32(hex.dropFirst(),radix:16) else { return nil }
            return (color << 8 | 255).bigEndian
        }
        return catalog.items.compactMapValues { item -> CGImage? in
            let w = (item.art.map { $0.count }.max() ?? 0)+2, h = item.art.count+2
            guard let c = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                    space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue),
                  let dark = colors["k"] else { return nil }
            let pixels = c.data!.assumingMemoryBound(to:UInt32.self)
            for (y,line) in item.art.enumerated() {
                for (x,code) in line.enumerated() {
                    guard let color = colors[String(code)] else { continue }
                    let n = (y+1)*w+x+1
                    for j in [n-1,n+1,n-w,n+w] where pixels[j] == 0 { pixels[j] = dark }
                    pixels[n] = color
                }
            }
            return c.makeImage()
        }
    }()

    func draw(on c: CGContext,index: Int,motion: PugMotion?,lift: Int) {
        guard !shirt.isEmpty || !hat.isEmpty else { return }
        let anchors = Self.anchors(index,motion)
        func stamp(_ key: String,_ pos: Placement,centered: Bool) {
            guard let image = Self.sprites[key] else { return }
            c.saveGState()
            c.interpolationQuality = .none
            c.translateBy(x:CGFloat(pos.x),y:CGFloat(Pug.height+lift)-CGFloat(pos.y))
            c.rotate(by:-CGFloat(pos.angle))
            c.scaleBy(x:CGFloat(pos.size),y:CGFloat(pos.size))
            let w = CGFloat(image.width), h = CGFloat(image.height)
            c.draw(image,in:CGRect(x:centered ? -w/2 : -1,y:centered ? -1 : 1-h,width:w,height:h))
            c.restoreGState()
        }
        stamp(shirt,anchors.body,centered:false)
        stamp(hat,anchors.head,centered:true)
    }
}
#endif
