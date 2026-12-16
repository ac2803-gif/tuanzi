import Foundation
import CoreGraphics

extension Pet {
    var decoration: Decoration? { Decoration(pose,elapsed) }
}

/// Props use the same 320 x 352 coordinates and facing as the dog.
struct Decoration: Equatable {
    let pose: Pose
    let frame: Int
    init?(_ pose: Pose,_ t: Double) {
        switch pose {
        case .pat,.fetch,.snack,.trick: frame = Int(t*20)
        case .sleep,.curl: guard t > 1.15 else { return nil }; frame = Int(t*4)%8
        default: return nil
        }
        self.pose = pose
    }
    func draw(in c: CGContext) {
        let t = Double(frame)/20
        c.saveGState()
        c.setShouldAntialias(false)
        func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ rgb:Int) {
            c.setFillColor(red:CGFloat(rgb>>16)/255,green:CGFloat((rgb>>8)&255)/255,blue:CGFloat(rgb&255)/255,alpha:1)
            c.fill(CGRect(x:x,y:y,width:w,height:h))
        }
        func sprite(_ rows:[String],_ palette:[Int],_ x:Int,_ y:Int,_ u:Int) {
            for (r,line) in rows.enumerated() {
                for (k,code) in line.enumerated() {
                    if let i=code.wholeNumberValue { rect(x+k*u,y+(rows.count-1-r)*u,u,u,palette[i]) }
                }
            }
        }
        func heart(_ x:Int,_ y:Int,_ u:Int) {
            sprite([".000.000.","012101110","022111110","011111110",".0111110.","..01110..","...010...","....0...."],[0x752640,0xff5265,0xffdfbb],x,y,u)
        }
        func glint(_ x:Int,_ y:Int,_ u:Int) {
            sprite(["..0..","..1..","01210","..1..","..0.."],[0xf58643,0xffcf43,0xfffaac],x,y,u)
        }
        switch pose {
        case .snack:
            if t < 1.88 {
                let y = 10 + max(0,Int(52*(1-t/0.25)))
                let x = 12
                sprite([".00000000000000.","0211111111111130","0111111111111130",".0000000000000..",".0311112111130..","..03112221130...","..03333233330...","...000000000...."],[0x401533,0x41c3b1,0xffebc6,0x25798a],x,y,6)
                if t < 1.22 {
                    let bone = [".00......00.","022000000220","021222222110",".0111111110.","021111111110","011000000110",".00......00."]
                    sprite(bone,[0x7e392a,0xf0a243,0xffdc85],x+12,y+40+(t<0.70 ? 0:5),t < 0.9 ? 6:4)
                }
                for start in [0.77,1.20] {
                    let u = (t-start)/0.45
                    if u >= 0 && u < 1 {
                        for i in 0..<5 {
                            rect(55+Int(Double(i-2)*22*u),y+47+Int(4*u*(1-u)*Double(20+i*7)),6,6,i%2==0 ? 0xffb244 : 0xa54f39)
                        }
                    }
                }
            } else { heart(211,183+Int((t-1.88)*48),4) }
        case .fetch:
            let x:Int, y:Int
            if t < 0.42 {
                let u = t/0.42
                x=28+Int(50*(1-u)*(1-u)); y=302-Int(265*u*u)
            } else if t < 1.02 {
                let u = (t-0.42)/0.60
                x=28+Int(u*14); y=37+Int(169*u*(2-u))
            } else if t < 1.62 {
                let u = (t-1.02)/0.60
                x=42-Int(u*13); y=206-Int(169*u*u)
                if u < 0.43 { glint(24,240+Int(u*41),5) }
            } else {
                let u = min(1,(t-1.62)/0.57)
                x=29+Int(21*u); y=37+Int(132*u*(1-u))
            }
            sprite(["...00000...","..0111110..",".012211110.","01221113330","01111333310","01113331110","01333111140","03311111440",".011114440.","..0444440..","...00000..."],[0x362142,0x28bfbd,0xbaffef,0xffdc73,0x17798d],x-27,y-27,5)
        case .pat:
            if t < 1.6 { heart(214+Int(5*sin(t*5)),182+Int(t*35),5) }
            if (0.25...1.32).contains(t) { heart(263,155+Int(t*42),3) }
        case .trick:
            let u=t<1 ? t-0.28:t-1.15
            if (0...0.62).contains(u) {
                let spread=Int(48*u)
                glint(26,129+spread,5); glint(6,93-spread,4); glint(62,81-spread,3)
            }
            if t>1.55 { heart(227,184+Int((t-1.55)*50),4) }
        case .sleep,.curl:
            for i in 0..<2 {
                sprite(["11111","00010","00100","01000","11111"],[0xffebc7,0x493668],158+i*39,172+i*30+frame*3,4+i)
                for j in 0..<3 { rect(158+i*39+(1+j)*(4+i),172+i*30+frame*3+(1+j)*(4+i),4+i,4+i,0x493668) }
            }
        default: break
        }
        c.restoreGState()
    }
}
