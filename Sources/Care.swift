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
    var feeling: String {
        if energy < 25 { return "有点困" }
        if fullness < 30 { return "肚子饿了" }
        if joy < 45 { return "想找你玩" }
        return joy > 85 ? "超开心" : "很自在"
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

    mutating func interact(_ action: CareAction) -> (pose:Pose, text:String) {
        let known = knowsTrick
        let response: (Pose,String)
        switch action {
        case .pet:
            joy += 6; bond += 2
            let lines = energy < 25 ? ["困困的…","靠一下嘛"] :
                (known ? ["最喜欢你啦","再摸一下！","蹭蹭你"] : ["好舒服呀","再摸一下？","汪！"])
            response = (.pat,lines.randomElement()!)
        case .feed:
            guard fullness < 95 else { return (.tilt,"肚子饱饱啦") }
            let hungry = fullness < 30
            fullness += 24; joy += 4; energy += 3; bond += 3
            response = (.snack,hungry ? "刚好饿啦！" : "咔嚓，真香！")
        case .ball:
            guard energy >= 12 else { return (.lie,"先睡一会儿吧") }
            guard fullness >= 6 else { return (.tilt,"想吃块饼干") }
            joy += 14; energy -= 12; fullness -= 6; bond += 5
            response = (.fetch,["再扔一次！","接住啦！","还想玩！"].randomElement()!)
        case .rest: response = (.curl,"打个小盹…")
        case .highFive:
            guard known else { return (.tilt,"再熟悉一点吧") }
            joy += 5; bond += 2
            response = (.trick,["啪！击掌！","好搭档！"].randomElement()!)
        }
        interactions += 1
        clamp()
        return (response.0,!known && knowsTrick ? "学会击掌啦！" : response.1)
    }

    // Select a short autonomous activity locally. A roll can be supplied for tests.
    func decide(hour:Int, roaming:Bool, last:Pose?, roll:Int) -> Pose {
        if energy < 22 { return .curl }
        if fullness < 28 && last != .tilt { return .tilt }
        var choices: [Pose] = [.stretch,.sit,.tilt,.lie,.smile,.wave]
        if hour >= 22 || hour < 7 { choices += [.sleep,.curl,.curl,.lie] }
        else if energy > 55 && joy > 55 { choices += [.jump,.stretch,.wave] }
        if joy < 45 { choices += [.wave,.tilt,.wave] }
        if knowsTrick { choices.append(.trick) }
        if roaming && energy >= 35 { choices += [.walk,.walk] }
        choices.removeAll { $0 == last }
        return choices[roll % choices.count]
    }
}
