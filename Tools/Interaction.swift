import Foundation
import ImageIO
import CoreGraphics

private func checkBehaviour() {
    // Lower jaw moves first. The head then holds still through a full pant.
    var greeting = Greeting()
    var firstJaw = 1000, firstTongue = 1000
    var heights = Set<Int>(), jaws = Set<Int>(), tips = Set<Int>()
    var peakJaw = -1, peakTip = -1
    for i in 0..<120 {
        greeting.advance(1.0/30,inside:true)
        let key = greeting.key
        if key.jaw > 0 { firstJaw = min(firstJaw,i) }
        if key.tongue > 0 { firstTongue = min(firstTongue,i) }
        if i > 24 {
            heights.insert(key.attention)
            jaws.insert(key.jaw)
            tips.insert(key.tongue)
            if key.jaw == 6 && peakJaw < 0 { peakJaw = i }
            if key.tongue == 8 && peakTip < 0 { peakTip = i }
        }
    }
    precondition(firstJaw < firstTongue && peakJaw > 0 && peakTip > peakJaw)
    precondition(heights.count == 1 && jaws.count >= 3 && tips.count >= 3)
    for i in 1...15 {
        greeting.advance(1.0/30,inside:false)
        if i == 15 { precondition(greeting.key == PugMotion(attention:0,chest:greeting.key.chest,jaw:0,tongue:0,wag:0,lids:greeting.key.lids)) }
    }
    var pet = Pet()
    var wagAt = [Int]()
    for n in 1...345 {
        _ = pet.tick(0.05)
        if pet.greeting.key.wag != 0 { wagAt.append(n/20) }
    }
    precondition(Set(wagAt) == [5,10,15])
    pet.automatic = true
    pet.companion.enabled = []
    pet.play(.walk)
    precondition(pet.tick(0.05,hovering:true) == 0)
    var tongues = Set<Int>(), wags = Set<Int>()
    for _ in 0..<240 {
        _ = pet.tick(0.05,hovering:true)
        precondition(pet.pose == .stand)
        tongues.insert(pet.greeting.key.tongue)
        wags.insert(pet.greeting.key.wag)
    }
    precondition(tongues.count >= 4 && wags.contains(6) && wags.contains(-6))
    for _ in 0..<12 { _ = pet.tick(0.05) }
    precondition(pet.greeting.key.tongue == 0)
    for _ in 0..<96 {
        _ = pet.tick(0.05)
        precondition(pet.greeting.key.wag == 0)
    }
    for _ in 0..<6 { _ = pet.tick(0.05) }
    precondition(pet.greeting.key.wag != 0)
    pet.request(.jump)
    _ = pet.tick(0.35,hovering:true)
    precondition(pet.pose == .jump)
    pet.request(.sleep,hold:true)
    _ = pet.tick(10,hovering:true)
    precondition(pet.asleep)
    for side in [-1,1] {
        let mask = Silhouette(index:16,facing:side,lift:0,motion:Greeting().key)
        precondition(mask.contains(x:0.5,y:0.30))
        precondition(mask.contains(x:side < 0 ? 0.28 : 0.72,y:0.55))
        precondition(!mask.contains(x:0.5,y:0.95))
        precondition(!mask.contains(x:0.02,y:0.02))
    }
    var pointer = HoverPointer()
    precondition(pointer.observe(.zero,hit:true,dt:0.05))
    precondition(pointer.observe(.zero,hit:false,dt:0.25))
    precondition(!pointer.observe(CGPoint(x:200,y:0),hit:false,dt:0.1))
}

private func render(_ key: PugMotion) -> CGContext {
    let c = canvas(240,264)
    Pug.draw(16,in:c,size:CGSize(width:240,height:264),facing:-1,lift:0,motion:key)
    return c
}

func exportGreeting(_ root: URL) throws {
    checkBehaviour()
    try exportTravel(root)
    var pet = Pet()
    let target = root.appendingPathComponent("GIF/悬停与待机.gif")
    // Render the actual desktop timeline. Include the pointer only for the demonstration.
    var timeline = [(PugMotion,Bool,Int)]()
    for i in 0..<240 {
        let hover = (16..<86).contains(i)
        _ = pet.tick(1.0/20,hovering:hover)
        let key = pet.greeting.key
        if let (k,h,_) = timeline.last, k == key && h == hover {
            timeline[timeline.count-1].2 += 1
        } else { timeline.append((key,hover,1)) }
    }
    let writer = CGImageDestinationCreateWithURL(target as CFURL,"com.compuserve.gif" as CFString,timeline.count,nil)!
    CGImageDestinationSetProperties(writer,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
    for (key,hover,ticks) in timeline {
        let c = render(key)
        if hover {
            let points = [CGPoint(x:0,y:0),CGPoint(x:0,y:-23),CGPoint(x:6,y:-17),
                          CGPoint(x:11,y:-27),CGPoint(x:15,y:-25),CGPoint(x:10,y:-15),CGPoint(x:19,y:-15)]
            c.saveGState()
            c.translateBy(x:150,y:87)
            c.setShouldAntialias(true)
            c.setLineWidth(2)
            c.setLineJoin(.round)
            c.setFillColor(gray:0.09,alpha:1)
            c.setStrokeColor(gray:1,alpha:1)
            c.addLines(between:points)
            c.closePath()
            c.drawPath(using:.fillStroke)
            c.restoreGState()
        }
        CGImageDestinationAddImage(writer,binaryAlpha(c),[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:Double(ticks)/20]] as CFDictionary)
    }
    precondition(CGImageDestinationFinalize(writer))
    disposal(target)

    // Branch from the actual pant frame on pointer exit. Most of each image
    // stays identical, so the offline preview only stores distinct 24px tiles.
    try testCare(root)
    var ids: [PugMotion:Int] = [:]
    var tileIDs: [Data:Int] = [:]
    var frames = [[Int]]()
    func id(_ key: PugMotion) -> Int {
        if let old = ids[key] { return old }
        let new = add(render(key))
        ids[key] = new
        return new
    }
    func add(_ c:CGContext) -> Int {
        let pixels = c.data!.assumingMemoryBound(to:UInt8.self)
        var indices = [Int]()
        for row in 0..<11 {
            for col in 0..<10 {
                var tile = Data(capacity:24*24*4)
                for i in 0..<24 {
                    tile.append(pixels + (row*24+i)*c.bytesPerRow + col*96,count:96)
                }
                if let index = tileIDs[tile] {
                    indices.append(index)
                } else {
                    indices.append(tileIDs.count)
                    tileIDs[tile] = tileIDs.count
                }
            }
        }
        let index = frames.count
        frames.append(indices)
        return index
    }
    var g = Greeting()
    let calm = (0..<300).map { _ -> Int in g.advance(1.0/30,inside:false); return id(g.key) }
    var hover = Greeting()
    var happy = [Int](), fade = [[Int]]()
    for _ in 0..<180 {
        hover.advance(1.0/30,inside:true)
        happy.append(id(hover.key))
        var release = hover
        var seq = [Int]()
        while release.energy > 0 {
            release.advance(1.0/30,inside:false)
            seq.append(id(release.key))
        }
        fade.append(seq)
    }
    var clips = [String:[Int]]()
    let previewPoses: [(String,Pose)] = [
        ("pet",.pat),("feed",.snack),("ball",.fetch),("rest",.curl),("highFive",.trick),
        ("wake",.stretch),("tilt",.tilt),("jump",.jump),("lie",.lie),("wave",.wave),
        ("sit",.sit),("yawn",.yawn),("scratch",.scratch)
    ]
    for (name,pose) in previewPoses {
        // Keep the two-second settling sequence out of the dream loop.
        let count = pose == .curl ? 20*(2+Fidget.dreamPeriod) : Int(20*pose.length)
        var sequence = [Int]()
        var seen = [String:Int]()
        for i in 0..<count {
            let t = Double(i)/20
            let decoration = Decoration(pose,t)
            let key = "\(pose.frame(t))/\(pose.lift(t))/\(decoration?.frame ?? -1)"
            if let old = seen[key] { sequence.append(old); continue }
            let ctx = canvas(240,264)
            Pug.draw(pose.frame(t),in:ctx,size:CGSize(width:240,height:264),facing:-1,lift:pose.lift(t),decoration:decoration)
            let new = add(ctx)
            seen[key]=new
            sequence.append(new)
        }
        clips[name]=sequence
    }
    let clipData = try JSONSerialization.data(withJSONObject:clips,options:[.sortedKeys])
    let sprite = canvas(24*32,24*((tileIDs.count+31)/32))
    for (tile,slot) in tileIDs {
        tile.withUnsafeBytes { src in
            for y in 0..<24 {
                let offset = ((slot/32)*24+y)*sprite.bytesPerRow + (slot%32)*96
                sprite.data!.advanced(by:offset).copyMemory(from:src.baseAddress!.advanced(by:96*y),byteCount:96)
            }
        }
    }
    let sheet = root.appendingPathComponent("atlas.png")
    writePNG(sprite.makeImage()!,sheet.path)
    let html = try String(contentsOfFile:"Tools/Preview.html",encoding:.utf8)
        .replacingOccurrences(of:"__CLIPS__",with:String(decoding:clipData,as:UTF8.self))
        .replacingOccurrences(of:"__PNG__",with:try Data(contentsOf:sheet).base64EncodedString())
        .replacingOccurrences(of:"__CALM__",with:String(describing:calm))
        .replacingOccurrences(of:"__HAPPY__",with:String(describing:happy))
        .replacingOccurrences(of:"__FADE__",with:String(describing:fade))
        .replacingOccurrences(of:"__FRAMES__",with:String(describing:frames))
    try html.write(to:root.appendingPathComponent("Preview.html"),atomically:true,encoding:.utf8)
}
