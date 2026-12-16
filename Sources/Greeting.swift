import Foundation

/// An attention gesture, a pant and a tail wag have independent clocks.
struct Greeting {
    private(set) var inside = false
    private(set) var energy = 0.0
    private(set) var quiet = 0.0
    private var time = 0.0
    private var excitedTime = 0.0

    mutating func advance(_ dt: Double, inside newValue: Bool) {
        time += dt
        if newValue && !inside && energy == 0 { excitedTime = 0 }
        inside = newValue
        if inside || energy > 0 {
            quiet = 0
            excitedTime += dt
            energy = min(1,max(0,energy + (inside ? dt/0.40 : -dt/0.50)))
            if energy < 1e-6 { energy = 0 }
        } else {
            quiet += dt
        }
    }

    private func ease(_ begin:Double, _ end:Double, _ value:Double) -> Double {
        let x = min(1,max(0,(value-begin)/(end-begin)))
        return x*x*(3-2*x)
    }

    var key: PugMotion {
        let cycle = 2 * Double.pi
        let breath = 0.5 - 0.5 * cos(time * cycle / 2.9)
        let rest = quiet.truncatingRemainder(dividingBy:5)
        var tail = 0.0
        if energy > 0 {
            tail = ease(0,0.74,energy) * sin(excitedTime * cycle * 2.5)
        } else if quiet >= 5 && rest < 1 {
            tail = 0.82 * sin(rest*cycle*2) * min(1,(1-rest)*5)
        }
        // A single look up, then a stable head. The jaw leads the soft tongue tip.
        let look = ease(0,0.7,energy)
        let perk = ease(0,0.25,excitedTime) * (1-ease(0.25,0.68,excitedTime))
        let open = ease(0.05,0.72,energy)
        let reach = ease(0.30,0.98,energy)
        let phase = cycle * 1.5 * (excitedTime - 0.02) + 0.18*sin(cycle*excitedTime/2)
        let jaw = 0.5 - 0.5*cos(phase)
        let tip = 0.5 - 0.5*cos(phase-0.78)
        let blinkTime = time.truncatingRemainder(dividingBy:3.7)
        let blink = ease(2.61,2.68,blinkTime) * (1-ease(2.74,2.84,blinkTime))
        let grin = ease(0.42,0.52,excitedTime) * (1-ease(0.62,0.73,excitedTime)) * look
        return PugMotion(
            attention:Int((look*(4+2*perk)).rounded()),
            chest:Int((breath*3 + open*jaw*1.5).rounded()),
            jaw:Int((open*(3+3*jaw)).rounded()),
            tongue:Int((reach*(5+3*tip)).rounded()),
            wag:Int((tail*6).rounded()),
            lids:Int((3*max(blink,grin)).rounded()))
    }
}

struct PugMotion: Hashable {
    let attention: Int
    let chest: Int
    let jaw: Int
    let tongue: Int
    let wag: Int
    let lids: Int
}

#if canImport(CoreGraphics)
import CoreGraphics

extension Pug {
    static func drawStanding(_ motion: PugMotion, in c: CGContext) {
        c.saveGState()
        c.translateBy(x:0,y:CGFloat(height))
        c.scaleBy(x:1,y:-1)
        c.setShouldAntialias(false)
        let source = frames[16]
        func original() {
            c.saveGState()
            c.translateBy(x:0,y:CGFloat(height))
            c.scaleBy(x:1,y:-1)
            c.draw(source,in:CGRect(x:0,y:0,width:width,height:height))
            c.restoreGState()
        }
        func box(_ x: Int,_ y: Int,_ w: Int,_ h: Int,_ ink: Int) {
            c.setFillColor(red:CGFloat(ink>>16)/255,green:CGFloat((ink>>8)&255)/255,blue:CGFloat(ink&255)/255,alpha:1)
            c.fill(CGRect(x:x,y:y,width:w,height:h))
        }
        let dark = 0x190321, shade = 0x471632, peach = 0xffb678, gold = 0xffdc94
        // A continuous chest behind the moving jaw. Keep the legs and back fixed.
        c.saveGState()
        c.clip(to:[CGRect(x:0,y:249,width:320,height:103),
                   CGRect(x:161,y:215,width:159,height:34),
                   CGRect(x:180,y:192,width:72,height:23)])
        original()
        c.restoreGState()
        box(148,203,38,27,peach)
        box(171,204,18,17,gold)
        box(246,205,23,19,peach)
        box(249,204,15,8,gold)
        box(265,213,7,11,shade)
        let chest = motion.chest
        box(78-chest,218,85+chest,34,0xde7178)
        box(78-chest,219,6,41,0x40143d)
        box(84-chest,249,13+chest,12,0xc2516c)
        box(78-chest,258,11+chest,4,0x40143d)
        box(97,257+chest,35,6,0xba4766)
        box(132,252+chest,10,7,0xba4766)
        box(142,246+chest,12,9,0xbe4d6a)
        box(154,236+chest,10,11,0xc6596e)
        box(158,228+chest,8,9,0xdb6b74)
        box(158,247+chest,9,7,peach)
        // Sample a hooked tail centreline from base to tip, then light its left edge.
        let angle = 0.24 + Double(motion.wag)*0.149
        let centers: [(Double,Double)] = [(0,0),(2,-4),(5,-9),(7,-15),(8,-21),(8,-26),(6,-31),(3,-35),(-1,-38),(-6,-40),(-11,-41),(-17,-40),(-22,-38)]
        var cells = [Int: (step: Int, d: Double)]()
        for (i,p) in centers.enumerated() {
            let x = (p.0*cos(angle)-p.1*sin(angle))/5
            let y = (p.0*sin(angle)+p.1*cos(angle))/5
            let r = (i == 12 ? 1.25 : (i > 9 ? 1.8 : 2.32))
            for j in Int(y.rounded())-3...Int(y.rounded())+3 {
                for k in Int(x.rounded())-3...Int(x.rounded())+3 {
                    let d = hypot(Double(k)-x,Double(j)-y)
                    let key = (j+20)*64+k+24
                    if d <= r && d < (cells[key]?.d ?? 50) { cells[key]=(i,d) }
                }
            }
        }
        for (key,value) in cells {
            let x = (key%64-24)*5+255, y = (key/64-20)*5+202
            let edge = cells[key+1] == nil || cells[key+64] == nil
            let top = cells[key-1] == nil || cells[key-64] == nil
            let color: Int
            if edge && !top { color = value.step < 7 ? 0xb74b67 : 0xf68e69 }
            else if top || value.step > 7 || value.d < 0.96 { color = gold }
            else { color = peach }
            box(x,y,5,5,color)
        }
        // Pivot once where the skull meets the neck. Both eyes and the muzzle
        // share the same transform, independent of the panting cycle.
        c.saveGState()
        c.translateBy(x:159,y:210)
        c.rotate(by:CGFloat(motion.attention)*0.007)
        c.translateBy(x:-159,y:-210)
        c.saveGState()
        c.clip(to:[CGRect(x:25,y:103,width:182,height:85),
                   CGRect(x:25,y:188,width:156,height:26),
                   CGRect(x:154,y:214,width:27,height:11),
                   CGRect(x:154,y:225,width:18,height:8)])
        original()
        c.restoreGState()
        if motion.lids > 0 {
            let n = motion.lids
            for (x,w) in [(46,28),(115,36)] {
                if n < 3 {
                    box(x,160,w,6*n,dark)
                    box(x,190-5*n,w,5*n,dark)
                    box(x+5,159,w-10,4*n,0x511b34)
                } else {
                    let light = x < 60 ? 0xb8595a : 0xde7670
                    // Lift the cheeks into a dark little smiling arch.
                    box(x-2,158,w+4,30,dark)
                    box(x+1,158,w-2,6,light)
                    box(x-1,163,6,6,light)
                    box(x+w-5,163,6,6,light)
                    box(x+7,163,w-14,6,dark)
                    box(x+3,182,w-6,7,light)
                    box(x+7,177,w-14,7,light)
                    box(x+10,174,w-20,6,light)
                }
            }
        }
        // Each span ends on the lip. Displacement diminishes towards the jaw joint.
        let contour = [
            (54,220,0),(60,226,5),(66,230,10),(72,234,12),
            (84,234,12),(96,234,12),(108,234,12),(118,232,11),(128,229,9),
            (136,225,7),(142,222,5),(148,218,3),(154,214,0)
        ]
        for k in 0..<(contour.count-1) {
            let (x,rest,travel) = contour[k]
            let w = contour[k+1].0-x
            let y = rest + (travel*motion.jaw+3)/6
            box(x,214,w,y-214,dark)
            if (3...8).contains(k) { box(x,y,w,4,0x461337) }
            if (4...10).contains(k) {
                box(x,max(214,y-10),w,5,k < 7 ? 0x531933 : 0x66213c)
            }
        }

        // First show just the tongue inside the lip. Once it reaches the lip, the
        // base stays broad and the free tip curves diagonally over the far jowl.
        let t = motion.tongue
        let floor = 234+2*motion.jaw
        if t > 0 && t <= 3 {
            let x = 82-4*t, y = floor-8-4*t
            box(x-3,y+4,24+5*t,4*t,0x802039)
            box(x,y,18+5*t,4*t,0xa42139)
            box(x+1,y+4,14+5*t,4*t,0xd5303d)
            if t >= 2 { box(x+3,y+6,10+4*t,4*t-4,0xf44847) }
            if t == 3 { box(x+12,y+1,4,6,0xad1d37) }
        } else if t >= 4 {
            // Mouth space is anchored to the upper muzzle. At the lip only the tip
            // flexes, with less travel at the root. The lower edge folds underneath.
            let top = 217 + motion.jaw/2 + (t == 4 ? 3 : 0)
            let tip = floor - 3 + 3*(t-4)
            let shape = [
                (75,106,0),(69,109,0),(65,108,0),(61,105,1),(58,101,1),
                (56,97,2),(55,94,2),(56,91,2),(60,88,2),(65,82,2)
            ]
            for (j,span) in shape.enumerated() {
                let y = top+(tip-top)*j/10
                let h = top+(tip-top)*(j+1)/10-y
                let bend = (8-t)*span.2
                let left = span.0+bend, right = span.1+bend
                // The warm edge is concealed at the tongue root.
                let edge = j < 3 ? 0x801432 : 0x52112b
                box(left-3,y,right-left+6,h+3,edge)
                let ink = j == 0 ? 0xb92436 : (j < 3 ? 0xed3938 : (j < 8 ? 0xfc4744 : 0xff635b))
                box(left,y,right-left,h,ink)
                if j > 1 && j < 7 {
                    box(right-5,y,5,h,0xe0333d)
                }
                if j < 4 {
                    box((left+right)/2-4,y,5,h,j < 2 ? 0x891937 : 0xc92738)
                }
                if j == 5 || j == 6 {
                    box(left+5,y,5,h,0xff7563)
                }
            }
        }
        c.restoreGState()
        c.restoreGState()
    }
}

/// Alpha mask of the current rendered frame, with the same orientation as NSView.
struct Silhouette {
    private let bitmap: CGContext
    private let w = 160, h = 176
    init(index: Int, facing: Int, lift: Int, motion: PugMotion?, outfit: Outfit = Outfit()) {
        bitmap = CGContext(data:nil,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
            space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        Pug.draw(index,in:bitmap,size:CGSize(width:w,height:h),facing:facing,lift:lift,motion:motion,outfit:outfit)
    }
    func contains(x: CGFloat,y: CGFloat) -> Bool {
        guard x >= 0, x < 1, y >= 0, y < 1 else { return false }
        let row = h-1-Int(y*CGFloat(h)), col = Int(x*CGFloat(w))
        return bitmap.data!.assumingMemoryBound(to:UInt8.self)[(row*w+col)*4+3] > 90
    }
}

#endif

/// A stationary pointer stays attached while a breathing head or tail moves under it.
struct HoverPointer {
    private var last: CGPoint?
    private var grace = 0.0
    mutating func observe(_ p: CGPoint, hit: Bool, dt: Double) -> Bool {
        if hit { last = p; grace = 0.09; return true }
        if let q = last, hypot(q.x-p.x,q.y-p.y) < 1.5 { return true }
        grace = max(0,grace-dt)
        if grace == 0 { last = nil }
        return grace > 0
    }
}
