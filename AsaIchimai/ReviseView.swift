import SwiftUI

/// 目標の様子と、続けやすくする見直し案。
struct ReviseView: View {
    let id: Goal.ID
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var custom: Pace?
    @State private var confirming = false

    var body: some View {
        ZStack {
            Scenery(flowers: store.flowers).overlay(Color(red: 0.05, green: 0.02, blue: 0.13).opacity(0.62)).ignoresSafeArea()
            if let goal = store.goals.first(where: { $0.id == id }) {
                ScrollView {
                    VStack(spacing: 14) {
                        light(goal)
                        summary(goal)
                        if !goal.finished() { plans(goal) }
                    }
                    .padding().padding(.top, 20)
                }
                .scrollIndicators(.hidden)
            }
        }
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
        .onAppear { store.covered = true }
        .onDisappear { store.covered = false }
    }

    /// この目標だけの光。始めた日から、期間の終わりまで。
    private func light(_ goal: Goal) -> some View {
        LightPage(style: store.light, tint: store.settings.lightColor ?? .seasons,
                  first: goal.start, end: goal.end, rate: goal.yearRate, photo: store.photo, mode: store.settings.photoMode ?? .color) { key in
            goal.logs[key].map { $0.done ? 1 : 0 }
        }
        .frame(height: 330)
    }

    private func summary(_ goal: Goal) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                GoalIcon(emoji: goal.emoji, size: 28)
                Text(goal.title).font(.system(.title2, design: .rounded, weight: .bold))
            }
            Text("\(goal.pace.label)・\(goal.doneCount) / \(goal.yearTarget)回").font(.subheadline).monospacedDigit()
            Text("\(day(goal.start))〜\(day(goal.lastDay))").font(.footnote).monospacedDigit().opacity(0.85)
            if goal.finished() {
                EmptyView()
            } else if let rate = goal.recentRate() {
                Text("最近のペースは、目標の\(rate, format: .percent.precision(.fractionLength(0)))").font(.headline).padding(.top, 6)
            } else {
                Text("2週間たつと、ペースを判定します。").font(.footnote).padding(.top, 6)
            }
        }
        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(22).glass(30)
    }

    private func day(_ date: Date) -> String { date.formatted(.dateTime.year().month().day().locale(cal.locale!)) }

    @ViewBuilder private func plans(_ goal: Goal) -> some View {
        let health = goal.health()
        if goal.logs.isEmpty, goal.segments.count == 1 {
            StartPicker(day: Binding(get: { goal.start }, set: { store.setStart(id, $0) })).padding(18).glass()
        }
        if health == .great {
            let up = Pace(times: goal.pace.times + 1, period: goal.pace.period)
            plan("arrow.up.forward", "\(up.label)に上げる", "いまの勢いなら届きそうです") { store.revise(id, pace: up) }
        }
        if health == .review || health == .slow {
            if let lighter = goal.lighterPace() {
                plan("leaf.fill", "\(lighter.label)に減らす", lighter.days == nil ? "実際にできているペースに合わせます" : "よくできている曜日を残します") { store.revise(id, pace: lighter) }
            }
            if !goal.title.hasSuffix("（1分だけ）") {
                plan("sparkle", "「1分だけ」にする", "回数はそのまま、始めるハードルを下げます") {
                    store.revise(id, pace: goal.pace, title: goal.title + "（1分だけ）")
                }
            }
            plan("hourglass", "このまま、もう2週間", "ペースは変えずに数え直します") { store.revise(id, pace: goal.pace) }
        }
        VStack(alignment: .leading, spacing: 12) {
            Label("自分で決める", systemImage: "slider.horizontal.3").font(.headline)
            PacePicker(pace: Binding(get: { custom ?? goal.pace }, set: { custom = $0 }))
            SpanPicker(span: Binding(get: { goal.span }, set: { store.setSpan(id, $0) }), start: goal.start)
            if store.settings.notify { timeField(goal) }
            if let custom, custom != goal.pace {
                Button("このペースにする") { store.revise(id, pace: custom); dismiss() }.fontWeight(.bold).frame(minHeight: 44)
            }
        }
        .padding(18).glass()
        Button { confirming = true } label: {
            Text("この目標を手放す").font(.subheadline)
        }
            .buttonStyle(.glass)
            .confirmationDialog("「\(goal.title)」を手放しますか？", isPresented: $confirming, titleVisibility: .visible) {
                Button("手放す", role: .destructive) { store.letGo(id); dismiss() }
                Button("やめる", role: .cancel) {}
            } message: { Text("増えた花や葉は残ります。目標は元に戻せません。") }
    }

    private func timeField(_ goal: Goal) -> some View {
        TimeField(time: Binding(get: { store.time(of: goal) }, set: { store.setTime(id, $0) }))
    }

    private func plan(_ icon: String, _ title: String, _ note: String, _ action: @escaping () -> Void) -> some View {
        Button { action(); dismiss() } label: {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title3).frame(width: 34)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(note).font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
            }
            .padding(18).glass(interactive: true)
        }
        .buttonStyle(.plain)
    }
}

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var denied = false

    var body: some View {
        NavigationStack {
            Form {
                Section("いっしょに続けるキャラ") {
                    HStack(spacing: 8) {
                        ForEach(Buddy.allCases, id: \.self) { choice($0) }
                    }
                    .buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 8) {
                        let growth = store.growth, now = growth.stage
                        LazyVGrid(columns: Array(repeating: GridItem(), count: 4), spacing: 10) {
                            ForEach(0...Growth.last, id: \.self) { stage in
                                VStack(spacing: 2) {
                                    Image(store.buddy.image(stage)).resizable().scaledToFit().frame(height: 56).opacity(stage <= now ? 1 : 0.45)
                                    Text(stage == 0 ? "はじめ" : stage == 1 ? "決意" : stage == Growth.last ? "やりとげた" : "光 \(Growth.steps[stage - 2])")
                                        .font(.caption2.weight(stage == now ? .bold : .regular)).foregroundStyle(stage == now ? Color.coral : .secondary)
                                }
                            }
                        }
                        .accessibilityHidden(true)
                        Text("「できた」の光を\(growth.lights)こ、ともしました。" + (growth.left.map { "あと\($0)こで育ちます。" } ?? "") + "\n" + store.buddy.growth).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Picker("背景", selection: Binding(get: { store.settings.theme ?? .auto }, set: { store.settings.theme = $0 })) {
                        ForEach(Theme.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    Picker("1年の光の形", selection: Binding(get: { store.settings.light ?? .rings }, set: { store.settings.light = $0 })) {
                        ForEach(LightStyle.allCases, id: \.self) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
                    }
                    Picker("1年の光の色", selection: Binding(get: { store.settings.lightColor ?? .seasons }, set: { store.settings.lightColor = $0 })) {
                        ForEach(LightColor.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                } footer: { Text("背景の「おまかせ」は季節で変わります。12月はクリスマス、26日から1月6日までは新年、2月までは冬、3〜5月は桜、6〜8月は夏、9〜11月は紅葉です。") }
                Section {
                    Toggle("「やった？」と通知する", isOn: Binding(get: { store.settings.notify }, set: change))
                    if store.settings.notify {
                        TimeField(title: "いつもの時刻", time: Binding(
                            get: { store.settings.hour * 60 + store.settings.minute },
                            set: {
                                var new = store.settings
                                (new.hour, new.minute) = ($0 / 60, $0 % 60)
                                store.settings = new
                                store.reschedule()
                            }))
                    }
                } footer: {
                    Text(denied ? "iPhoneの設定アプリで、このアプリの通知を許可してください。"
                                : "通知を長押しすると、アプリを開かずに答えられます。時刻は目標ごとにも決められます。「1年」で目標を開いてください。")
                }
                Section {
                    Button("使い方を見る", systemImage: "questionmark.circle") { store.startGuide(); dismiss() }
                    Link(destination: URL(string: "https://github.com/takuto277/asa-ichimai/blob/main/docs/privacy.md")!) {
                        Label("プライバシーポリシー", systemImage: "hand.raised")
                    }
                } footer: { Text("記録と写真は、このiPhoneの中だけに保存します。") }
                #if DEBUG
                Section("開発用") {
                    if store.sample == nil {
                        Button("見本モードで試す", systemImage: "slider.horizontal.3") { store.sample = Sample(); dismiss() }
                    } else {
                        Button("見本モードをやめる", systemImage: "xmark") { store.sample = nil; dismiss() }
                    }
                    Text("調子や光の数を動かして、画面の変わり方を見られます。本当の記録・設定・通知は変わりません。").font(.footnote).foregroundStyle(.secondary)
                }
                #endif
            }
            .tint(.coral)
            .navigationTitle("設定")
            .toolbar { Button("閉じる") { dismiss() } }
        }
    }

    private func choice(_ buddy: Buddy) -> some View {
        let on = store.buddy == buddy
        return Button { withAnimation(.spring) { store.settings.buddy = buddy } } label: {
            VStack(spacing: 4) {
                BuddyView(growth: store.growth, size: 74, kind: buddy)
                Text(buddy.rawValue).font(.footnote.weight(on ? .bold : .regular))
            }
            .frame(maxWidth: .infinity).padding(.vertical, 10)
            .background(on ? Color.coral.opacity(0.18) : .clear, in: .rect(cornerRadius: 18))
            .overlay { if on { RoundedRectangle(cornerRadius: 18).strokeBorder(Color.coral, lineWidth: 2) } }
            .contentShape(.rect)
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func change(_ on: Bool) {
        Task {
            let allowed = on ? await Reminder.requestPermission() : false
            denied = on && !allowed
            store.settings.notify = allowed
            store.reschedule()
        }
    }
}
