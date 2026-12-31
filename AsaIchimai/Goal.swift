import Foundation

/// 端末が和暦設定でも年がずれないように、暦は西暦に固定する。週は月曜はじまり。
let cal: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.locale = Locale(identifier: "ja_JP")
    c.firstWeekday = 2
    return c
}()

func dayKey(_ date: Date) -> String {
    let c = cal.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
}

func daysBetween(_ a: Date, _ b: Date) -> Int {
    max(cal.dateComponents([.day], from: cal.startOfDay(for: a), to: cal.startOfDay(for: b)).day!, 0)
}

struct Pace: Codable, Hashable {
    enum Period: String, Codable, CaseIterable { case week, month }
    var times: Int
    var period: Period

    var label: String { period == .week ? (times == 7 ? "毎日" : "週\(times)回") : "月\(times)回" }
    var perDay: Double { period == .week ? Double(times) / 7 : Double(times) * 12 / 365 }
    var limit: Int { period == .week ? 7 : 10 }
}

enum Reason: String, Codable, CaseIterable {
    case forgot = "忘れてた", busy = "時間がない", mood = "気が乗らない", sick = "体調・予定"
}

struct Goal: Identifiable, Codable {
    struct Segment: Codable { var start: Date; var pace: Pace }
    struct Log: Codable { var done: Bool; var reason: Reason? }
    enum Health { case waiting, warming, good, slow, review, great }

    var id = UUID()
    var year: Int
    var title: String
    var emoji: String
    /// 見直すたびに1つ増える。過去の期間は当時のペースで数えるので、記録は無駄にならない。
    var segments: [Segment]
    var logs: [String: Log] = [:]
    var endedOn: Date?

    var pace: Pace { segments.last!.pace }
    var start: Date { segments.first!.start }
    var end: Date { endedOn ?? cal.date(from: DateComponents(year: year + 1, month: 1, day: 1))! }
    var doneCount: Int { logs.values.filter(\.done).count }

    /// date の前日までに、できていてほしい回数。
    func expected(before date: Date) -> Double {
        segments.indices.reduce(0) { sum, i in
            let stop = min(i + 1 < segments.count ? segments[i + 1].start : end, end, date)
            return sum + Double(daysBetween(segments[i].start, stop)) * segments[i].pace.perDay
        }
    }

    var yearTarget: Int { max(Int(expected(before: end).rounded()), 1) }
    var yearRate: Double { min(Double(doneCount) / Double(yearTarget), 1) }

    private func doneCount(from: Date, before: Date) -> Int {
        logs.filter { $0.value.done && $0.key >= dayKey(from) && $0.key < dayKey(before) }.count
    }

    private func window(_ now: Date) -> (start: Date, days: Int) {
        let from = max(cal.date(byAdding: .day, value: -28, to: cal.startOfDay(for: now))!, segments.last!.start)
        return (from, daysBetween(from, now))
    }

    /// 直近4週間(見直し後ならそこから)の達成ペース。2週間たつまでは判定しない。
    func recentRate(now: Date = .now) -> Double? {
        let w = window(now)
        guard w.days >= 14 else { return nil }
        return Double(doneCount(from: w.start, before: now)) / max(Double(w.days) * pace.perDay, 0.1)
    }

    func health(now: Date = .now) -> Health {
        if now < start { return .waiting }
        guard let r = recentRate(now: now) else { return .warming }
        if r >= 1.2, pace.times < pace.limit { return .great }
        return r >= 0.8 ? .good : r >= 0.5 ? .slow : .review
    }

    /// 今日「やった？」と聞くか。今週・今月の分が終わっていれば聞かない。月の目標は日曜と月末だけ。
    func asks(on day: Date) -> Bool {
        guard day >= start, day < end, logs[dayKey(day)] == nil else { return false }
        let unit: Calendar.Component = pace.period == .week ? .weekOfYear : .month
        let interval = cal.dateInterval(of: unit, for: day)!
        guard doneCount(from: interval.start, before: interval.end) < pace.times else { return false }
        if pace.period == .week { return true }
        return cal.component(.weekday, from: day) == 1 || daysBetween(day, interval.end) == 1
    }

    /// 直近4週間でいちばん多い「できなかった理由」。
    func topReason(now: Date = .now) -> Reason? {
        let from = dayKey(window(now).start)
        let reasons = logs.filter { $0.key >= from }.compactMap(\.value.reason)
        return Dictionary(grouping: reasons, by: { $0 }).max { $0.value.count < $1.value.count }?.key
    }

    /// 実際にできているペースに合わせた、少し軽い案。
    func lighterPace(now: Date = .now) -> Pace? {
        if pace.times == 1 { return pace.period == .week ? Pace(times: 2, period: .month) : nil }
        let w = window(now)
        let length = pace.period == .week ? 7.0 : 365.0 / 12
        let actual = Double(doneCount(from: w.start, before: now)) / max(Double(w.days), 1) * length
        return Pace(times: min(max(Int(actual.rounded(.up)), 1), pace.times - 1), period: pace.period)
    }
}
