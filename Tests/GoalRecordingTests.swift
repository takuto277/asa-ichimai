import Foundation

/// アプリとウィジェットが共通で使う報告・通知の決まりを確かめる。
@main
struct GoalRecordingTests {
    static func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        cal.date(from: DateComponents(year: year, month: month, day: day))!
    }

    static func check(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else { fatalError(message) }
    }

    static func main() {
        let first = date(2027, 2, 1)
        var monthly = Goal(year: 2027, title: "運動する", emoji: "🏃",
                           segments: [.init(start: first, pace: Pace(times: 10, period: .month))])
        // 2027年2月は日曜が4日だけで、月末も日曜。月10回は任意の日に報告できる。
        let days = (1...28).map { date(2027, 2, $0) }
        check(days.filter { monthly.asks(on: $0) }.count == 4, "通知は日曜・月末だけ")
        check(days.allSatisfy { monthly.canRecord(on: $0) }, "報告はどの日でも可能")
        for day in days.prefix(10) {
            check(monthly.canRecord(on: day), "月10回すべて報告できる")
            monthly.logs[dayKey(day)] = .init(done: true)
            check(!monthly.canRecord(on: day), "同じ日の二重報告を表示しない")
        }
        check(monthly.periodDone(on: first) == 10, "10回達成")
        check(!monthly.canRecord(on: days[10]), "達成後は報告を求めない")
        check(!monthly.asks(on: days[13]), "達成後は通知を予約しない")
        check(monthly.canRecord(on: date(2027, 3, 1)), "新しい月は報告できる")
        check(!monthly.asks(on: date(2027, 3, 1)), "月曜は通知しない")
        monthly.logs[dayKey(days[2])] = nil
        check(monthly.canRecord(on: days[2]), "取り消した分は報告し直せる")
        check(!monthly.canRecord(on: date(2027, 1, 31)), "開始日前は報告しない")
        check(!monthly.canRecord(on: date(2028, 1, 1)), "終了日以後は報告しない")

        let week = Goal(year: 2027, title: "本", emoji: "📖",
                        segments: [.init(start: first, pace: Pace(days: [2, 4]))])
        check(week.canRecord(on: first) && week.asks(on: first), "決めた月曜だけ報告・通知")
        check(!week.canRecord(on: days[1]) && !week.asks(on: days[1]), "火曜は対象外")
        check(week.canRecord(on: days[2]) && week.asks(on: days[2]), "水曜も対象")
        let flexible = Goal(year: 2027, title: "散歩", emoji: "🏃",
                            segments: [.init(start: first, pace: Pace(times: 3, period: .week))])
        check(flexible.canRecord(on: days[1]) && flexible.asks(on: days[1]), "自由な週の目標は従来どおり")
        var missed = Goal(year: 2027, title: "掃除", emoji: "🧹",
                          segments: [.init(start: first, pace: Pace(times: 2, period: .month))])
        check(missed.forgotten(now: date(2027, 2, 9)) == [date(2027, 2, 7)], "答え忘れは通知日だけ")
        missed.logs[dayKey(days[5])] = .init(done: false)
        check(missed.periodDone(on: first) == 0 && !missed.canRecord(on: days[5]), "できなかった回答は数を増やさず同日は再質問しない")
        print("月・週の報告と通知の回帰テスト: PASS")
    }
}
