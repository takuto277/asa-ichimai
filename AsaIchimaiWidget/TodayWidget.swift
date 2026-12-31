import AppIntents
import SwiftUI
import WidgetKit

@main
struct AsaIchimaiWidgets: WidgetBundle {
    var body: some Widget { TodayWidget() }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "Today", provider: Provider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("きょうの目標")
            .description("アプリを開かずに「できた」を押せます。")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct Entry: TimelineEntry {
    var date: Date
    var goals: [Goal]
    var theme: Theme
    var buddy = Buddy.daruma

    var mascot: String { buddy.image(goals.growth(on: date).stage) }

    /// きょう聞く目標と、きょう答えた目標。
    var today: [Goal] {
        goals.filter { $0.endedOn == nil && $0.end > date && ($0.canRecord(on: date) || $0.logs[dayKey(date)] != nil) }
    }
}

struct Provider: TimelineProvider {
    private func entry(_ date: Date) -> Entry {
        #if DEBUG
        if Shared.defaults.bool(forKey: "sample") {
            var goals = sample.goals
            goals[0].logs[dayKey(date)] = .init(done: true)
            return Entry(date: date, goals: goals, theme: .auto)
        }
        #endif
        let basics: Shared.Basics? = Shared.load("settings.v1")
        return Entry(date: date, goals: (try? Shared.readGoals()) ?? [], theme: basics?.theme ?? .auto, buddy: basics?.buddy ?? .daruma)
    }

    private var sample: Entry {
        let start = cal.startOfDay(for: .now)
        let goals = [("本を読む", "📖", 5), ("体を動かす", "🏃", 3), ("早めに寝る", "🌙", 7)].map {
            Goal(year: Goal.year(startingOn: start), title: $0.0, emoji: $0.1, segments: [.init(start: start, pace: Pace(times: $0.2, period: .week))])
        }
        return Entry(date: .now, goals: goals, theme: .auto)
    }

    func placeholder(in context: Context) -> Entry { sample }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let now = entry(.now)
        completion(context.isPreview && now.today.isEmpty ? sample : now)
    }

    /// 日付が変わるときと、景色が朝夕で変わるときに描き直す。
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let today = cal.startOfDay(for: .now)
        let later = (0...2).flatMap { d in
            [0, 5, 17].map { cal.date(byAdding: DateComponents(day: d, hour: $0), to: today)! }
        }.filter { $0 > .now }
        completion(Timeline(entries: ([.now] + later).map(entry), policy: .atEnd))
    }
}

struct TodayWidgetView: View {
    var entry: Entry
    @Environment(\.widgetFamily) private var family

    private var limit: Int { family == .systemLarge ? 6 : 3 }

    /// 入りきらないときは、まだ答えていない目標を先に出す。
    private var shown: [Goal] {
        let all = entry.today, key = dayKey(entry.date)
        guard all.count > limit else { return all }
        return Array((all.filter { $0.logs[key] == nil } + all.filter { $0.logs[key] != nil }).prefix(limit))
    }

    var body: some View {
        let look = entry.theme.at(entry.date)
        Group {
            if shown.isEmpty { empty } else { list }
        }
        .foregroundStyle(.white)
        .containerBackground(for: .widget) {
            Image(look.theme.image).resizable().scaledToFill()
                .overlay(Color(red: 0.12, green: 0.02, blue: 0.13).opacity(look.dimmed ? 0.6 : 0.42))
        }
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
            if family != .systemSmall { header }
            ForEach(shown) { row($0) }
            if family != .systemMedium || shown.count < limit { Spacer(minLength: 0) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        let left = entry.today.filter { $0.logs[dayKey(entry.date)] == nil }.count
        return HStack(spacing: 6) {
            Image(entry.mascot).resizable().scaledToFit().frame(width: 24, height: 24).accessibilityHidden(true)
            Text(left == 0 ? "きょうの分、おわり" : "きょうは、できた？").font(.system(.subheadline, design: .rounded, weight: .bold))
            Spacer()
            Text(entry.date, format: .dateTime.month().day().weekday().locale(cal.locale!)).font(.caption).opacity(0.85)
        }
    }

    private func row(_ goal: Goal) -> some View {
        let key = dayKey(entry.date), log = goal.logs[key], small = family == .systemSmall
        return Button(intent: AnswerIntent(goal: goal.id, day: key, shown: goal.logState(key), revision: goal.answerRevision)) {
            HStack(spacing: small ? 6 : 10) {
                GoalIcon(emoji: goal.emoji, size: small ? 16 : 19)
                Text(goal.title).font(small ? .footnote : .subheadline).fontWeight(.semibold).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if !small {
                    Text("\(goal.pace.period == .week ? "今週" : "今月") \(goal.periodDone(on: entry.date)) / \(goal.pace.times)")
                        .font(.caption).monospacedDigit().opacity(0.85)
                }
                Image(systemName: log.map { $0.done ? "checkmark.circle.fill" : "minus.circle" } ?? "circle")
                    .font(small ? .title3 : .title2).foregroundStyle(log?.done == true ? Color(red: 1, green: 0.86, blue: 0.5) : .white)
                    .contentTransition(.symbolEffect(.replace)).widgetAccentable()
            }
            .contentShape(.rect)
            .frame(maxWidth: .infinity, maxHeight: small ? .infinity : nil)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(goal.title)、\(log.map { $0.done ? "できた" : "できなかった" } ?? "まだ")")
        .accessibilityHint(log?.done == true ? "押すと取り消します" : "押すと「できた」になります")
    }

    private var empty: some View {
        let going = entry.goals.filter { $0.endedOn == nil && $0.end > entry.date }
        let next = going.map(\.start).min()
        return VStack(spacing: 6) {
            Image(entry.mascot).resizable().scaledToFit().frame(maxHeight: 64).accessibilityHidden(true)
            Text(going.isEmpty ? "目標を決めよう" : next! > entry.date ? "\(next!.formatted(.dateTime.month().day().locale(cal.locale!)))から" : "きょうは、おやすみ")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
