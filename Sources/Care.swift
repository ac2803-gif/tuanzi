import Foundation

enum CareAction: String, CaseIterable {
    case pet, feed, ball, rest, highFive
    var title: String {
        switch self {
        case .pet: return "摸摸头"
        case .feed: return "喂饼干"
        case .ball: return "玩球"
        case .rest: return "小睡"
        case .highFive: return "击掌"
        }
    }
}

// A short performance. Only the first pose carries an emoji.
struct Reaction {
    let pose: Pose
    let emoji: String
    let then: Pose?

    init(_ pose: Pose, _ emoji: String = "", then: Pose? = nil) {
        self.pose = pose
        self.emoji = emoji
        self.then = then
    }
}

enum Mood: String {
    case hungry = "肚子饿了", sleepy = "有点困", bored = "想找你玩"
    case missing = "想你了", close = "想贴贴", happy = "超开心", calm = "很自在"

    var pat: Reaction {
        switch self {
        case .hungry: return Reaction(.pat,"🦴",then:.tilt)
        case .sleepy: return Reaction(.pat,"💤",then:.lie)
        case .bored: return Reaction(.pat,"🎾",then:.wave)
        case .missing: return Reaction(.pat,"🥺",then:.wave)
        case .close: return Reaction(.pat,"💕",then:.tilt)
        case .happy: return Reaction(.pat,"🤩",then:.jump)
        case .calm: return Reaction(.pat,"❤️")
        }
    }
}

// Only visible, running time affects needs. Bond is permanent.
struct CareState: Codable, Equatable {
    var fullness = 65.0
    var energy = 82.0
    var joy = 72.0
    var bond = 0
    var interactions = 0
    static let storageKey = "local.tuanzi.care.v1"
    var knowsTrick: Bool { bond >= 10 }
    var rank: String { bond >= 60 ? "形影不离" : bond >= 30 ? "好搭档" : knowsTrick ? "好朋友" : "初相识" }
    // Time since contact is session-local. Absence never costs bond.
    func mood(apart: Double) -> Mood {
        if fullness < 30 { return .hungry }
        if energy < 25 { return .sleepy }
        if joy < 45 { return .bored }
        if apart >= (bond >= 30 ? 180 : 300) { return .missing }
        if knowsTrick && apart < 60 { return .close }
        return joy > 85 ? .happy : .calm
    }

    private mutating func clamp() {
        energy = max(0,min(100,energy))
        fullness = max(0,min(100,fullness))
        joy = max(0,min(100,joy))
        bond = max(0,min(100,bond))
        interactions = max(0,interactions)
    }
    static func load(_ prefs: UserDefaults) -> CareState {
        guard let raw = prefs.data(forKey:storageKey),
              var value = try? JSONDecoder().decode(CareState.self,from:raw) else { return CareState() }
        value.clamp()
        return value
    }
    func save(_ prefs: UserDefaults) {
        if let data = try? JSONEncoder().encode(self) { prefs.set(data,forKey:Self.storageKey) }
    }

    mutating func advance(seconds: Double, sleeping: Bool) {
        guard seconds > 0 else { return }
        fullness -= seconds / (sleeping ? 900 : 360)
        energy += sleeping ? seconds * 1.8 : -seconds/480
        if !sleeping { joy -= seconds / (fullness < 25 ? 180 : 720) }
        clamp()
    }

    mutating func interact(_ action: CareAction, apart: Double = 0) -> Reaction {
        let response: Reaction
        switch action {
        case .pet:
            // Let the tap reveal the need that existed before the pat.
            response = mood(apart:apart).pat
            joy += 6; bond += 2
        case .feed:
            guard fullness < 95 else { return Reaction(.tilt,"😌") }
            fullness += 24; joy += 4; energy += 3; bond += 3
            response = Reaction(.snack,"😋")
        case .ball:
            guard energy >= 12 else { return Reaction(.lie,"💤") }
            guard fullness >= 6 else { return Reaction(.tilt,"🦴") }
            joy += 14; energy -= 12; fullness -= 6; bond += 5
            response = Reaction(.fetch,"🤩")
        case .rest: response = Reaction(.curl,"💤")
        case .highFive:
            guard knowsTrick else { return Reaction(.tilt,"🐾") }
            joy += 5; bond += 2
            response = Reaction(.trick,"✨")
        }
        interactions += 1
        clamp()
        return response
    }

    func decide(hour: Int, roaming: Bool, last: Pose?, roll: Int,
                apart: Double, canAsk: Bool) -> Reaction {
        if energy < 12 { return Reaction(.curl) }
        if energy < 25 { return Reaction(.yawn,then:.curl) }
        if hour >= 22 || hour < 7 {
            return last == .yawn || last == .curl ? Reaction(.lie,then:.sit) : Reaction(.yawn,then:.curl)
        }
        let feeling = mood(apart:apart)
        if canAsk {
            switch feeling {
            case .hungry: return Reaction(.tilt,"🦴",then:.sit)
            case .bored: return Reaction(.wave,"🎾",then:.tilt)
            case .missing: return Reaction(.wave,"🥺",then:.sit)
            default: break
            }
        }
        var choices = [Reaction(.stretch,then:.lie), Reaction(.sit,then:.tilt), Reaction(.lie)]
        choices.append(Reaction(.scratch))
        if energy < 55 || hour >= 20 { choices.append(Reaction(.yawn,then:.lie)) }
        if energy >= 45 && fullness >= 30 {
            if roaming { choices.append(Reaction(.walk,then:.sit)) }
            if joy >= 55 { choices.append(Reaction(.wave,then:.jump)) }
            if feeling == .happy { choices.append(Reaction(.jump,then:.wave)) }
            if feeling == .close { choices.append(Reaction(.trick,"💕")) }
        }
        choices.removeAll { $0.pose == last }
        return choices[roll % choices.count]
    }
}
