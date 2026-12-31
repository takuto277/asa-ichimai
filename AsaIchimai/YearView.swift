import SwiftUI

struct YearView: View {
    @Environment(AppStore.self) private var store
    @State private var planning = false
    @State private var showingSettings = false
    @State private var selected: Goal.ID?

    private var year: Int { store.active.map(\.year).min() ?? cal.component(.year, from: .now) }

    private func newYear(_ y: Int) -> Date { cal.date(from: DateComponents(year: y, month: 1, day: 1))! }
    /// 前の年のうちに始めた目標があれば、その日から描く。
    private var firstDay: Date { min(newYear(year), store.active.map(\.start).min() ?? newYear(year)) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                HStack {
                    Text(verbatim: "\(year)年").font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Spacer()
                    icon("gearshape.fill", "設定") { showingSettings = true }
                    icon("plus", "目標を足す") { planning = true }
                }
                ZStack {
                    YearRings(first: firstDay, end: newYear(year + 1), paused: store.covered, score: store.dayScore)
                    VStack(spacing: 2) {
                        Text(store.yearRate, format: .percent.precision(.fractionLength(0)))
                            .font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                        Text("年間の達成率").font(.caption)
                    }
                }
                .frame(height: 340)
                ForEach(store.needsReview) { goal in reviewBanner(goal) }
                ForEach(store.active) { goal in
                    Button { selected = goal.id } label: { GoalRow(goal: goal) }.buttonStyle(Pressable())
                }
                if !store.active.isEmpty { AdSlot() }
            }
            .padding()
        }
        .scrollIndicators(.hidden)
        .sheet(isPresented: $planning) { PlanView() }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .sheet(item: Binding(get: { selected.map(Selected.init) }, set: { selected = $0?.id })) { ReviseView(id: $0.id) }
    }

    private struct Selected: Identifiable { var id: Goal.ID }

    private func icon(_ name: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: name).font(.headline).frame(width: 44, height: 44).glass(22) }
            .buttonStyle(Pressable()).accessibilityLabel(label)
    }

    private func reviewBanner(_ goal: Goal) -> some View {
        Button { selected = goal.id } label: {
            HStack(spacing: 14) {
                Mebae(happy: goal.health() == .great, size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    Text(goal.health() == .great ? "「\(goal.title)」、絶好調です" : "「\(goal.title)」、形を変えてみない？").font(.headline)
                    Text(goal.health() == .great ? "ペースを上げる案があります" : "続けやすくする案を用意しました").font(.footnote).opacity(0.85)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.bold())
            }
            .padding(14)
            .background(Color(red: 0.86, green: 0.36, blue: 0.5).opacity(0.75), in: .rect(cornerRadius: 24))
        }
        .buttonStyle(Pressable())
    }
}

private struct GoalRow: View {
    let goal: Goal
    @State private var shown = 0.0

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().stroke(.white.opacity(0.2), lineWidth: 6)
                Circle().trim(from: 0, to: shown)
                    .stroke(goal.health().color, style: .init(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
                Text(goal.emoji).font(.title2)
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(goal.title).font(.headline)
                Text("\(goal.pace.label)・\(goal.doneCount) / \(goal.yearTarget)回").font(.subheadline).monospacedDigit().opacity(0.85)
            }
            Spacer(minLength: 0)
            Text(goal.health().label).font(.caption.bold())
                .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.25), in: .capsule)
        }
        .padding(16).glass()
        .onAppear { withAnimation(.spring(duration: 1.1).delay(0.2)) { shown = goal.yearRate } }
        .onChange(of: goal.yearRate) { _, new in withAnimation(.spring) { shown = new } }
    }
}

extension Goal.Health {
    var label: String {
        switch self {
        case .waiting: "開始前"
        case .warming: "ならし中"
        case .good: "順調"
        case .slow: "ゆっくり"
        case .review: "見直しどき"
        case .great: "絶好調"
        }
    }
    var color: Color {
        switch self {
        case .waiting, .warming: Petals.colors[4]
        case .good, .great: Petals.colors[1]
        case .slow: Petals.colors[2]
        case .review: Petals.colors[3]
        }
    }
}

/// 広告を置く場所。いまは開発中だけ枠を表示し、広告は配信していない。
struct AdSlot: View {
    var body: some View {
        #if DEBUG
        Text("広告スペース").font(.caption).opacity(0.7)
            .frame(maxWidth: .infinity).frame(height: 90)
            .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(.white.opacity(0.35), style: .init(dash: [6])) }
            .padding(.top, 24)
        #endif
    }
}
