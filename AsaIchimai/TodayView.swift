import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var burst = Date.distantPast
    @State private var doneTick = 0
    @State private var missed: (id: Goal.ID, key: String)?
    @State private var planning = false
    @State private var showingCard = false

    var body: some View {
        let asking = store.toAsk
        VStack(spacing: 16) {
            header(asking)
            Spacer(minLength: 0)
            if let missed {
                reasonPicker(missed.id, missed.key)
            } else if let goal = asking.first {
                ZStack {
                    ForEach(Array(asking.prefix(3).enumerated().reversed()), id: \.element.id) { depth, item in
                        CheckCard(goal: item, isTop: depth == 0) { answer(item, $0) }
                            .scaleEffect(1 - 0.06 * Double(depth))
                            .offset(y: 18 * Double(depth))
                            .opacity(1 - 0.3 * Double(depth))
                    }
                }
                .animation(.spring(duration: 0.45, bounce: 0.3), value: goal.id)
                answerButtons(goal)
            } else {
                resting
            }
            Spacer(minLength: 0)
            footer
        }
        .padding()
        .overlay { if burst != .distantPast { Petals(start: burst).ignoresSafeArea() } }
        .sensoryFeedback(.success, trigger: doneTick)
        .sheet(isPresented: $planning) { PlanView() }
        .sheet(isPresented: $showingCard) { MorningCardView() }
    }

    private func header(_ asking: [Goal]) -> some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Date.now, format: .dateTime.month().day().weekday().locale(cal.locale!))
                    .font(.subheadline.weight(.medium)).opacity(0.85)
                Text(store.active.isEmpty ? "はじめまして" : asking.isEmpty ? "きょうも、おつかれさま" : "きょうは、できた？")
                    .font(.system(.title, design: .rounded, weight: .bold))
            }
            Spacer()
            Mebae(happy: asking.isEmpty && !store.active.isEmpty, size: 84)
        }
    }

    private func answerButtons(_ goal: Goal) -> some View {
        HStack(spacing: 44) {
            round("xmark", "できなかった", .white.opacity(0.25)) { answer(goal, false) }
            round("checkmark", "できた", Color(red: 1, green: 0.5, blue: 0.45)) { answer(goal, true) }
        }
        .padding(.top, 36)
    }

    private func round(_ icon: String, _ label: String, _ fill: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon).font(.title.bold())
                    .frame(width: 72, height: 72).background(fill, in: .circle)
                    .overlay { Circle().strokeBorder(.white.opacity(0.4)) }
                Text(label).font(.footnote.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4).background(.black.opacity(0.28), in: .capsule)
            }
        }
        .buttonStyle(Pressable())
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
                        Text(reason.rawValue).fontWeight(.semibold).frame(maxWidth: .infinity, minHeight: 50).glass(16)
                    }
                    .buttonStyle(Pressable())
                }
            }
            Button("答えずに進む", action: close).font(.footnote).frame(minHeight: 44)
        }
        .padding(22).glass(30)
        .transition(.scale(scale: 0.9).combined(with: .opacity))
    }

    @ViewBuilder private var resting: some View {
        VStack(spacing: 16) {
            if store.active.isEmpty {
                Text("新しい1年を、\nここから組み立てよう").font(.system(.title2, design: .rounded, weight: .bold))
                Text("目標を選んで、ペースを決めるだけです。").font(.subheadline)
                primary("目標を組み立てる") { planning = true }
            } else if store.active.allSatisfy({ $0.start > .now }) {
                let start = store.active.map(\.start).min()!
                Text("はじまりまで あと\(max(daysBetween(.now, start), 1))日").font(.system(.title2, design: .rounded, weight: .bold))
                Text("待ちきれなければ、きょうから数えられます。").font(.subheadline)
                primary("きょうから始める") { withAnimation { store.startToday() } }
            } else {
                Text("きょうの報告は、おしまい").font(.system(.title2, design: .rounded, weight: .bold))
                Text("この景色には、花が \(store.flowers) 本咲いています。").font(.subheadline)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(28).glass(30)
    }

    private func primary(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).primaryLabel() }.buttonStyle(Pressable())
    }

    private var footer: some View {
        HStack {
            Button { showingCard = true } label: {
                Label(store.todayCard == nil ? "朝の一枚を引く" : "きょうの一枚", systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 44).glass(22)
            }
            if store.lastAnswer != nil, missed == nil {
                Button { withAnimation { store.undo() } } label: {
                    Label("ひとつ戻す", systemImage: "arrow.uturn.backward")
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 44).glass(22)
                }
            }
        }
        .buttonStyle(Pressable())
    }

    private func answer(_ goal: Goal, _ done: Bool) {
        withAnimation(.spring(duration: 0.45, bounce: 0.25)) {
            store.answer(goal.id, done: done)
            if !done { missed = (goal.id, dayKey(.now)) }
        }
        if done { burst = .now; doneTick += 1 }
    }

    private func close() { withAnimation(.spring(duration: 0.4)) { missed = nil } }
}

extension View {
    func primaryLabel() -> some View {
        font(.headline).padding(.horizontal, 28).frame(minHeight: 54)
            .background(LinearGradient(colors: [Color(red: 0.93, green: 0.40, blue: 0.42), Color(red: 0.86, green: 0.36, blue: 0.55)],
                                       startPoint: .leading, endPoint: .trailing), in: .capsule)
            .foregroundStyle(.white)
    }
}

/// 右へ送ると「できた」、左へ送ると「できなかった」。
private struct CheckCard: View {
    let goal: Goal
    let isTop: Bool
    let answer: (Bool) -> Void
    @State private var drag = CGSize.zero

    var body: some View {
        VStack(spacing: 14) {
            Text(goal.emoji).font(.system(size: 76))
                .rotationEffect(.degrees(drag.width / 12))
            Text(goal.title).font(.system(.title, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
            Text("\(goal.pace.label)・これまで\(goal.doneCount)回").font(.subheadline).opacity(0.85)
        }
        .frame(maxWidth: .infinity).frame(height: 290)
        .glass(34)
        .overlay {
            let amount = min(abs(drag.width) / 110, 1)
            Text(drag.width > 0 ? "できた！" : "できなかった")
                .font(.system(.title2, design: .rounded, weight: .heavy))
                .padding(.horizontal, 20).padding(.vertical, 10)
                .background(drag.width > 0 ? Color(red: 1, green: 0.5, blue: 0.45) : .gray, in: .capsule)
                .rotationEffect(.degrees(drag.width > 0 ? -10 : 10))
                .scaleEffect(0.7 + 0.3 * amount).opacity(amount)
                .offset(y: -110)
                .accessibilityHidden(true)
        }
        .rotationEffect(.degrees(drag.width / 22), anchor: .bottom)
        .rotation3DEffect(.degrees(drag.width / 14), axis: (x: 0, y: 1, z: 0))
        .offset(x: drag.width, y: drag.height * 0.25)
        .gesture(DragGesture()
            .onChanged { drag = $0.translation }
            .onEnded { value in
                guard abs(value.predictedEndTranslation.width) > 160 else {
                    withAnimation(.spring(duration: 0.4, bounce: 0.45)) { drag = .zero }
                    return
                }
                let done = value.predictedEndTranslation.width > 0
                withAnimation(.easeOut(duration: 0.22)) { drag.width = done ? 600 : -600 } completion: { answer(done) }
            }, isEnabled: isTop)
        .allowsHitTesting(isTop)
        .accessibilityHidden(!isTop)
        .accessibilityElement(children: .combine)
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
                        Text("花がひとつ咲きました").font(.headline).frame(height: 54)
                    } else {
                        Button { withAnimation { store.completeCard() }; burst = .now } label: { Text("できた！").primaryLabel() }
                    }
                } else {
                    Button(action: flip) { Text("めくる").primaryLabel() }
                }
            }
            .buttonStyle(Pressable())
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
