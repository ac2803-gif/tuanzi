import Foundation
import ImageIO
import CoreGraphics

enum Pug {
    static let image: CGImage = {
        let url = Bundle.main.url(forResource:"Pug",withExtension:"png") ??
            URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Pug.png")
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let full = CGImageSourceCreateImageAtIndex(source,0,nil) else { fatalError("Missing Pug.png") }
        return full.cropping(to:CGRect(x:149,y:138,width:1000,height:860))!
    }()
}

extension Pug {
    static let width = 320, height = 352
    static let frames: [CGImage] = {
        let url = Bundle.main.url(forResource:"Actions",withExtension:"png") ??
            URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("Actions.png")
        guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
              let sheet = CGImageSourceCreateImageAtIndex(source,0,nil) else { fatalError("Missing Actions.png") }
        precondition(sheet.width == 1254 && sheet.height == 1254)
        let bounds = [
            (45,31,253,228),(361,32,232,224),(672,32,233,225),(985,32,235,224),
            (49,347,234,228),(363,347,218,228),(656,333,243,242),(992,337,220,238),
            (30,671,257,205),(345,683,256,187),(655,722,259,142),(975,711,249,157),
            (39,1027,244,184),(355,952,218,260),(643,956,283,213),(977,952,231,220)
        ]
        let walkingOffsets = [33,39,40,39]
        return (0...16).map { i in
            let c = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                              space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            if i == 16 {
                c.interpolationQuality = .high
                c.draw(image,in:CGRect(x:22,y:6,width:276,height:237))
            } else {
                let (x,y,w,h) = bounds[i]
                let sprite = sheet.cropping(to:CGRect(x:x-3,y:y-3,width:w+6,height:h+6))!
                let left = i < 4 ? walkingOffsets[i] : (width-w)/2
                c.draw(sprite,in:CGRect(x:left-3,y:9,width:w+6,height:h+6))
            }
            // Ignore barely visible alpha noise on the transparent window.
            let p = c.data!.assumingMemoryBound(to:UInt8.self)
            for n in stride(from:0,to:width*height*4,by:4) where p[n+3] < 90 {
                p[n] = 0; p[n+1] = 0; p[n+2] = 0; p[n+3] = 0
            }
            return c.makeImage()!
        }
    }()

    // A single animation only needs its own small set of joint positions.
    private static let cache: NSCache<NSNumber,CGImage> = {
        let cache = NSCache<NSNumber,CGImage>()
        cache.countLimit = 20
        return cache
    }()

    private static func sprite(_ index: Int) -> CGImage {
        if index < frames.count { return frames[index] }
        let key = NSNumber(value:index)
        if let cached = cache.object(forKey:key) { return cached }
        let (move,step) = Fidget.drawings[index-Fidget.firstIndex]
        let c = CGContext(data:nil,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                          space:CGColorSpaceCreateDeviceRGB(),bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        c.draw(frames[move.base],in:CGRect(x:0,y:0,width:width,height:height))
        if move.usesSmile(at:step) {
            // The smiling sprite's eyes are eight pixels left of the seated pair.
            c.setBlendMode(.copy)
            c.clip(to:CGRect(x:68,y:height-196,width:110,height:48))
            c.draw(frames[4],in:CGRect(x:8,y:0,width:width,height:height))
        }
        let pixels = c.data!.assumingMemoryBound(to:UInt32.self)
        move.draw(step:step,in:UnsafeMutableBufferPointer(start:pixels,count:width*height))
        let result = c.makeImage()!
        cache.setObject(result,forKey:key)
        return result
    }

    static func draw(_ index: Int, in context: CGContext, size: CGSize, facing: Int, lift: Int, motion: PugMotion? = nil, decoration: Decoration? = nil, outfit: Outfit = Outfit()) {
        context.saveGState()
        context.interpolationQuality = .high
        context.scaleBy(x:size.width/CGFloat(width),y:size.height/CGFloat(height))
        if facing > 0 { context.translateBy(x:CGFloat(width),y:0); context.scaleBy(x:-1,y:1) }
        if let motion = motion { drawStanding(motion,in:context) }
        else { context.draw(sprite(index),in:CGRect(x:0,y:lift,width:width,height:height)) }
        outfit.draw(on:context,index:index,motion:motion,lift:lift)
        decoration?.draw(in:context)
        context.restoreGState()
    }
}
