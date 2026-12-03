import Foundation

/// 日付の鍵（端末の暦で yyyy-MM-dd）
enum Days {
    static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func offset(_ date: Date, days: Int, calendar: Calendar = .current) -> String {
        key(calendar.date(byAdding: .day, value: days, to: date) ?? date, calendar: calendar)
    }

    /// 日付の種（だれでも同じ日は同じ注文）
    static func seed(_ key: String) -> UInt64 {
        var h: UInt64 = 1469598103934665603
        for b in key.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return h
    }
}

/// 仕上げた香水
struct PerfumeRecord: Codable, Hashable, Sendable {
    var order: [Int]
    var regular: Int
    var score: Int
    var moves: Int
    var par: Int
    var inOrder: Bool
    var cloudy: Int
    var seed: UInt64
}

/// 1 日の記録（お客ごと。帰ったお客は score 0・perfume なし）
struct DayRecord: Codable, Hashable, Sendable {
    var scores: [Int] = []
    var perfumes: [PerfumeRecord] = []
    var mixesUsed = 0
    var distillUsed = 0
    var hintsUsed = 0

    var served: Int { scores.count }
    var done: Bool { served >= DayPlan.customersPerDay }
    var total: Int { scores.reduce(0, +) }
    var stars: Int { scores.filter { $0 > 0 }.map(Scoring.stars).reduce(0, +) }
}

/// 1 日に使える道具の数
enum DailyTools {
    /// 違う香りの上に混ぜられる回数（うっかり。濁る）
    static let mixes = 2
    /// 蒸留（濁りを消す）
    static let distills = 1
    /// ヒント（次の 1 手を注ぐ）
    static let hints = 3
    /// お客ごとの「1 手戻る」（のんびりでは無限）
    static let undos = 3
}

/// 保存するもの（端末の中だけ。UserDefaults に JSON で）
struct SaveData: Codable, Equatable, Sendable {
    var tutorialDone = false
    var streak = 0
    var bestStreak = 0
    /// 最後に 5 人を仕上げた日
    var lastDaily: String?
    var days: [String: DayRecord] = [:]
    /// 香りごとに、仕上げた香水に使った回数
    var scentUses: [Int: Int] = [:]
    /// 常連ごとの来た回数（仕上げたとき）
    var visits: [Int: Int] = [:]
    var perfumesTotal = 0
    var threeStarTotal = 0
    var practiceTotal = 0

    /// 図鑑：使ったことのある香り
    var discovered: Int { scentUses.count }

    /// 香りの習熟（1・3・7 回で 星 1・2・3）
    func mastery(_ scent: Int) -> Int {
        let n = scentUses[scent] ?? 0
        return n >= 7 ? 3 : (n >= 3 ? 2 : (n >= 1 ? 1 : 0))
    }

    /// 開いている話の数
    func storiesOpen(_ regular: Int) -> Int {
        let n = visits[regular] ?? 0
        return Regular.storyVisits.filter { n >= $0 }.count
    }

    /// 仕上げた香水を記録する（毎日の注文でも練習でも）
    mutating func record(_ p: PerfumeRecord) {
        for s in p.order { scentUses[s, default: 0] += 1 }
        visits[p.regular, default: 0] += 1
        perfumesTotal += 1
        if Scoring.stars(p.score) == 3 { threeStarTotal += 1 }
    }

    /// 毎日の注文で 1 人ぶん終えた（帰ったお客は perfume が nil）。保存は 1 人ごと
    mutating func finishCustomer(day: String, yesterday: String, score: Int, perfume: PerfumeRecord?) {
        var rec = days[day] ?? DayRecord()
        guard !rec.done else { return }
        rec.scores.append(score)
        if let perfume {
            rec.perfumes.append(perfume)
            record(perfume)
        }
        days[day] = rec
        if rec.done && lastDaily != day {
            streak = lastDaily == yesterday ? streak + 1 : 1
            bestStreak = max(bestStreak, streak)
            lastDaily = day
        }
    }

    /// 起動したとき：昨日も今日も仕上げていなければ、続けた日数を 0 にする
    mutating func refreshStreak(today: String, yesterday: String) {
        if let last = lastDaily, last != today, last != yesterday { streak = 0 }
    }

    mutating func useTool(day: String, _ change: (inout DayRecord) -> Void) {
        var rec = days[day] ?? DayRecord()
        change(&rec)
        days[day] = rec
    }

    static let key = "save.v1"

    static func load(_ defaults: UserDefaults = .standard) -> SaveData {
        guard let data = defaults.data(forKey: key), let s = try? JSONDecoder().decode(SaveData.self, from: data) else { return SaveData() }
        return s
    }

    func store(_ defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }
}
