import SwiftUI

/// いま続けている目標だけを並べる。右のボタンで、その場で答えられる。
struct TodayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var burst = Date.distantPast
    @State private var doneTick = 0
    @State private var flights: [Flight] = []
    @State private var buddyPlace = Place()
    /// 光が届くまで見せておく、答える前のキャラの姿。
    @State private var before: (growth: Growth, happy: Bool)?
    /// いま答えた「答え忘れ」。取り消せるように、画面を離れるまで残す。
    @State private var late: [Goal.ID: Set<Date>] = [:]
    @State private var planning = false
    @State private var reviewing: Date?

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                ForEach(store.toCelebrate) { finish($0) }
                if let month = store.monthToReview {
                    Button { reviewing = month } label: {
                        Label("\(cal.component(.month, from: month))月のふりかえりができました", systemImage: "photo.on.rectangle.angled").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass(.regular.tint(.black.opacity(0.25)))).controlSize(.large).font(.headline)
                }
                if store.active.isEmpty {
                    welcome
                    ForEach(lateDays, id: \.self) { lateSection($0) }
                } else {
                    let late = lateDays
                    if !late.isEmpty { dayTitle("きょう", .now) }
                    ForEach(store.active) { goal in
                        TodayRow(goal: goal, undo: { undo(goal, .now) }) { answer(goal, .now, $0, $1) }
                    }
                    ForEach(late, id: \.self) { lateSection($0) }
                    if store.active.allSatisfy({ $0.start > .now }) {
                        Button("きょうから始める") { withAnimation { store.startToday() } }.mainButton().padding(.top, 10)
                    }
                }
            }
            .padding()
        }
        .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
        .background { Scenery(flowers: store.flowers, paused: store.covered || store.guiding) }
        .foregroundStyle(.white)
        .overlay {
            if burst != .distantPast {
                GeometryReader { geo in
                    let corner = geo.frame(in: .global).origin
                    Petals(start: burst, count: 50, from: buddyPlace.point.map { CGPoint(x: $0.x - corner.x, y: $0.y - corner.y) })
                }
                .ignoresSafeArea()
            }
        }
        .overlay { if !flights.isEmpty { Flights(flights: flights, target: buddyPlace) { _ in land() } ended: { id in flights.removeAll { $0.id == id } } } }
        .sensoryFeedback(.success, trigger: doneTick)
        .sensoryFeedback(.impact(weight: .medium), trigger: burst)
        .onChange(of: store.growth.empty) { old, new in if old, !new { awaken() } }
        .onChange(of: phase) { _, new in if new == .background { late = [:] } }
        .sheet(isPresented: $planning) { PlanView() }
        .sheet(isPresented: Binding(get: { reviewing != nil }, set: { if !$0 { reviewing = nil } })) {
            if let reviewing { MonthView(month: reviewing) }
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date.now, format: .dateTime.month().day().weekday().locale(cal.locale!))
                    .font(.subheadline.weight(.medium)).opacity(0.85)
                Text(headline).font(.system(.title, design: .rounded, weight: .bold))
            }
            Spacer()
            let face = before ?? face
            BuddyView(growth: face.growth, happy: face.happy, size: 96, lit: burst).tracked(buddyPlace)
        }
        .padding(.bottom, 10)
    }

    private var face: (growth: Growth, happy: Bool) { (store.growth, store.toAsk.isEmpty && !store.active.isEmpty) }

    private var headline: String {
        if store.active.isEmpty { return store.goals.isEmpty ? "はじめまして" : "つぎは、なにをする？" }
        if let start = store.active.map(\.start).min(), start > .now { return "はじまりまで、あと\(max(daysBetween(.now, start), 1))日" }
        return store.toAsk.isEmpty ? "きょうも、おつかれさま" : "きょうは、できた？"
    }

    private var welcome: some View {
        VStack(spacing: 16) {
            if store.goals.isEmpty {
                VStack(spacing: 6) {
                    Text("君の決意").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    Text("できた日に、光がともる。").font(.system(.headline, design: .rounded))
                }
                .padding(.bottom, 8)
            }
            Text("続けたいことを、\nここから組み立てよう").font(.system(.title2, design: .rounded, weight: .bold))
            Text("目標を選んで、ペースと始める日を決めるだけです。").font(.subheadline)
            Button("目標を組み立てる") { planning = true }.mainButton()
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(28).glass(30)
        .padding(.top, store.toCelebrate.isEmpty ? 120 : 0)
    }

    /// 期間が終わった目標の結果と、つぎの一歩。
    private func finish(_ goal: Goal) -> some View {
        let name = Span.name(goal.span, from: goal.start)
        return VStack(spacing: 12) {
            BuddyView(growth: store.growth, happy: true, size: 120).padding(.vertical, 8)
            Text("「\(goal.title)」\(goal.span?.rawValue ?? "この1年")、おつかれさま").font(.system(.title3, design: .rounded, weight: .bold))
            Text(goal.yearRate, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 48, weight: .bold, design: .rounded)).monospacedDigit()
            Text(goal.doneCount > goal.yearTarget ? "目標の\(goal.yearTarget)回をこえて、\(goal.doneCount)回できました。"
                 : "\(goal.yearTarget)回のうち、\(goal.doneCount)回できました。").font(.subheadline)
            if goal.yearRate >= 0.8 { Text(store.buddy.fulfilled).font(.subheadline.weight(.semibold)) }
            Button("もう一度、\(name)") { withAnimation(.spring) { store.again(goal.id, span: goal.span) } }.mainButton().padding(.top, 6)
            HStack {
                if goal.span != nil {
                    Button("\(Span.name(nil, from: .now))続ける") { withAnimation(.spring) { store.again(goal.id, span: nil) } }
                }
                Button("これでおわり") { withAnimation(.spring) { store.close(goal.id) } }
            }
            .buttonStyle(.glass)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(24).glass(30)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func isLate(_ goal: Goal, _ day: Date) -> Bool {
        goal.forgotten().contains(day) || late[goal.id]?.contains(day) == true
    }

    /// 答え忘れのある日(新しい順)。終わったばかりの目標も、最後の数日は答えられる。
    private var lateDays: [Date] {
        (1...2).map { cal.date(byAdding: .day, value: -$0, to: cal.startOfDay(for: .now))! }
            .filter { day in (store.active + store.toCelebrate).contains { isLate($0, day) } }
    }

    private func dayTitle(_ name: String, _ day: Date) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(name).font(.system(.headline, design: .rounded, weight: .bold))
            Text(day, format: .dateTime.month().day().weekday().locale(cal.locale!)).font(.caption).opacity(0.85)
            Spacer()
        }
        .padding(.horizontal, 6).padding(.top, 6)
        .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private func lateSection(_ day: Date) -> some View {
        let ago = daysBetween(day, .now), items = (store.active + store.toCelebrate).filter { isLate($0, day) }
        let name = ago == 1 ? "きのう" : "おととい"
        VStack(spacing: 8) {
            dayTitle(name, day)
            VStack(spacing: 4) {
                ForEach(items) { goal in
                    HStack(spacing: 12) {
                        GoalIcon(emoji: goal.emoji, size: 24)
                        Text(goal.title).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Spacer(minLength: 0)
                        AnswerButtons(title: "\(name)、\(goal.title)", log: goal.logs[dayKey(day)], asking: true, size: 44,
                                      undo: { undo(goal, day) }) { answer(goal, day, $0, $1) }
                    }
                    .padding(.vertical, 4)
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 8).glass()
        }
        .transition(.opacity)
    }

    private func answer(_ goal: Goal, _ day: Date, _ done: Bool, _ from: CGPoint?) {
        if done, before == nil { before = face }
        let saved = withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
            let saved = store.answer(goal.id, done: done, key: dayKey(day))
            if saved, !cal.isDateInToday(day) { late[goal.id, default: []].insert(day) }
            return saved
        }
        guard saved else { before = nil; return }
        guard done else { return }
        doneTick += 1
        guard !reduceMotion, let from else { return land() }
        flights.append(Flight(from: from))
    }

    /// 光がキャラに入った。ここで姿を変え、花びらを散らす。
    private func land() { burst = .now; before = nil }

    /// はじめて目標を決めた。画面が戻ってから、片目や明かりを入れる。
    private func awaken() {
        before = (Growth(empty: true), false)
        Task {
            try? await Task.sleep(for: .seconds(1.4))
            doneTick += 1
            land()
        }
    }

    private func undo(_ goal: Goal, _ day: Date) {
        withAnimation(.spring(duration: 0.4)) {
            store.undo(goal.id, key: dayKey(day))
        }
    }
}

private struct TodayRow: View {
    let goal: Goal
    let undo: () -> Void
    let answer: (Bool, CGPoint?) -> Void

    private var log: Goal.Log? { goal.logs[dayKey(.now)] }
    private var asking: Bool { goal.canRecord(on: .now) }

    private var note: String {
        if goal.start > .now { return "\(goal.start.formatted(.dateTime.month().day().locale(cal.locale!)))から・\(goal.pace.label)" }
        let done = goal.periodDone(on: .now), unit = goal.pace.period == .week ? "今週" : "今月"
        let left = daysBetween(.now, goal.end)
        let rest = goal.span == nil ? "" : left == 1 ? "・きょうまで" : "・あと\(left)日"
        return done >= goal.pace.times ? "\(unit)は達成\(rest)" : "\(unit) \(done) / \(goal.pace.times)回\(rest)"
    }

    var body: some View {
        HStack(spacing: 14) {
            GoalIcon(emoji: goal.emoji)
            VStack(alignment: .leading, spacing: 3) {
                Text(goal.title).font(.headline).lineLimit(2)
                Text(note).font(.subheadline).monospacedDigit().opacity(0.85).contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            AnswerButtons(title: goal.title, log: log, asking: asking, undo: undo, answer: answer)
        }
        .padding(.horizontal, 18).padding(.vertical, 14).frame(minHeight: 82)
        .glass()
        .opacity(log != nil || asking ? 1 : 0.75)
    }
}

/// 「できなかった」と「できた」。答えたあとは、押すと取り消せる印になる。
private struct AnswerButtons: View {
    let title: String
    let log: Goal.Log?
    let asking: Bool
    var size = 48.0
    let undo: () -> Void
    /// 2つめは、押したボタンの場所。光がそこから飛ぶ。
    let answer: (Bool, CGPoint?) -> Void
    @State private var place = Place()

    var body: some View {
        Group {
            if let log {
                Button(action: undo) {
                    Image(systemName: log.done ? "checkmark.circle.fill" : "minus.circle.fill")
                        .font(.system(size: size * 0.92)).symbolRenderingMode(.palette)
                        .foregroundStyle(.white, log.done ? Color(red: 0.86, green: 0.13, blue: 0.2) : .white.opacity(0.3))
                        .frame(width: size, height: size).contentShape(.rect)
                }
                .accessibilityLabel("\(title)、\(log.done ? "できた" : "できなかった")。取り消す")
                .transition(.scale.combined(with: .opacity))
            } else if asking {
                HStack(spacing: 8) {
                    circle("xmark", "できなかった", strong: false) { answer(false, nil) }
                    circle("checkmark", "できた", strong: true) { answer(true, place.point) }.tracked(place)
                }
            }
        }
        .buttonStyle(.plain)
    }

    /// 押す前は枠だけ。塗りつぶしは、答えたあとの印にだけ使う。
    private func circle(_ icon: String, _ label: String, strong: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: size * 0.36, weight: .bold)).frame(width: size, height: size)
                .foregroundStyle(.white.opacity(strong ? 1 : 0.65))
                .background(.white.opacity(strong ? 0.16 : 0), in: .circle)
                .overlay { Circle().strokeBorder(.white.opacity(strong ? 0.95 : 0.35), lineWidth: strong ? 2 : 1) }.contentShape(.circle)
        }
        .accessibilityLabel("\(title)、\(label)")
        // チェックの絵は、自動で「選択中」と読まれてしまう
        .accessibilityRemoveTraits(.isSelected)
    }
}
