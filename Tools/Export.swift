import Foundation
import CoreGraphics
import ImageIO

private func frame(_ pose: Pose, _ t: Double) -> CGImage {
    let ctx = canvas(240,264)
    Pug.draw(pose.frame(t),in:ctx,size:CGSize(width:240,height:264),facing:-1,lift:pose.lift(t),decoration:Decoration(pose,t))
    return binaryAlpha(ctx)
}

func binaryAlpha(_ ctx: CGContext) -> CGImage {
    let p = ctx.data!.assumingMemoryBound(to:UInt8.self)
    for i in stride(from:0,to:240*264*4,by:4) {
        let alpha = Int(p[i+3])
        if alpha < 128 {
            p[i]=0; p[i+1]=0; p[i+2]=0; p[i+3]=0
        } else if alpha < 255 {
            for j in 0...2 { p[i+j] = UInt8(min(255,(Int(p[i+j])*255)/alpha)) }
            p[i+3] = 255
        }
    }
    return ctx.makeImage()!
}

// Set restore-to-background for each independent transparent frame.
func disposal(_ file: URL) {
    var bytes = [UInt8](try! Data(contentsOf:file))
    func table(_ byte: UInt8) -> Int {
        byte & 128 == 0 ? 0 : 3 << (Int(byte & 7)+1)
    }
    var p = 13 + table(bytes[10])
    while p < bytes.count && bytes[p] != 0x3b {
        if bytes[p] == 0x21 {
            if bytes[p+1] == 0xf9 { bytes[p+3] = (bytes[p+3] & 0xe3) | 8 }
            p += 2
        } else {
            precondition(bytes[p] == 0x2c)
            p += 11 + table(bytes[p+9])
        }
        while bytes[p] != 0 { p += 1 + Int(bytes[p]) }
        p += 1
    }
    try! Data(bytes).write(to:file)
}

func gif(_ file: URL, _ segments: [(Pose,Double)]) {
    var frames = [(Pose,Double,Int)]()
    for (pose,seconds) in segments {
        for k in 0..<Int((seconds*24).rounded()) {
            let t = Double(k)/24
            if let (prev,time,_) = frames.last, prev.frame(time) == pose.frame(t), prev.lift(time) == pose.lift(t), Decoration(prev,time) == Decoration(pose,t) {
                frames[frames.count-1].2 += 1
            } else { frames.append((pose,t,1)) }
        }
    }
    let dest = CGImageDestinationCreateWithURL(file as CFURL,"com.compuserve.gif" as CFString,frames.count,nil)!
    CGImageDestinationSetProperties(dest,[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFLoopCount:0]] as CFDictionary)
    for (pose,t,count) in frames {
        CGImageDestinationAddImage(dest,frame(pose,t),[kCGImagePropertyGIFDictionary:[kCGImagePropertyGIFDelayTime:Double(count)/24]] as CFDictionary)
    }
    precondition(CGImageDestinationFinalize(dest))
    disposal(file)
    let src = CGImageSourceCreateWithURL(file as CFURL,nil)!
    precondition(CGImageSourceGetCount(src) == frames.count)
    for i in frames.indices {
        precondition(CGImageSourceCreateImageAtIndex(src,i,nil) != nil)
    }
}

func export(_ dir: String) {
    let root = URL(fileURLWithPath:dir)
    let png = root.appendingPathComponent("PNG")
    let anim = root.appendingPathComponent("GIF")
    try! FileManager.default.createDirectory(at:png,withIntermediateDirectories:true)
    try! FileManager.default.createDirectory(at:anim,withIntermediateDirectories:true)
    let names = ["散步1","散步2","散步3","散步4","眯眼笑","坐下","歪头","抬爪","伸懒腰","趴下","趴睡","蜷睡","蓄力","起跳","腾空","被抱起","站姿"]
    let proof = canvas(960,900)
    proof.interpolationQuality = .high
    proof.setFillColor(red:0.95,green:0.93,blue:0.88,alpha:1)
    proof.fill(CGRect(x:0,y:0,width:960,height:900))
    for (n,image) in Pug.frames.enumerated() {
        writePNG(image,png.appendingPathComponent(String(format:"%02d-",n+1)+names[n]+".png").path)
        let j = (n+1)%17
        proof.draw(image,in:CGRect(x:192*(j%5),y:900-(j/5+1)*225,width:192,height:211))
    }
    writePNG(proof.makeImage()!,dir+"/proof.png")
    let clips: [(String,[(Pose,Double)])] = [
        ("散步",[(.walk,1)]), ("眯眼笑",[(.stand,0.8),(.smile,1.5)]),
        ("歪头",[(.sit,0.6),(.tilt,3)]),("招手",[(.sit,0.5),(.wave,2.5)]),
        ("伸懒腰",[(.stand,0.75),(.stretch,2.6)]),("跳跃",[(.stand,0.7),(.jump,1.25)]),
        ("打哈欠",[(.sit,0.5),(.yawn,2.9),(.sit,0.5)]),
        ("挠耳朵",[(.sit,0.5),(.scratch,2.9),(.sit,0.5)]),
        ("午睡",[(.stand,0.8),(.yawn,2.9),(.curl,7.5),(.lie,0.75),(.stretch,2.6)]),
        ("被抱起",[(.stand,1),(.held,1.2),(.stand,0.4)])]
    let care: [(Pose,Double)] = [(.pat,1.8),(.snack,2.6),(.fetch,2.5),(.trick,2.1),(.curl,3.3)]
    for (pose,length) in care.prefix(4) { gif(anim.appendingPathComponent(pose.title+".gif"),[(pose,length)]) }
    gif(root.appendingPathComponent("Care.gif"),care)
    gif(root.appendingPathComponent("Fidgets.gif"),[(.scratch,Pose.scratch.length),(.yawn,Pose.yawn.length),(.curl,7.5)])
    for (name,seq) in clips { gif(anim.appendingPathComponent(name+".gif"),seq) }
    gif(root.appendingPathComponent("Tuanzi.gif"),[(.stand,0.85),(.walk,1.5),(.stand,0.45),(.jump,1.25),(.smile,1.4),(.tilt,2.9),(.wave,2.5),(.stand,0.5),(.stretch,2.6),(.curl,3.9),(.lie,0.8)])
    try! exportGreeting(root)
    var p = Pet()
    p.roaming = false
    for _ in 0..<4000 { precondition(p.tick(0.05) == 0) }
    p.play(.sleep,hold:true)
    _ = p.tick(90)
    precondition(p.asleep)
    p.play(.walk)
    let dx = p.tick(0.05)
    p.reverse()
    precondition(dx != 0 && p.tick(0.05) == -dx)
    p.automatic = false
    p.play(.jump)
    _ = p.tick(0.5)
    precondition(p.lift == 72)
    _ = p.tick(1)
    precondition(p.pose == .stand)
}
