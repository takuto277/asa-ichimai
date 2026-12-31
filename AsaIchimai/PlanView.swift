import SwiftUI

/// 1年の目標をまとめて組み立てる。選ぶ → ペースを決める、の2段階。
struct PlanView: View {
    private struct Draft: Identifiable {
        var id: String { title }
        var emoji: String
        var title: String
        var pace: Pace
    }

    private static let ideas: [Draft] = [
        ("🏃", "体を動かす", 3, Pace.Period.week), ("📖", "本を読む", 3, .week), ("🎧", "語学を10分", 5, .week),
        ("🌙", "早めに寝る", 5, .week), ("🍳", "自炊する", 3, .week), ("✍️", "日記を書く", 3, .week),
        ("🧹", "1か所片付ける", 1, .week), ("💰", "家計を見直す", 1, .month), ("🎨", "作品をつくる", 1, .month),
        ("🗺️", "新しい場所へ行く", 1, .month), ("🧘", "深呼吸の時間", 7, .week), ("💌", "大切な人に連絡", 2, .month),
    ].map { Draft(emoji: $0.0, title: $0.1, pace: Pace(times: $0.2, period: $0.3)) }

    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var picked: [Draft] = []
    @State private var custom = ""
    @State private var pacing = false
    @State private var fromToday = cal.component(.month, from: .now) != 12
    @State private var notify = true

    private var today: Date { cal.startOfDay(for: .now) }
    private var isDecember: Bool { cal.component(.month, from: .now) == 12 }
    private var year: Int { cal.component(.year, from: .now) + (isDecember ? 1 : 0) }

    var body: some View {
        ZStack {
            Scenery(flowers: picked.count * 6)
            ScrollView {
                VStack(spacing: 20) {
                    Text(pacing ? "ペースを決めよう" : "どんな1年にする？")
                        .font(.system(.title, design: .rounded, weight: .bold)).padding(.top, 28)
                    if pacing { paceStep } else { pickStep }
                }
                .padding().padding(.bottom, 90)
            }
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(.white)
        .safeAreaInset(edge: .bottom) {
            if !picked.isEmpty { nextButton.transition(.move(edge: .bottom).combined(with: .opacity)) }
        }
        .sensoryFeedback(.selection, trigger: picked.count)
        .presentationDragIndicator(.visible)
        .onAppear { store.covered = true }
        .onDisappear { store.covered = false }
    }

    private var pickStep: some View {
        VStack(spacing: 16) {
            Text("3つくらいまでが、続けやすい数です。").font(.subheadline)
            HStack {
                TextField("自分で書く", text: $custom, prompt: Text("自分で書く").foregroundStyle(.white.opacity(0.75)))
                    .submitLabel(.done).onSubmit(addCustom)
                Button("足す", action: addCustom).fontWeight(.bold).frame(minWidth: 44, minHeight: 44).disabled(customTitle.isEmpty)
            }
            .padding(.horizontal, 18).padding(.vertical, 6).glass(20)
            LazyVGrid(columns: [GridItem(), GridItem()], spacing: 12) {
                ForEach(picked.filter { p in !Self.ideas.contains { $0.id == p.id } } + Self.ideas) { idea in chip(idea) }
            }
        }
        .transition(.move(edge: .leading).combined(with: .opacity))
    }

    private func chip(_ idea: Draft) -> some View {
        let on = picked.contains { $0.id == idea.id }
        return Button {
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) {
                if on { picked.removeAll { $0.id == idea.id } } else { picked.append(idea) }
            }
        } label: {
            VStack(spacing: 6) {
                Text(idea.emoji).font(.system(size: 34)).scaleEffect(on ? 1.2 : 1)
                Text(idea.title).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 96).glass(22)
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(.white, lineWidth: on ? 3 : 0) }
            .overlay(alignment: .topTrailing) {
                if on { Image(systemName: "checkmark.circle.fill").padding(10).transition(.scale) }
            }
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var paceStep: some View {
        VStack(spacing: 14) {
            ForEach($picked) { $draft in
                VStack(alignment: .leading, spacing: 12) {
                    Text("\(draft.emoji) \(draft.title)").font(.headline)
                    PacePicker(pace: $draft.pace)
                }
                .padding(18).glass()
            }
            VStack(spacing: 6) {
                if isDecember { Toggle("元日を待たず、きょうから始める", isOn: $fromToday).frame(minHeight: 44) }
                Toggle("毎日「やった？」と通知する", isOn: $notify).frame(minHeight: 44)
                if notify { TimeField() }
            }
            .tint(.coral)
            .toggleStyle(RowSwitch())
            .padding(18).glass()
        }
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    private var nextButton: some View {
        Button {
            if pacing { finish() } else { withAnimation(.spring(duration: 0.5)) { pacing = true } }
        } label: {
            Text(pacing ? "この1年を始める" : "つぎへ（\(picked.count)）")
                .frame(maxWidth: .infinity).primaryLabel()
        }
        .buttonStyle(Pressable())
        .padding(.horizontal).padding(.bottom, 8)
    }

    private var customTitle: String { custom.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func addCustom() {
        guard !customTitle.isEmpty, !picked.contains(where: { $0.id == customTitle }) else { return }
        withAnimation(.spring) { picked.append(Draft(emoji: "🌟", title: customTitle, pace: Pace(times: 3, period: .week))) }
        custom = ""
    }

    private func finish() {
        let jan1 = cal.date(from: DateComponents(year: year, month: 1, day: 1))!
        let start = fromToday ? today : jan1
        let goals = picked.map { Goal(year: year, title: $0.title, emoji: $0.emoji, segments: [.init(start: start, pace: $0.pace)]) }
        Task {
            if notify { store.settings.notify = await Reminder.requestPermission() }
            store.add(goals)
            dismiss()
        }
    }
}

struct PacePicker: View {
    @Binding var pace: Pace

    var body: some View {
        HStack {
            Picker("期間", selection: $pace.period) {
                Text("週").tag(Pace.Period.week)
                Text("月").tag(Pace.Period.month)
            }
            .pickerStyle(.segmented).frame(width: 110)
            .onChange(of: pace.period) { pace.times = min(pace.times, pace.limit) }
            Spacer()
            Text(pace.label).font(.system(.title3, design: .rounded, weight: .bold)).contentTransition(.numericText())
            Stepper("回数", value: $pace.times.animation(), in: 1...pace.limit).labelsHidden()
        }
    }
}

struct TimeField: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        DatePicker("通知の時刻", selection: Binding(
            get: { cal.date(from: DateComponents(year: 2027, month: 1, day: 1, hour: store.settings.hour, minute: store.settings.minute))! },
            set: {
                var new = store.settings
                new.hour = cal.component(.hour, from: $0)
                new.minute = cal.component(.minute, from: $0)
                store.settings = new
                Reminder.reschedule(store)
            }), displayedComponents: .hourAndMinute)
            .frame(minHeight: 44)
    }
}
