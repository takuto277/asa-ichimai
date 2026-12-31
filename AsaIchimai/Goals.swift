import SwiftUI

struct Goal: Identifiable, Codable {
    var id = UUID()
    var year: Int
    var title: String
    var target: Int
    var unit: String
    var records: [Date] = []

    var done: Int { records.count }
    var rate: Double { min(Double(done) / Double(max(target, 1)), 1) }

    /// その年のうち、どこまで日が進んだか(0〜1)。
    static func elapsed(year: Int, now: Date = .now, calendar: Calendar = .current) -> Double {
        let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1))!
        return min(max(now.timeIntervalSince(start) / end.timeIntervalSince(start), 0), 1)
    }

    /// 今日の時点で終わっていてほしい回数。
    func expected(now: Date = .now) -> Int {
        Int(Double(target) * Self.elapsed(year: year, now: now))
    }

    func status(now: Date = .now) -> (text: String, color: Color) {
        if done >= target { return ("達成！", .green) }
        if Self.elapsed(year: year, now: now) == 0 { return ("年明けから", .gray) }
        if Self.elapsed(year: year, now: now) == 1 { return ("未達成", .gray) }
        let behind = expected(now: now) - done
        return behind <= 0 ? ("順調", .green) : ("あと\(behind)\(unit)で予定どおり", .orange)
    }
}

@Observable
final class GoalStore {
    private static let key = "goals.v1"
    private(set) var goals: [Goal]

    init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        goals = data.flatMap { try? JSONDecoder().decode([Goal].self, from: $0) } ?? []
    }

    func add(_ goal: Goal) { goals.append(goal); save() }
    func delete(_ id: Goal.ID) { goals.removeAll { $0.id == id }; save() }

    func record(_ id: Goal.ID) {
        guard let i = goals.firstIndex(where: { $0.id == id }), goals[i].done < goals[i].target else { return }
        goals[i].records.append(.now)
        save()
    }

    func undo(_ id: Goal.ID) {
        guard let i = goals.firstIndex(where: { $0.id == id }), !goals[i].records.isEmpty else { return }
        goals[i].records.removeLast()
        save()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(goals), forKey: Self.key)
    }
}
