import SwiftUI

/// いま続けている目標だけを並べる。右のボタンで、その場で答えられる。
struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var burst = Date.distantPast
    @State private var doneTick = 0
    @State private var missed: (id: Goal.ID, key: String)?
    @State private var planning = false
    @State private var showingCard = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                header
                if store.active.isEmpty {
                    welcome
                } else {
                    ForEach(store.active) { goal in
                        TodayRow(goal: goal, undo: { undo(goal) }) { answer(goal, $0) }
                        if let missed, missed.id == goal.id { reasonPicker(missed.id, missed.key) }
                    }
                    if store.active.allSatisfy({ $0.start > .now }) {
                        Button("きょうから始める") { withAnimation { store.startToday() } }.mainButton().padding(.top, 10)
                    }
                }
            }
            .padding()
        }
        .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
        .background { Scenery(flowers: store.flowers, paused: store.covered) }
        .foregroundStyle(.white)
        .overlay { if burst != .distantPast { Petals(start: burst).ignoresSafeArea() } }
        .sensoryFeedback(.success, trigger: doneTick)
        .sheet(isPresented: $planning) { PlanView() }
        .sheet(isPresented: $showingCard) { MorningCardView() }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date.now, format: .dateTime.month().day().weekday().locale(cal.locale!))
                    .font(.subheadline.weight(.medium)).opacity(0.85)
                Text(headline).font(.system(.title, design: .rounded, weight: .bold))
            }
            Spacer()
            Button { showingCard = true } label: { Mebae(happy: store.toAsk.isEmpty && !store.active.isEmpty, size: 84) }
                .buttonStyle(.plain)
                .accessibilityLabel("朝の一枚を引く")
                .overlay(alignment: .bottomLeading) {
                    if store.todayCard == nil {
                        Image(systemName: "sun.max.fill").font(.caption).padding(7).glassEffect(in: .circle).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
        }
        .padding(.bottom, 10)
    }

    private var headline: String {
        if store.active.isEmpty { return "はじめまして" }
        if let start = store.active.map(\.start).min(), start > .now { return "はじまりまで、あと\(max(daysBetween(.now, start), 1))日" }
        return store.toAsk.isEmpty ? "きょうも、おつかれさま" : "きょうは、できた？"
    }

    private var welcome: some View {
        VStack(spacing: 16) {
            Text("続けたいことを、\nここから組み立てよう").font(.system(.title2, design: .rounded, weight: .bold))
            Text("目標を選んで、ペースと始める日を決めるだけです。").font(.subheadline)
            Button("目標を組み立てる") { planning = true }.mainButton()
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(28).glass(30)
        .padding(.top, 120)
    }

    private func reasonPicker(_ id: Goal.ID, _ key: String) -> some View {
        VStack(spacing: 14) {
            Text("教えてくれて、ありがとう").font(.system(.title3, design: .rounded, weight: .bold))
            Text("理由がわかると、続けやすい形に直せます。").font(.footnote).opacity(0.85)
            LazyVGrid(columns: [GridItem(), GridItem()], spacing: 10) {
                ForEach(Reason.allCases, id: \.self) { reason in
                    Button {
                        store.setReason(reason, goal: id, key: key)
                        close()
                    } label: {
                        Text(reason.rawValue).fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .buttonStyle(.bordered).tint(.white)
                }
            }
            Button("答えずに進む", action: close).font(.footnote).frame(minHeight: 44)
        }
        .padding(22).glass(30)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    private func answer(_ goal: Goal, _ done: Bool) {
        withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
            store.answer(goal.id, done: done)
            missed = done ? nil : (goal.id, dayKey(.now))
        }
        if done { burst = .now; doneTick += 1 }
    }

    private func undo(_ goal: Goal) {
        withAnimation(.spring(duration: 0.4)) {
            store.undo(goal.id)
            if missed?.id == goal.id { missed = nil }
        }
    }

    private func close() { withAnimation(.spring(duration: 0.4)) { missed = nil } }
}

private struct TodayRow: View {
    let goal: Goal
    let undo: () -> Void
    let answer: (Bool) -> Void

    private var log: Goal.Log? { goal.logs[dayKey(.now)] }
    private var asking: Bool { goal.asks(on: .now) }

    private var note: String {
        if goal.start > .now { return "\(goal.start.formatted(.dateTime.month().day().locale(cal.locale!)))から・\(goal.pace.label)" }
        let done = goal.periodDone(on: .now), unit = goal.pace.period == .week ? "今週" : "今月"
        return done >= goal.pace.times ? "\(unit)は達成" : "\(unit) \(done) / \(goal.pace.times)回"
    }

    var body: some View {
        HStack(spacing: 14) {
            Text(goal.emoji).font(.system(size: 34))
            VStack(alignment: .leading, spacing: 3) {
                Text(goal.title).font(.headline).lineLimit(2)
                Text(note).font(.subheadline).monospacedDigit().opacity(0.85).contentTransition(.numericText())
            }
            Spacer(minLength: 0)
            if let log {
                Button(action: undo) {
                    Image(systemName: log.done ? "checkmark.circle.fill" : "minus.circle.fill")
                        .font(.system(size: 36)).symbolRenderingMode(.palette)
                        .foregroundStyle(log.done ? Color(red: 0.75, green: 0.12, blue: 0.2) : .white, .white.opacity(log.done ? 1 : 0.3))
                        .frame(width: 52, height: 52).contentShape(.rect)
                }
                .accessibilityLabel(log.done ? "できた。取り消す" : "できなかった。取り消す")
                .transition(.scale.combined(with: .opacity))
            } else if asking {
                HStack(spacing: 8) {
                    circle("xmark", "できなかった", .black.opacity(0.25)) { answer(false) }
                    circle("checkmark", "できた", Color(red: 0.86, green: 0.13, blue: 0.2)) { answer(true) }
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 18).padding(.vertical, 14).frame(minHeight: 82)
        .glass()
        .opacity(log != nil || asking ? 1 : 0.75)
    }

    private func circle(_ icon: String, _ label: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.headline.bold()).frame(width: 48, height: 48)
                .background(color, in: .circle).overlay { Circle().strokeBorder(.white.opacity(0.35)) }.contentShape(.circle)
        }
        .accessibilityLabel("\(goal.title)、\(label)")
    }
}

struct MorningCardView: View {
    @Environment(AppStore.self) private var store
    @State private var angle = 0.0
    @State private var burst = Date.distantPast

    var body: some View {
        ZStack {
            Scenery(flowers: store.flowers)
            VStack(spacing: 28) {
                Text("朝の一枚").font(.system(.title, design: .rounded, weight: .bold))
                face.frame(width: 270, height: 350)
                    .rotation3DEffect(.degrees(angle), axis: (x: 0.1, y: 1, z: 0), perspective: 0.5)
                if let entry = store.todayCard {
                    if entry.done {
                        Text("\(store.bloom)がひとつふえました").font(.headline).frame(height: 54)
                    } else {
                        Button { withAnimation { store.completeCard() }; burst = .now } label: { Text("できた！").padding(.horizontal, 20) }.mainButton()
                    }
                } else {
                    Button(action: flip) { Text("めくる").padding(.horizontal, 20) }.mainButton()
                }
            }
            if burst != .distantPast { Petals(start: burst) }
        }
        .foregroundStyle(.white)
        .presentationDragIndicator(.visible)
        .onAppear { store.covered = true }
        .onDisappear { store.covered = false }
    }

    @ViewBuilder private var face: some View {
        if let entry = store.todayCard {
            let card = Card.all[entry.cardID % Card.all.count]
            VStack(spacing: 18) {
                Text(card.emoji).font(.system(size: 80))
                Text(card.title).font(.system(.title2, design: .rounded, weight: .bold))
                Text(card.hint).font(.callout)
            }
            .multilineTextAlignment(.center).padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity).glass(30)
        } else {
            RoundedRectangle(cornerRadius: 30)
                .fill(LinearGradient(colors: [Color(red: 1, green: 0.66, blue: 0.42), Color(red: 0.93, green: 0.42, blue: 0.52)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay { Mebae(size: 150) }
                .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.5), lineWidth: 1.5).padding(10) }
        }
    }

    private func flip() {
        withAnimation(.easeIn(duration: 0.3)) { angle = 90 } completion: {
            store.drawCard()
            angle = -90
            withAnimation(.spring(duration: 0.7, bounce: 0.4)) { angle = 0 }
        }
    }
}
