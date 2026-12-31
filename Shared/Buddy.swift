import Foundation

/// いっしょに続けるキャラ。ともした光(できた回数)で育つ。
enum Buddy: String, Codable, CaseIterable {
    case daruma = "だるま", light = "灯りの子", owl = "ふくろう"

    func image(_ stage: Int) -> String {
        let name = switch self { case .daruma: "daruma"; case .light: "light"; case .owl: "owl" }
        return "\(name)-\(stage)"
    }

    var growth: String {
        switch self {
        case .daruma: "目標を決めると片目が入り、目標を1つやりとげると、もう片方の目が入ります。"
        case .light: "目標を決めると明かりがつき、目標を1つやりとげると、金色にかがやきます。"
        case .owl: "目標を決めると提灯に明かりがつき、目標を1つやりとげると、金色にかがやきます。"
        }
    }

    /// 目標をやりとげたときのひとこと。
    var fulfilled: String {
        switch self {
        case .daruma: "やりとげて、だるまの両目が入りました。"
        case .light: "やりとげて、灯りの子が金色になりました。"
        case .owl: "やりとげて、ふくろうの提灯が金色になりました。"
        }
    }
}

/// キャラの育ち具合。目標の数や達成率ではなく、ともした光の数で決めるので、目標を足しても戻らない。
struct Growth: Equatable {
    /// 次の姿に育つ光の数。はじめほど早く変わる。
    static let steps = [5, 15, 40, 80, 150]
    /// 目標を1つやりとげた姿。
    static let last = steps.count + 2

    var lights = 0
    var fulfilled = false
    /// 目標を決める前。
    var empty = false

    /// 0: 目標を決める前、1: 決めたあと、2〜6: steps をこえるごと、7: 目標を1つやりとげた。
    var stage: Int { empty ? 0 : fulfilled ? Self.last : 1 + Self.steps.filter { lights >= $0 }.count }
    /// 次に育つまでの光の数。次が「やりとげる」なら nil。
    var left: Int? { empty || fulfilled ? nil : Self.steps.first { $0 > lights }.map { $0 - lights } }
}

extension [Goal] {
    /// その日までの育ち具合。今年続けている目標と、今年終わった目標で数えるので、元日に新しくなる。
    func growth(on date: Date = .now) -> Growth {
        let year = cal.dateInterval(of: .year, for: date)!.start, today = dayKey(date)
        let counted = filter { goal in goal.lastDay >= year && (goal.endedOn == nil || goal.doneCount > 0) }
        let lights = counted.map { $0.logs.filter { $0.value.done && $0.key <= today }.count }.reduce(0, +)
        return Growth(lights: lights, fulfilled: counted.contains { $0.finished(now: date) && $0.yearRate >= 0.8 }, empty: counted.isEmpty)
    }

    /// いまの調子。続けている目標の、最近のペースの平均。1つをやりすぎても、ほかの分は埋めない。始めて2週間は nil。
    func condition(on date: Date = .now) -> Double? {
        let rates = filter { $0.endedOn == nil && $0.end > date }.compactMap { $0.recentRate(now: date) }.map { Swift.min($0, 1) }
        return rates.isEmpty ? nil : rates.reduce(0, +) / Double(rates.count)
    }

    /// 続けている目標と、今年終わった目標の達成率の平均。目標が無ければ nil。
    func rate(on date: Date = .now) -> Double? {
        let year = cal.dateInterval(of: .year, for: date)!.start
        let counted = filter { ($0.endedOn == nil && $0.end > date) || ($0.finished(now: date) && $0.lastDay >= year) }
        return counted.isEmpty ? nil : counted.map(\.yearRate).reduce(0, +) / Double(counted.count)
    }
}
