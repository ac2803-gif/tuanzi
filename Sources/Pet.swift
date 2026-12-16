import Foundation

enum Pose: Int, CaseIterable {
    case stand, smile, sit, tilt, wave, stretch, lie, sleep, curl, walk, jump, yawn, scratch, held, pat, snack, fetch, trick
    var title: String {
        ["站好","眯眼笑","坐下","歪头","招手","伸懒腰","趴下","趴睡","蜷睡","散步","跳一跳","打哈欠","挠耳朵","被抱起","摸摸头","喂饼干","玩球","击掌"][rawValue]
    }

    var length: Double {
        [16.5,1.5,4,3,2.5,2.6,4,9,10,4.8,1.24,2.9,2.9,1.5,1.8,2.6,2.5,2.1][rawValue]
    }

    // Frames 0–15 come from the sheet, 16 is the original standing drawing.
    func frame(_ t: Double) -> Int {
        switch self {
        case .stand: return t.truncatingRemainder(dividingBy:3.7) > 3.54 ? 4 : 16
        case .pat: return t < 0.15 || t > 1.48 ? 16 : 4
        case .snack:
            if t < 0.33 { return 6 }
            if t < 0.68 { return 12 }
            if t < 1.6 { return (t < 0.94 || (1.14..<1.40).contains(t)) ? 8 : 9 }
            return t < 1.88 ? 12 : 4
        case .fetch:
            if t < 0.36 { return 6 }
            if t < 0.64 { return 12 }
            if t < 0.85 { return 13 }
            if t < 1.24 { return 14 }
            if t < 1.50 { return 12 }
            return t < 2.08 ? 8 : 4
        case .trick:
            return t < 0.28 || (0.89..<1.15).contains(t) ? 5 : (t > 1.78 ? 4 : 7)
        case .walk: return Int(t*8) % 4
        case .smile: return t < 0.6 || (0.76..<1.32).contains(t) ? 4 : 16
        case .sit: return 5
        case .tilt: return t < 0.38 || t > 2.65 ? 5 : 6
        case .wave: return t < 0.2 || t > 2.18 || (0.96..<1.26).contains(t) ? 5 : 7
        case .stretch: return t < 0.2 ? 12 : (t < 1.95 ? 8 : (t < 2.36 ? 9 : 12))
        case .lie: return t < 0.23 ? 12 : 9
        case .sleep: return t < 0.23 ? 12 : (t < 1.1 ? 9 : Fidget.sleeping.frame(t))
        case .curl: return t < 0.23 ? 12 : (t < 1.1 ? 9 : (t < 2.0 ? 10 : Fidget.curled.frame(t)))
        case .jump:
            if t < 0.2 { return 12 }
            if t < 0.41 { return 13 }
            if t < 0.8 { return 14 }
            return t < 0.98 ? 12 : 16
        case .yawn: return Fidget.yawn.frame(t)
        case .scratch: return Fidget.scratch.frame(t)
        case .held: return 15
        }
    }
    func lift(_ t: Double) -> Int {
        if self == .fetch && (0.64..<1.24).contains(t) {
            let u = (t-0.64)/0.60
            return Int((4*67*u*(1-u)).rounded())
        }
        if self == .held { return 24 }
        if self == .jump && (0.2..<0.8).contains(t) {
            let u = (t-0.2)/0.6
            return Int((4*72*u*(1-u)).rounded())
        }
        return 0
    }
}

struct Pet {
    private(set) var pose = Pose.stand
    private(set) var elapsed: Double = 0
    private(set) var facing = -1
    private var duration = Pose.stand.length
    var care = CareState()
    private var previous: Pose?
    var companion = Companion()
    private var apart = 0.0
    private var askCooldown = 0.0
    private var following: Reaction?
    private var symbol = ""
    var mood: Mood { care.mood(apart:apart) }
    var emoji: String {
        // Let the ball clear the space above the dog before reacting.
        let delay = pose == .fetch ? 1.42 : (pose == .snack ? 0.7 : 0)
        return (delay..<(delay+2.1)).contains(elapsed) ? symbol : ""
    }

    mutating func interact(_ action: CareAction) {
        if asleep && (action == .rest || action == .pet) {
            perform(Reaction(.stretch,care.fullness < 30 ? "🦴" : "🥱"),manual:true)
        } else {
            let reaction = care.interact(action,apart:apart)
            perform(reaction,manual:true,hold:action == .rest)
        }
        apart = 0
        askCooldown = 0
    }

    // Cursor play is opt-in. Use a wider start threshold than stop threshold
    // so small movements over the muzzle do not keep starting a new walk.
    private(set) var chasing = false
    mutating func trackCursor(offset:Double, enabled:Bool) {
        let distance = abs(offset)
        if chasing {
            if !enabled || distance < 0.25 {
                play(.stand)
                return
            }
        } else {
            guard enabled, pose == .stand, distance > 0.60 else { return }
            request(.walk,hold:true)
            chasing = true
        }
        facing = offset < 0 ? -1 : 1
    }
    var roaming = true
    var automatic = false {
        didSet {
            if !automatic && !manual && pose != .stand { play(.stand) }
        }
    }
    private(set) var greeting = Greeting()
    private var manual = false
    var motion: PugMotion? { pose == .stand ? greeting.key : nil }
    mutating func request(_ next: Pose, hold: Bool = false) {
        play(next,hold:hold)
        manual = next != .stand
    }
    var asleep: Bool { pose == .sleep || pose == .curl }
    var frame: Int { pose.frame(elapsed) }
    var lift: Int { pose.lift(elapsed) }

    mutating func play(_ next: Pose, hold: Bool = false) {
        manual = false
        following = nil
        symbol = ""
        chasing = false
        greeting = Greeting()
        pose = next
        elapsed = 0
        duration = hold ? .infinity : next.length
    }
    mutating func reverse() { facing = -facing }

    private mutating func perform(_ reaction: Reaction, manual: Bool = false, hold: Bool = false) {
        play(reaction.pose,hold:hold)
        self.manual = manual
        symbol = reaction.emoji
        following = reaction.then.map { Reaction($0) }
        if asleep && !manual { duration = 45 }
    }

    private mutating func explore(hour: Int, cursorOffset: Double?) {
        let reaction = care.decide(hour:hour,roaming:roaming,last:previous,
                                   roll:Int.random(in:0..<10_000),apart:apart,canAsk:askCooldown <= 0)
        previous = reaction.pose
        if !reaction.emoji.isEmpty {
            askCooldown = 180
            // Take a single short walk towards the user, never chase a moving target.
            if mood == .missing && roaming && care.energy >= 45,
               let offset = cursorOffset, abs(offset) > 160 {
                facing = offset < 0 ? -1 : 1
                play(.walk)
                duration = min(duration,(abs(offset)-110)/Self.speed)
                following = reaction
                return
            }
        }
        if reaction.pose == .walk && Bool.random() { reverse() }
        perform(reaction)
    }

    private static let speed = 92.0
    mutating func tick(_ dt: Double, hovering: Bool = false, cursorOffset: Double? = nil,
                       now: Date = Date()) -> Double {
        care.advance(seconds:dt,sleeping:asleep)
        if !asleep {
            if !hovering { apart += dt }
            askCooldown = max(0,askCooldown-dt)
        }
        if hovering && !manual && !asleep && pose != .stand && pose != .jump && pose != .held {
            play(.stand)
        }
        let available = pose == .stand && elapsed >= 2 && !hovering && greeting.energy == 0
        if automatic && !asleep,
           let reminder = companion.advance(dt,available:available,now:now) {
            perform(reminder)
            return 0
        }
        if pose == .stand {
            greeting.advance(dt,inside:hovering)
            if hovering || greeting.energy > 0 {
                elapsed = 0
                return 0
            }
            if !automatic { return 0 }
        }
        let delta = pose == .walk ? min(dt,max(0,duration-elapsed)) * Self.speed * Double(facing) : 0
        elapsed += dt
        if elapsed >= duration {
            if let next = following {
                perform(next,manual:manual)
            } else if !automatic { play(.stand) }
            else if pose == .stand {
                explore(hour:Calendar.current.component(.hour,from:now),cursorOffset:cursorOffset)
            } else if asleep { play(.stretch) }
            else { play(.stand); duration = Double.random(in:20...38) }
        }
        return delta
    }
}
