import Foundation

@main
struct StarterGoalTests {
    static func check(_ condition: @autoclosure () -> Bool, _ message: String) {
        guard condition() else { fatalError(message) }
    }

    static func main() {
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 31, hour: 14))!
        let today = cal.startOfDay(for: now)
        check(StarterGoal.choices.count == 3, "最初の小さな決意を3つにしぼる")
        check(Set(StarterGoal.choices.map(\.id)).count == 3, "選択肢のIDは一意")
        for preset in StarterGoal.choices {
            let goal = preset.makeGoal(now: now)
            check(goal.title == preset.title && goal.emoji == preset.emoji, "実行のきっかけが目標名に残る")
            check(goal.start == today && goal.year == 2027, "12月でも今日は今日から始める")
            check(goal.span == .days30 && daysBetween(goal.start, goal.end) == 30, "30日の期間")
            check(goal.pace.period == .week && goal.pace.times == 3 && goal.pace.days == nil, "どの日でも週3回")
            check(goal.canRecord(on: today) && goal.logs.isEmpty, "初日から報告できる、未達成の記録を勝手に作らない")
        }
        check(RegistrationNotification.preference(saved: false, requested: false, allowed: false) == nil, "保存失敗では既存の通知設定を変えない")
        check(RegistrationNotification.preference(saved: false, requested: true, allowed: true) == nil, "許可されても保存失敗では設定を変えない")
        check(RegistrationNotification.preference(saved: true, requested: true, allowed: true) == true, "保存成功・許可済みだけ通知を有効にする")
        check(RegistrationNotification.preference(saved: true, requested: false, allowed: true) == false, "オフを明示したら保存後に通知を無効にする")
        check(RegistrationNotification.preference(saved: true, requested: true, allowed: false) == false, "許可されなければ通知しない")
        print("初回の小さな決意と通知設定: PASS")
    }
}
