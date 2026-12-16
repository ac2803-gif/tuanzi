import Foundation

func testCare(_ root: URL) throws {
    try testTravel()
    testFidgets()
    testReactions()
    testCompanion()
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
        precondition(c.decide(hour:23,roaming:false,last:nil,roll:i,apart:0,canAsk:true).pose != .walk)
        precondition(c.decide(hour:12,roaming:true,last:nil,roll:i,apart:0,canAsk:true).pose != .trick)
    }
    c.advance(seconds:90_000,sleeping:false)
    precondition(c.energy==0 && c.fullness==0 && c.joy==0 && c.bond==6)
    precondition(c.decide(hour:12,roaming:true,last:nil,roll:1,apart:0,canAsk:true).pose == .curl)
    precondition(c.interact(.ball).pose == .lie)
    c.advance(seconds:90,sleeping:true)
    precondition(c.energy==100 && c.interact(.ball).pose == .tilt)
#if canImport(CoreGraphics)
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
#endif
}

private func testTravel() throws {
    let json = """
    {"trip":{"start":10000,"end":30000},"bag":[],"shirt":"sailor","hat":"sprout","owned":{"sailor":1,"sprout":1}}
    """
    let saved = try JSONDecoder().decode(TravelSnapshot.self,from:Data(json.utf8))
    precondition(!saved.hasGift(at:Date(timeIntervalSince1970:29)))
    precondition(saved.hasGift(at:Date(timeIntervalSince1970:30)))
    precondition(saved.outfit == Outfit(shirt:"sailor",hat:"sprout"))
    let waiting = TravelSnapshot(trip:nil,bag:[.init(end:30000)],shirt:"sailor",hat:"",owned:[:])
    precondition(waiting.hasGift(at:Date()) && waiting.outfit == Outfit())
    for index in 0..<(Fidget.firstIndex+Fidget.drawings.count) {
        let (body,head) = Outfit.anchors(index,nil)
        // When curled, the exposed back is beside the head. Otherwise the
        // shirt starts below the hat. Both must stay inside the sprite.
        precondition(body.y > head.y || body.x > head.x+50)
        precondition(head.x > 11*head.size && head.x+11*head.size < 320)
        precondition(body.x+29*body.size < 320 && body.y+17*body.size < 352)
    }
}

private func testFidgets() {
    // Mark the seated tongue in red so this pixel test also runs without AppKit.
    func visibleTongue(_ step: Int) -> Int {
        var pixels = Array(repeating:UInt32(0x210e2bff).bigEndian,count:320*352)
        for y in 214..<230 {
            for x in 90..<116 { pixels[y*320+x] = UInt32(0xf44544ff).bigEndian }
        }
        pixels.withUnsafeMutableBufferPointer { Fidget.yawn.draw(step:step,in:$0) }
        return pixels.filter {
            let rgba = UInt32(bigEndian:$0)
            return rgba >> 24 > 170 && (rgba >> 16) & 255 < 90
        }.count
    }
    let start = visibleTongue(3), middle = visibleTongue(8), tip = visibleTongue(15)
    precondition(tip > 0 && tip < start/2 && tip < middle && middle < start)

    // The menu actions start and end seated. Both must move through actual
    // intermediate frames even at the preview's lower sampling rate.
    for pose in [Pose.yawn,.scratch] {
        let frames = (0..<Int(20*pose.length)).map { pose.frame(Double($0)/20) }
        precondition(frames.first == 5 && frames.last == 5 && Set(frames).count >= 12)
        precondition(frames.allSatisfy { $0 == 5 || Fidget.drawings.indices.contains($0-Fidget.firstIndex) })
        var dog = Pet()
        dog.request(pose)
        _ = dog.tick(1,hovering:true)
        precondition(dog.pose == pose && dog.emoji.isEmpty)
        _ = dog.tick(2)
        precondition(dog.pose == .stand && dog.care.interactions == 0)
    }

    // A twitch moves only the paw, keeps its sleep clock and continues recovery.
    for pose in [Pose.sleep,.curl] {
        var dog = Pet()
        dog.request(pose,hold:true)
        _ = dog.tick(6)
        let still = dog.frame, energy = dog.care.energy
        _ = dog.tick(0.32)
        let twitch = dog.frame
        precondition(dog.asleep && twitch != still && dog.care.energy > energy)
        _ = dog.tick(0.7)
        precondition(dog.frame == still && dog.asleep)
        precondition(pose.frame(6.32+Double(Fidget.dreamPeriod)) == twitch)
        dog.interact(.pet)
        precondition(dog.pose == .stretch)
    }
    var tired = Pet()
    tired.automatic = true
    tired.care.energy = 20
    _ = tired.tick(17)
    precondition(tired.pose == .yawn)
    tired.interact(.feed)
    _ = tired.tick(3)
    precondition(tired.pose == .stand && !tired.asleep)

    let care = CareState()
    let choices = (0..<30).map { care.decide(hour:14,roaming:false,last:nil,roll:$0,apart:0,canAsk:true).pose }
    precondition(choices.contains(.scratch))
}

private func testReactions() {
    var pet = Pet()
    pet.care.fullness = 20
    pet.interact(.pet)
    precondition(pet.emoji == "🦴" && pet.pose == .pat)
    _ = pet.tick(1.9,hovering:true)
    precondition(pet.pose == .tilt && pet.emoji.isEmpty)
    pet.interact(.feed)
    precondition(pet.emoji.isEmpty)
    _ = pet.tick(0.8)
    precondition(pet.emoji == "😋")
    pet.care.energy = 10
    pet.interact(.pet)
    precondition(pet.emoji == "💤")
    pet.interact(.rest)
    _ = pet.tick(60)
    precondition(pet.asleep && pet.emoji.isEmpty)
    pet.interact(.pet)
    precondition(pet.pose == .stretch && pet.emoji == "🥱")
    pet.care.joy = 44
    pet.interact(.pet)
    precondition(pet.emoji == "🎾" && pet.care.joy == 50)
    pet.care.bond = 10
    pet.interact(.highFive)
    _ = pet.tick(2.2)
    precondition(pet.pose == .stand) // No queued wave after interrupting the pat.

    let noon = Calendar.current.date(from:DateComponents(year:2026,month:5,day:12,hour:12,minute:5))!
    var friend = Pet()
    friend.care.bond = 30
    precondition(friend.mood == .close)
    _ = friend.tick(181)
    precondition(friend.mood == .missing)
    friend.automatic = true
    friend.roaming = true
    _ = friend.tick(17,cursorOffset:310,now:noon)
    precondition(friend.pose == .walk && !friend.chasing)
    let distance = friend.tick(5,now:noon)
    precondition(abs(distance-200) < 0.01 && friend.pose == .wave && friend.emoji == "🥺")
    precondition(friend.care.bond == 30 && friend.care.interactions == 0)
    friend.interact(.pet)
    precondition(friend.emoji == "🥺" && friend.mood == .close)
    friend.interact(.pet)
    precondition(friend.emoji == "💕")

    var quiet = Pet()
    quiet.automatic = true
    quiet.roaming = false
    quiet.care.fullness = 20
    _ = quiet.tick(17,cursorOffset:400,now:noon)
    precondition(quiet.emoji == "🦴" && quiet.pose == .tilt)
    _ = quiet.tick(3,now:noon)
    precondition(quiet.pose == .sit)
    _ = quiet.tick(4,now:noon)
    _ = quiet.tick(40,now:noon)
    precondition(quiet.emoji.isEmpty && quiet.pose != .walk)
    let night = noon.addingTimeInterval(11*3600)
    quiet.request(.stand)
    _ = quiet.tick(17,now:night)
    precondition(quiet.pose == .yawn)
    _ = quiet.tick(Pose.yawn.length,now:night)
    precondition(quiet.asleep)
    _ = quiet.tick(1,hovering:true,now:night)
    precondition(quiet.asleep)
    _ = quiet.tick(44,now:night)
    precondition(quiet.pose == .stretch)
}

private func testCompanion() {
    let calendar = Calendar.current
    func at(_ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from:DateComponents(year:2026,month:5,day:12,hour:hour,minute:minute))!
    }
    var clock = Companion()
    precondition(clock.advance(3,available:false,now:at(8)) == nil)
    precondition(clock.advance(1,available:true,now:at(8))?.emoji == "☀️")
    precondition(clock.advance(2,available:true,now:at(8)) == nil)
    precondition(clock.advance(1,available:true,now:at(9))?.emoji == "⏰")
    precondition(clock.advance(1,available:true,now:at(9)) == nil)
    precondition(clock.advance(1,available:true,now:at(22))?.emoji == "🌙")
    precondition(clock.advance(2700,available:true,now:at(23)) == nil)
    precondition(clock.advance(1,available:true,now:at(6)) == nil)
    clock.enabled = [.stretch]
    precondition(clock.advance(2699,available:true,now:at(12,3)) == nil)
    precondition(clock.advance(1,available:false,now:at(12,3)) == nil)
    precondition(clock.advance(1,available:true,now:at(12,3))?.pose == .stretch)
    clock.enabled = []
    precondition(clock.advance(3600,available:true,now:at(13)) == nil)

    var dog = Pet()
    dog.automatic = true
    dog.interact(.rest)
    dog.automatic = false
    precondition(dog.asleep)
    dog.automatic = true
    _ = dog.tick(60,now:at(8))
    precondition(dog.asleep)
    dog.interact(.pet)
    _ = dog.tick(1,now:at(8))
    precondition(dog.pose == .stretch)
    _ = dog.tick(2,now:at(8))
    _ = dog.tick(3,hovering:true,now:at(8))
    precondition(dog.pose == .stand)
    _ = dog.tick(3,now:at(8))
    _ = dog.tick(1,now:at(8))
    precondition(dog.emoji == "☀️")
    dog.automatic = false
    precondition(dog.emoji.isEmpty && dog.pose == .stand)
}

#if !canImport(CoreGraphics)
@main struct LifeChecks {
    static func main() throws {
        try testCare(FileManager.default.temporaryDirectory)
        print("Care, reactions, routines and reminders passed")
    }
}
#endif
