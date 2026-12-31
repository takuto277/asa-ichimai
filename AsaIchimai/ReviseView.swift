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
            Scenery(flowers: store.flowers)
            if let goal = store.goals.first(where: { $0.id == id }) {
                ScrollView {
                    VStack(spacing: 14) {
                        summary(goal)
                        plans(goal)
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

    private func summary(_ goal: Goal) -> some View {
        VStack(spacing: 8) {
            Text(goal.emoji).font(.system(size: 64))
            Text(goal.title).font(.system(.title, design: .rounded, weight: .bold))
            Text("\(goal.pace.label)・これまで\(goal.doneCount)回").font(.subheadline)
            if let rate = goal.recentRate() {
                Text("最近のペースは、目標の\(rate, format: .percent.precision(.fractionLength(0)))").font(.headline).padding(.top, 6)
            } else {
                Text("2週間たつと、ペースを判定します。").font(.footnote).padding(.top, 6)
            }
            if let reason = goal.topReason() {
                Text("できなかった理由で多いのは「\(reason.rawValue)」です。").font(.footnote)
            }
        }
        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(22).glass(30)
    }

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
            if goal.topReason() == .forgot {
                VStack(alignment: .leading) {
                    Label("思い出しやすい時刻に変える", systemImage: "bell.fill").font(.headline)
                    timeField(goal)
                }
                .padding(18).glass()
            }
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
                } footer: { Text("背景の「おまかせ」は季節で変わります。12〜2月は新年、3〜5月は桜、6〜8月は夏、9〜11月は紅葉です。") }
                Section {
                    Toggle("「やった？」と通知する", isOn: Binding(get: { store.settings.notify }, set: change))
                    if store.settings.notify {
                        TimeField(title: "いつもの時刻", time: Binding(
                            get: { store.settings.hour * 60 + store.settings.minute },
                            set: {
                                var new = store.settings
                                (new.hour, new.minute) = ($0 / 60, $0 % 60)
                                store.settings = new
                                Reminder.reschedule(store)
                            }))
                    }
                } footer: {
                    Text(denied ? "iPhoneの設定アプリで、このアプリの通知を許可してください。"
                                : "通知を長押しすると、アプリを開かずに答えられます。時刻は目標ごとにも決められます。「1年」で目標を開いてください。")
                }
            }
            .tint(.coral)
            .navigationTitle("設定")
            .toolbar { Button("閉じる") { dismiss() } }
        }
    }

    private func change(_ on: Bool) {
        Task {
            let allowed = on ? await Reminder.requestPermission() : false
            denied = on && !allowed
            store.settings.notify = allowed
            Reminder.reschedule(store)
        }
    }
}
