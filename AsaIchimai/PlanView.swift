import SwiftUI

/// 1年の目標をまとめて組み立てる。選ぶ → ペースを決める、の2段階。
struct PlanView: View {
    private struct Draft: Identifiable {
        var id: String { title }
        var emoji: String
        var title: String
        var pace: Pace
        var time: Int?
        var span: Span?
    }

    private static let ideas: [Draft] = [
        ("🏃", "運動する", 3, Pace.Period.week), ("🥗", "食事をととのえる", 5, .week), ("💰", "貯金する", 1, .month),
        ("🌙", "早寝早起き", 5, .week), ("📖", "本を読む", 3, .week), ("✏️", "勉強する", 3, .week),
        ("🎧", "語学を学ぶ", 3, .week), ("🧹", "部屋を片付ける", 1, .week), ("📵", "スマホを減らす", 5, .week),
        ("🍳", "自炊する", 3, .week), ("👪", "大切な人と過ごす", 2, .month), ("🎨", "趣味を楽しむ", 1, .week),
    ].map { Draft(emoji: $0.0, title: $0.1, pace: Pace(times: $0.2, period: $0.3)) }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: [Draft] = []
    @State private var custom = ""
    @State private var customEmoji = "🌟"
    @State private var pacing = false
    @State private var start = Self.defaultStart
    @State private var notify = true
    @State private var finishing = false
    @State private var quickChoice: StarterGoal?
    @State private var quickNotify = false
    @State private var scroll = ScrollPosition(edge: .top)

    /// 12月に組み立てるなら元日から、ほかの月はきょうから。
    private static var defaultStart: Date {
        let choices = startChoices(from: .now)
        return (choices.first { $0.name == "元日" } ?? choices[0]).day
    }

    var body: some View {
        NavigationStack {
            steps
                .toolbar {
                    if pacing {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("目標を選び直す", systemImage: "chevron.left") { go(pacing: false) }
                        }
                    }
                }
                .toolbarBackground(.hidden, for: .navigationBar)
                .navigationBarTitleDisplayMode(.inline)
        }
        .tint(.white)
        .presentationDragIndicator(.visible)
        .onAppear {
            store.covered = true
            if !store.goals.isEmpty { notify = store.settings.notify }
        }
        .onDisappear { store.covered = false }
        .interactiveDismissDisabled(finishing)
        .disabled(finishing)
    }

    private var steps: some View {
        ZStack {
            Scenery(flowers: picked.count * 6)
            ScrollView {
                VStack(spacing: 20) {
                    Text(pacing ? "ペースを決めよう" : "どんな1年にする？")
                        .font(.system(.title, design: .rounded, weight: .bold)).padding(.top, pacing ? 0 : 20)
                    if pacing { paceStep } else { pickStep }
                }
                .padding().padding(.bottom, 90)
            }
            .scrollIndicators(.hidden)
            .scrollPosition($scroll)
        }
        .foregroundStyle(.white)
        .safeAreaInset(edge: .bottom) {
            if !picked.isEmpty || quickChoice != nil {
                nextButton.transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .sensoryFeedback(.selection, trigger: picked.count)
        .onChange(of: custom) { _, text in
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { quickChoice = nil }
        }
    }

    /// 選んだ目標もペースも残したまま、前後の段階へ移る。
    private func go(pacing next: Bool) {
        withAnimation(.spring(duration: 0.5)) { pacing = next }
        scroll.scrollTo(edge: .top)
    }

    private var pickStep: some View {
        VStack(spacing: 16) {
            if store.goals.isEmpty, picked.isEmpty, customTitle.isEmpty { starterSection }
            Text("自分で決める目標は、3つくらいまでが続けやすい数です。").font(.subheadline)
            HStack(spacing: 10) {
                HStack(spacing: 10) {
                    IconButton(emoji: $customEmoji)
                    TextField("自分で書く", text: $custom, prompt: Text("自分で書く").foregroundStyle(.white.opacity(0.75)))
                        .submitLabel(.done).onSubmit(addCustom).frame(minHeight: 56)
                }
                .padding(.leading, 8).padding(.trailing, 14).glass(20)
                addButton
            }
            LazyVGrid(columns: [GridItem(), GridItem()], spacing: 12) {
                ForEach(picked.filter { p in !Self.ideas.contains { $0.id == p.id } } + Self.ideas) { idea in chip(idea) }
            }
        }
        .transition(.move(edge: .leading).combined(with: .opacity))
    }

    /// 初回だけ、具体的な一つの行動を今日から30日始められる。
    private var starterSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("まずは、小さな決意をひとつ").font(.headline).accessibilityAddTraits(.isHeader)
            Text("週3回・30日。できた日に光をともそう。").font(.subheadline).opacity(0.85)
            ForEach(StarterGoal.choices) { idea in
                let selected = quickChoice?.id == idea.id
                Button {
                    withAnimation(.snappy) { quickChoice = selected ? nil : idea }
                } label: {
                    HStack(spacing: 12) {
                        GoalIcon(emoji: idea.emoji, size: 32)
                        Text(idea.title).font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.title2)
                            .accessibilityHidden(true)
                    }
                    .padding(12).frame(minHeight: 44).glass(20, interactive: true)
                    .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white, lineWidth: selected ? 2 : 0) }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
            if let idea = quickChoice {
                Toggle("アプリ全体の通知を使う", isOn: $quickNotify.animation())
                    .tint(.coral).frame(minHeight: 44)
                Text("通知はあとから設定で変えられます。").font(.caption).opacity(0.85)
                Button("ペースや日付を自分で決める") {
                    picked = [Draft(emoji: idea.emoji, title: idea.title, pace: idea.pace, span: idea.span)]
                    start = cal.startOfDay(for: .now)
                    notify = quickNotify
                    quickChoice = nil
                    go(pacing: true)
                }
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            }
        }
        .padding(18).glass()
    }

    /// 書く前は枠だけ、書いたら白く塗って、押せることを示す。
    private var addButton: some View {
        let ready = !customTitle.isEmpty
        return Button(action: addCustom) {
            Label("足す", systemImage: "plus").font(.headline)
                .foregroundStyle(ready ? Color(red: 0.75, green: 0.12, blue: 0.2) : .white)
                .padding(.horizontal, 20).frame(minHeight: 56)
                .background(.white.opacity(ready ? 1 : 0.16), in: .rect(cornerRadius: 20))
                .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white.opacity(0.7), lineWidth: 1.5) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain).disabled(!ready).fixedSize()
        .animation(.snappy, value: ready)
    }

    private func chip(_ idea: Draft) -> some View {
        let on = picked.contains { $0.id == idea.id }
        return Button {
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) {
                quickChoice = nil
                if on { picked.removeAll { $0.id == idea.id } } else { picked.append(idea) }
            }
        } label: {
            VStack(spacing: 6) {
                GoalIcon(emoji: picked.first { $0.id == idea.id }?.emoji ?? idea.emoji, size: 38).scaleEffect(on ? 1.2 : 1)
                Text(idea.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 104).glass(22, interactive: true)
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white, lineWidth: on ? 3 : 0) }
            .overlay(alignment: .topTrailing) {
                if on { Image(systemName: "checkmark.circle.fill").padding(10).transition(.scale) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var paceStep: some View {
        VStack(spacing: 14) {
            ForEach($picked) { $draft in
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        IconButton(emoji: $draft.emoji)
                        Text(draft.title).font(.headline)
                    }
                    PacePicker(pace: $draft.pace)
                    SpanPicker(span: $draft.span, start: start)
                    if notify {
                        TimeField(time: Binding(get: { draft.time ?? store.settings.hour * 60 + store.settings.minute }, set: { draft.time = $0 }))
                    }
                }
                .padding(18).glass()
            }
            VStack(spacing: 14) {
                StartPicker(day: $start)
                Toggle("アプリ全体の通知を使う", isOn: $notify.animation()).frame(minHeight: 44)
                Text("この設定はすべての目標に適用されます。あとから変更できます。")
                    .font(.caption).opacity(0.85)
            }
            .tint(.coral)
            .padding(18).glass()
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private var nextButton: some View {
        Button {
            if let quickChoice, !pacing { finishQuick(quickChoice) }
            else if pacing { finish() } else {
                addCustom() // 「足す」の押し忘れで、書いた目標が抜けないように
                go(pacing: true)
            }
        } label: {
            Text(quickChoice != nil && !pacing ? "きょうから30日、始める" : pacing ? "これで始める" : "つぎへ（\(picked.count)）")
                .frame(maxWidth: .infinity)
        }
        .mainButton().disabled(finishing)
        .padding(.horizontal).padding(.bottom, 8)
    }

    private var customTitle: String { custom.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func addCustom() {
        guard !customTitle.isEmpty, !picked.contains(where: { $0.id == customTitle }) else { return }
        quickChoice = nil
        withAnimation(.spring) { picked.append(Draft(emoji: customEmoji, title: customTitle, pace: Pace(times: 3, period: .week))) }
        custom = ""
        customEmoji = "🌟"
    }

    private func finishQuick(_ idea: StarterGoal) {
        register([idea.makeGoal()], wantsNotifications: quickNotify)
    }

    private func finish() {
        let year = Goal.year(startingOn: start)
        let goals = picked.map { Goal(year: year, title: $0.title, emoji: $0.emoji, segments: [.init(start: start, pace: $0.pace)], time: $0.time, span: $0.span) }
        register(goals, wantsNotifications: notify)
    }

    private func register(_ goals: [Goal], wantsNotifications: Bool) {
        // 許可待ちに登録画面を閉じたり、目標・設定を変更したりしない。
        guard !finishing else { return }
        finishing = true
        Task {
            let allowed: Bool
            if wantsNotifications, !store.isDemo { allowed = await Reminder.requestPermission() }
            else { allowed = wantsNotifications }
            // 目標が保存されるまでは、現在の通知設定にも通知センターにも触れない。
            let saved = store.add(goals, scheduleNotifications: false)
            if let value = RegistrationNotification.preference(saved: saved, requested: wantsNotifications, allowed: allowed) {
                store.settings.notify = value
                store.reschedule()
                dismiss()
            } else {
                finishing = false
            }
        }
    }
}

struct PacePicker: View {
    @Binding var pace: Pace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Picker("期間", selection: Binding(get: { pace.period }, set: { new in
                    var next = Pace(times: pace.times, period: new)
                    next.times = min(next.times, next.limit)
                    pace = next
                })) {
                    Text("週").tag(Pace.Period.week)
                    Text("月").tag(Pace.Period.month)
                }
                .pickerStyle(.segmented).frame(width: 110)
                Spacer()
                Text(pace.label).font(.system(.title3, design: .rounded, weight: .bold)).contentTransition(.numericText())
                    .lineLimit(1).minimumScaleFactor(0.6)
                if pace.days == nil {
                    Stepper("回数", value: $pace.times.animation(), in: 1...pace.limit).labelsHidden()
                }
            }
            if pace.period == .week {
                HStack(spacing: 4) {
                    ForEach(Pace.weekdays, id: \.id) { day in
                        Toggle(isOn: isOn(day.id)) { Text(day.name) }
                            .accessibilityLabel("\(day.name)曜日")
                    }
                }
                .toggleStyle(DayToggle())
                Text(pace.days == nil ? "曜日を選ぶと、その日だけ聞きます。選ばなければ、どの日でもOK。" : "選んだ曜日だけ「やった？」と聞きます。")
                    .font(.caption).opacity(0.85)
            }
        }
    }

    private func isOn(_ day: Int) -> Binding<Bool> {
        Binding(get: { pace.days?.contains(day) ?? false }, set: { on in
            var days = Set(pace.days ?? [])
            if on { days.insert(day) } else { days.remove(day) }
            withAnimation(.snappy) { pace = Pace(days: days) }
        })
    }
}

/// 目標の期間。最後の日も見せる。
struct SpanPicker: View {
    @Binding var span: Span?
    var start: Date
    private var year: Int { Goal.year(startingOn: start) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("期間")
                Spacer()
                Text("\(cal.date(byAdding: .day, value: -1, to: Span.end(span, from: start, year: year))!.formatted(.dateTime.month().day().locale(cal.locale!)))まで")
                    .font(.subheadline).monospacedDigit().opacity(0.85)
            }
            Picker("期間", selection: $span) {
                ForEach([Span.days30, .months3, nil], id: \.self) { choice in
                    // もう過ぎている期間は選べない
                    if Span.end(choice, from: start, year: year) > .now { Text(Span.name(choice, from: start)).tag(choice) }
                }
            }
            .pickerStyle(.segmented)
        }
    }
}

/// 始める日。よく使う日はボタンで、ほかの日はカレンダーで選ぶ。
struct StartPicker: View {
    @Binding var day: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("いつから始める？").font(.headline)
            HStack(spacing: 8) {
                ForEach(startChoices(from: .now), id: \.name) { choice in
                    let on = cal.isDate(day, inSameDayAs: choice.day)
                    Button { withAnimation(.snappy) { day = choice.day } } label: {
                        VStack(spacing: 2) {
                            Text(choice.name).font(.subheadline.bold())
                            Text(choice.day, format: .dateTime.month(.defaultDigits).day().locale(cal.locale!)).font(.caption2).opacity(0.8)
                        }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? Color(red: 0.75, green: 0.12, blue: 0.2) : .white)
                        .frame(maxWidth: .infinity).frame(height: 52)
                        .background(.white.opacity(on ? 1 : 0.12), in: .rect(cornerRadius: 16))
                        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white.opacity(0.5)) }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            DatePicker("ほかの日", selection: Binding(get: { day }, set: { day = cal.startOfDay(for: $0) }),
                       in: cal.startOfDay(for: .now)..., displayedComponents: .date)
                .environment(\.locale, cal.locale!).environment(\.calendar, cal)
                .frame(minHeight: 44)
        }
    }
}

/// 曜日の丸いボタン。選ぶ前も、押せると分かるように枠を付ける。
private struct DayToggle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            configuration.label.font(.subheadline.bold())
                .foregroundStyle(configuration.isOn ? Color(red: 0.75, green: 0.12, blue: 0.2) : .white)
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(.white.opacity(configuration.isOn ? 1 : 0.12), in: .circle)
                .overlay { Circle().strokeBorder(.white.opacity(0.5)) }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// 時刻の入力。0時からの分で扱う。
struct TimeField: View {
    var title = "通知の時刻"
    @Binding var time: Int

    var body: some View {
        DatePicker(title, selection: Binding(
            get: { cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: time / 60, minute: time % 60))! },
            set: { time = cal.component(.hour, from: $0) * 60 + cal.component(.minute, from: $0) }),
            displayedComponents: .hourAndMinute)
            .frame(minHeight: 44)
    }
}
