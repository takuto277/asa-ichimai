import Foundation

/// いっしょに続けるキャラ。達成率で8段階に育つ。
enum Buddy: String, Codable, CaseIterable {
    case daruma = "だるま", light = "灯りの子", owl = "ふくろう"

    /// 次の段階に育つ達成率(%)。1年の目標でも早く変わるように、はじめほど細かい。
    static let steps = [5, 15, 30, 50, 75, 100]
    static let last = steps.count + 1

    /// 0: 目標を決める前、1: 決めたあと、2〜7: steps をこえるごとに1つ進む。
    static func stage(_ rate: Double?) -> Int {
        guard let rate else { return 0 }
        return 1 + steps.filter { rate * 100 >= Double($0) - 0.0001 }.count
    }

    /// 次に育つ達成率(%)。目標を決める前と、育ちきったあとは nil。
    static func next(_ rate: Double?) -> Int? {
        rate.flatMap { rate in steps.first { rate * 100 < Double($0) - 0.0001 } }
    }

    func image(_ stage: Int) -> String {
        let name = switch self { case .daruma: "daruma"; case .light: "light"; case .owl: "owl" }
        return "\(name)-\(stage)"
    }

    var growth: String {
        switch self {
        case .daruma: "目標を決めると片目が入り、100%でもう片方の目が入ります。"
        case .light: "目標を決めると明かりがつき、100%で金色にかがやきます。"
        case .owl: "目標を決めると提灯に明かりがつき、100%で金色にかがやきます。"
        }
    }
}

extension [Goal] {
    /// 続けている目標と、今年終わった目標の達成率の平均。目標が無ければ nil。
    func rate(on date: Date = .now) -> Double? {
        let year = cal.dateInterval(of: .year, for: date)!.start
        let counted = filter { ($0.endedOn == nil && $0.end > date) || ($0.finished(now: date) && $0.lastDay >= year) }
        return counted.isEmpty ? nil : counted.map(\.yearRate).reduce(0, +) / Double(counted.count)
    }
}
