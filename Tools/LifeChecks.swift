import Foundation

func testCare(_ root: URL) throws {
    var pet = Pet()
    pet.trackCursor(offset:2,enabled:false)
    precondition(pet.pose == .stand)
    pet.trackCursor(offset:2,enabled:true)
    precondition(pet.chasing && pet.tick(0.1) > 0)
    pet.trackCursor(offset:-1,enabled:true)
    precondition(pet.tick(0.1) < 0)
    pet.trackCursor(offset:0.2,enabled:true)
    precondition(!pet.chasing && pet.pose == .stand)
    pet.interact(.highFive)
    precondition(pet.pose == .tilt && pet.care.bond == 0)
    for action in [CareAction.pet,.feed,.ball] {
        pet.interact(action)
        _ = pet.tick(0.1,hovering:true)
        precondition(pet.pose != .stand)
    }
    precondition(pet.care.bond == 10 && pet.care.knowsTrick && pet.care.interactions == 3)
    pet.interact(.highFive)
    precondition(pet.pose == .trick)
    pet.interact(.rest)
    let e = pet.care.energy
    _ = pet.tick(6,hovering:true)
    precondition(pet.asleep && pet.care.energy > e)
    pet.interact(.pet)
    precondition(!pet.asleep)
    let sample = try JSONEncoder().encode(pet.care)
    let copy = try JSONDecoder().decode(CareState.self,from:sample)
    precondition(copy == pet.care)
    var c = CareState()
    for _ in 0..<3 { _ = c.interact(.feed) }
    precondition(c.fullness == 100 && c.interactions == 2)
    for i in 0..<100 {
        precondition(c.decide(hour:23,roaming:false,last:nil,roll:i) != .walk)
        precondition(c.decide(hour:12,roaming:true,last:nil,roll:i) != .trick)
    }
    c.advance(seconds:90_000,sleeping:false)
    precondition(c.energy==0 && c.fullness==0 && c.joy==0 && c.bond==6)
    precondition(c.decide(hour:12,roaming:true,last:nil,roll:1) == .curl)
    precondition(c.interact(.ball).pose == .lie)
    c.advance(seconds:90,sleeping:true)
    precondition(c.energy==100 && c.interact(.ball).pose == .tilt)
    let proof = canvas(960,1056)
    proof.setFillColor(red:1,green:0.96,blue:0.85,alpha:1)
    proof.fill(CGRect(x:0,y:0,width:960,height:1056))
    for (i,pose) in [Pose.pat,.snack,.fetch,.trick].enumerated() {
        for j in 0..<4 {
            let t = [0.23,0.81,1.04,1.52][j]
            proof.saveGState()
            proof.translateBy(x:CGFloat(240*j),y:CGFloat(264*(3-i)))
            Pug.draw(pose.frame(t),in:proof,size:CGSize(width:240,height:264),facing:-1,lift:pose.lift(t),decoration:Decoration(pose,t))
            proof.restoreGState()
        }
    }
    writePNG(proof.makeImage()!,root.appendingPathComponent("care-proof.png").path)
}
