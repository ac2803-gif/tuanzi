import Foundation
import CoreGraphics
import ImageIO

func canvas(_ w: Int, _ h: Int) -> CGContext {
    let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.interpolationQuality = .none
    return context
}
func writePNG(_ image: CGImage, _ path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL,"public.png" as CFString,1,nil)!
    CGImageDestinationAddImage(dest,image,nil)
    precondition(CGImageDestinationFinalize(dest))
}
func icon(_ dir: String) {
    let face = Pug.image
    for n in [16,32,128,256,512] {
        for scale in [1,2] {
            let s = n*scale
            let c = canvas(s,s)
            let u = CGFloat(s)/1024
            c.scaleBy(x:u,y:u)
            c.setFillColor(red:0.32,green:0.72,blue:0.67,alpha:1)
            c.addPath(CGPath(roundedRect:CGRect(x:84,y:84,width:856,height:856),cornerWidth:195,cornerHeight:195,transform:nil))
            c.fillPath()
            c.interpolationQuality = .high
            c.draw(face,in:CGRect(x:140,y:192,width:744,height:640))
            writePNG(c.makeImage()!,dir+"/Tuanzi.iconset/icon_\(n)x\(n)"+(scale == 2 ? "@2x" : "")+".png")
        }
    }
    var data = Data()
    func u32(_ value: Int) -> Data {
        var n = UInt32(value).bigEndian
        return withUnsafeBytes(of:&n) { Data($0) }
    }
    for (type, name) in [("icp4","16x16"),("ic11","16x16@2x"),("icp5","32x32"),("ic12","32x32@2x"),("ic07","128x128"),("ic13","128x128@2x"),("ic08","256x256"),("ic14","256x256@2x"),("ic09","512x512"),("ic10","512x512@2x")] {
        let png = try! Data(contentsOf:URL(fileURLWithPath:dir+"/Tuanzi.iconset/icon_"+name+".png"))
        data.append(Data(type.utf8))
        data.append(u32(png.count+8))
        data.append(png)
    }
    try! (Data("icns".utf8) + u32(data.count+8) + data).write(to:URL(fileURLWithPath:dir+"/Tuanzi.icns"))
}

@main struct Icon {
    static func main() {
        icon(CommandLine.arguments[1])
        export(CommandLine.arguments[1])
        for scale in [2,3,4] {
            let c = canvas(50*scale,43*scale)
            c.interpolationQuality = .high
            c.draw(Pug.image,in:CGRect(x:0,y:0,width:50*scale,height:43*scale))
            writePNG(c.makeImage()!,CommandLine.arguments[1]+"/scale"+String(scale)+".png")
        }
    }
}
