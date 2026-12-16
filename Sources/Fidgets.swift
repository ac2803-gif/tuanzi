import Foundation

// Each extra drawing is derived from one of the original sprites. Indexing them
// like the sheet keeps rendering, hit testing and GIF / browser export in sync.
enum Fidget: CaseIterable {
    case yawn, scratch, sleeping, curled

    var base: Int {
        switch self {
        case .yawn, .scratch: return 5
        case .sleeping: return 10
        case .curled: return 11
        }
    }

    static let firstIndex = 17
    static let dreamPeriod = 28
    static let drawings: [(move: Fidget, step: Int)] = allCases.flatMap { move in
        let count = Int(move.keys.map { $0.1 }.max()!)
        return (1...count).map { (move,$0) }
    }

    // Times are seconds, values are joint positions. The pauses and strokes
    // have different lengths so that the paw doesn't tap like a metronome.
    private var keys: [(Double,Double)] {
        switch self {
        case .yawn:
            return [(0.28,0),(0.43,3),(0.67,4),(0.91,8),(1.17,14),(1.33,15),
                    (1.46,15),(1.62,13),(1.95,6),(2.21,3),(2.45,3),(2.60,0)]
        case .scratch:
            return [(0.28,0),(0.43,3),(0.68,11),(0.80,17),(0.91,12),
                    (1.01,18),(1.14,11),(1.26,17),(1.38,12),(1.48,18),
                    (1.64,11),(1.86,10),(1.99,17),(2.13,10),(2.40,2),(2.57,0)]
        case .sleeping, .curled:
            return [(6.2,0),(6.32,5),(6.46,1),(6.57,3),(6.78,0),
                    (19.4,0),(19.54,4),(19.76,0)]
        }
    }

    func frame(_ elapsed: Double) -> Int {
        let t = elapsed.truncatingRemainder(dividingBy:Double(Self.dreamPeriod))
        let points = keys
        guard let i = points.firstIndex(where:{ t < $0.0 }), i > 0 else { return base }
        let (start,a) = points[i-1], (end,b) = points[i]
        let step = Int((a+(b-a)*(t-start)/(end-start)).rounded())
        if step == 0 { return base }
        return Self.firstIndex + Self.drawings.firstIndex { $0.move == self && $0.step == step }!
    }

    func usesSmile(at step: Int) -> Bool { self == .yawn && step >= 3 }

    func headPose(_ step: Int) -> (angle: Double, lift: Int) {
        if self == .yawn {
            let open = max(0,step-3)
            return (Double(open)*0.014-Double(min(3,step))*0.012,open-min(3,step))
        }
        let lean = min(step,10)
        return (Double(lean)*0.013-Double(max(0,step-14))*0.012,-lean/2)
    }

    // Sample the seated sprite in jaw coordinates. The lip drops while the
    // tongue curls back, leaving the tip visible even at the widest opening.
    private func drawYawn(_ face: UnsafeMutableBufferPointer<UInt32>, source: [UInt32], open: Int) {
        guard open > 0 else { return }
        let t = min(1,Double(open)/10)
        let pull = 0.56 * t * t * (3 - 2*t)
        let width = pow(1 - pull,0.60), height = pow(1 - pull,0.85)
        let dark = 0x210e2b, mouth = 0x39112d
        func ink(_ color: Int) -> UInt32 { UInt32(color << 8 | 255).bigEndian }

        func lowerJaw(x: Int, y: Int, drop: Int) -> UInt32 {
            guard (83...128).contains(x), (206...234).contains(y) else { return source[y*320+x] }
            if y < 210 { return drop >= 7 ? ink(mouth) : source[y*320+x] }
            let lip = 234 - max(0,(x-108)*2/3) - max(0,(93-x)*3/4)
            let col = 104 + Int(((Double(x-104)-6*pull)/width).rounded())
            let row = 222 + Int(((Double(y-222)-pull)/height).rounded())
            if y <= lip, (83...128).contains(col), (210...234).contains(row) {
                // Keep the tongue's red pixels and shade the part under the muzzle.
                let rgba = UInt32(bigEndian:source[row*320+col])
                if rgba >> 24 > 109 && (rgba >> 16) & 255 < 108 {
                    let shade = UInt32((row < 215 ? 54 : 20) * pull)
                    return (rgba - (shade << 24)).bigEndian
                }
            }
            if y >= lip-3 || x <= 85 { return ink(dark) }
            return ink(y >= lip-10 && x > 90 && x < 122 ? 0x551633 : mouth)
        }

        for x in 77..<156 {
            let side = min(1.0,Double(x-77)/12,Double(156-x)/40)
            let curve = side * side * (3 - 2 * side)
            let drop = Int((Double(open) * 1.5 * curve).rounded())
            if drop == 0 { continue }
            let seam = (98..<114).contains(x) ? 206 : 210
            let tuck = max(0,min(x-80,open*(126-x)/72))
            for y in seam..<(seam+drop) {
                face[y*320+x] = ink(y-seam < 6 || side < 0.4 ? dark : mouth)
            }
            for y in seam..<240 {
                face[(y+drop)*320+x] = lowerJaw(x:x-tuck,y:y,drop:drop)
            }
        }
    }

    // Pixels use RGBA byte order, top to bottom, in the same 320 × 352 space
    // as the sprite sheet cutouts. Never resample a previous animation frame.
    func draw(step: Int, in pixels: UnsafeMutableBufferPointer<UInt32>) {
        precondition(pixels.count == 320*352)
        let source = Array(pixels)
        if self == .sleeping || self == .curled {
            // The toes stretch below the chin and pull back under it. Leave
            // the rest of the sleeping silhouette and the tongue stationary.
            let toe = self == .curled ? 143 : 112
            for y in 310..<346 {
                let amount = Double(step) * min(1,Double(y-310)/14)
                for x in (toe-35)...(toe+32) {
                    let weight = max(0,1-Double((x-toe)*(x-toe))/1024)
                    let sx = x + Int((amount*weight*1.5).rounded())
                    let sy = y - Int((amount*weight).rounded())
                    pixels[y*320+x] = source[sy*320+sx]
                }
            }
            return
        }

        let yawning = self == .yawn
        let open = yawning ? max(0,step-3) : 0
        let contact = yawning ? 0 : max(0,step-14)
        let dark = 0x210e2b, plum = 0x461435, rose = 0xc95e73
        let peach = 0xffb77d, gold = 0xffd392, blush = 0xe6857d
        func paint(_ target: UnsafeMutableBufferPointer<UInt32>, _ x: Int, _ y: Int,
                   _ w: Int, _ h: Int, _ color: Int) {
            let ink = UInt32(color << 8 | 255).bigEndian
            for row in y..<(y+h) {
                let offset = row*320+x
                for col in 0..<w { target[offset+col] = ink }
            }
        }

        // Build a separate head layer. The collar and chest continue behind
        // the moving chin, while both front feet stay planted.
        var head = source
        func cheekEdge(_ y: Int) -> Int { y < 196 ? 225 : 202-max(0,y-211) }
        for y in 110..<270 {
            let right = cheekEdge(y)
            for x in 46..<right {
                let i = y*320+x
                if y >= 240 { head[i] = 0 }
                if y >= 247 || (yawning && y >= 208 && x >= 180) { continue }
                if y < 210 || x < 95 { pixels[i] = 0 }
                else {
                    let edge = 95+(y-210)/6
                    let ink = x < edge ? dark : x < edge+7 ? plum : x+y < 360 ? rose : blush
                    pixels[i] = UInt32(ink << 8 | 255).bigEndian
                }
            }
        }
        head.withUnsafeMutableBufferPointer { face in
            func box(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ color:Int) {
                paint(face,x,y,w,h,color)
            }
            if usesSmile(at:step) {
                drawYawn(face,source:source,open:open)
                if open >= 3 {
                    box(168,187,12,6,0xf47276)
                    box(172,185,12,6,0xff8b80)
                    box(70,188,9,5,0xbd566a)
                }
                return
            }
            let lids = min(3,yawning ? step : (step+1)/2)
            for (x,y,w) in [(69,157,27),(134,159,33)] {
                if lids < 3 {
                    box(x-1,y-1,w+2,6*lids,dark)
                    box(x-1,y+31-5*lids,w+2,5*lids,dark)
                } else {
                    let light = x < 100 ? 0xd5746d : blush
                    box(x-1,y-1,w+2,32,light)
                    box(x+3,y-7,w-5,10,light)
                    box(x+7,y-8,w-12,5,peach)
                    box(x-1,y+21,w+2,10,0x63213f)
                    box(x-2,y+10,6,9,dark)
                    box(x+w-4,y+10,6,9,dark)
                    box(x+1,y+15,w-2,7,dark)
                    box(x+6,y+19,w-12,6,dark)
                }
            }
        }
        // Pivot about the neck. At the end of each scratch the ear springs
        // up a few pixels before the paw moves away.
        let (angle,lift) = headPose(step)
        let c = cos(angle), s = sin(angle)
        for y in 72..<275 {
            for x in 34..<249 {
                let dx = Double(x-150), dy = Double(y-220+lift)
                let u = 150+Int((dx*c+dy*s).rounded())
                var v = 220+Int((dy*c-dx*s).rounded())
                if u > 182 && v < 180 { v += contact*min(30,u-182)/17 }
                let right = cheekEdge(v)
                guard (110..<(245+open*2)).contains(v), u >= 46, u < right else { continue }
                let color = head[v*320+u]
                if UInt32(bigEndian:color) & 255 > 90 { pixels[y*320+x] = color }
            }
        }

        if yawning { return }
        // The near hind paw folds at the hock, then reaches behind the ear.
        let reach = min(11,step)
        let stroke = max(0,step-11)
        let foot = (x:192+reach*2-stroke, y:327-reach*10-stroke*6)
        let hock = (x:231+reach-stroke, y:308-reach*5-stroke*4)
        let knee = (x:208-reach, y:294-reach*3-stroke*2)

        // The resting toes are tucked into the shadow under the haunch.
        paint(pixels,184,320,33,13,plum)
        paint(pixels,184,333,33,5,dark)
        paint(pixels,201,317,19,12,rose)
        paint(pixels,207,323,17,10,blush)

        // Shade the thigh and the lower leg on a four-pixel grid. Overlap
        // the tapered sections at the joints instead of stretching the sprite.
        func joint(_ a:(x:Int,y:Int), _ b:(x:Int,y:Int), _ r:Int, _ end:Int, _ thigh:Bool) {
            let dx = Double(b.x-a.x), dy = Double(b.y-a.y)
            for y in stride(from:min(a.y,b.y)-r-7,through:min(335,max(a.y,b.y)+r+7),by:4) {
                for x in stride(from:min(a.x,b.x)-r-7,through:max(a.x,b.x)+r+7,by:4) {
                    let u = Double(x-a.x), v = Double(y-a.y)
                    let t = max(0,min(1,(u*dx+v*dy)/(dx*dx+dy*dy)))
                    let radius = Double(r)+t*Double(end-r)
                    let offsetX = u-dx*t, offsetY = v-dy*t
                    let rim = hypot(offsetX,offsetY)-radius
                    if rim > 4 { continue }
                    let light = (offsetX+offsetY*0.72)/radius
                    let ink: Int
                    if rim > 0 { ink = thigh || (t < 0.23 && offsetX < 0) ? rose : dark }
                    else if light > 0.72 { ink = rose }
                    else if light > 0.23 { ink = blush }
                    else if light < -0.74 { ink = gold }
                    else { ink = peach }
                    paint(pixels,x-2,y-2,4,4,ink)
                }
            }
        }
        joint((223,300),knee,24,21,true)
        joint(knee,hock,19,14,true)
        joint(hock,foot,13,16,false)
        for x in [foot.x-6,foot.x+2] { paint(pixels,x,foot.y-15,4,7,rose) }
    }
}
