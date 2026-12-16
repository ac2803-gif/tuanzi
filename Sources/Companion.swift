import Foundation

enum Reminder: String, CaseIterable {
    case greeting, hourly, stretch

    var preference: String { "reminder." + rawValue }

    var title: String {
        switch self {
        case .greeting: return "早晚问候"
        case .hourly: return "整点报时"
        case .stretch: return "每 45 分钟起身活动"
        }
    }
}

// Use visible time for breaks and the local wall clock for greetings and chimes.
// The caller only polls for a gesture when the dog is free to perform it.
struct Companion {
    var enabled = Set(Reminder.allCases)
    private var lastGreeting: Int?
    private var lastChime: Int?
    private var awake = 0.0
    private var untilCheck = 0.0

    mutating func advance(_ dt: Double, available: Bool, now: Date) -> Reaction? {
        if enabled.contains(.stretch) { awake += dt } else { awake = 0 }
        untilCheck -= dt
        guard available, !enabled.isEmpty, untilCheck <= 0 else { return nil }
        untilCheck = 1
        let time = Calendar.current.dateComponents([.year,.month,.day,.hour,.minute],from:now)
        let day = (time.year! * 100 + time.month!) * 100 + time.day!
        let hour = time.hour!
        let slot = day * 24 + hour
        let morning = (7..<10).contains(hour)
        let evening = hour == 22
        if hour < 7 || hour >= 22 { awake = 0 }
        if enabled.contains(.greeting) && (morning || evening) {
            let greeting = day * 2 + (morning ? 0 : 1)
            if lastGreeting != greeting {
                lastGreeting = greeting
                lastChime = slot
                return morning ? Reaction(.wave,"☀️",then:.stretch) : Reaction(.yawn,"🌙",then:.curl)
            }
        }
        guard (7..<22).contains(hour) else { return nil }
        if awake >= 45 * 60 {
            awake = 0
            lastChime = slot
            return Reaction(.stretch,"🙆",then:.wave)
        }
        if enabled.contains(.hourly) && time.minute == 0 && lastChime != slot {
            lastChime = slot
            return Reaction(.wave,"⏰")
        }
        return nil
    }
}
