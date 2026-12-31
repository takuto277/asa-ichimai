import Charts
import SwiftUI

struct GoalsView: View {
    @Environment(GoalStore.self) private var store
    @State private var year = GoalsView.defaultYear
    @State private var adding = false

    private static var thisYear: Int { Calendar.current.component(.year, from: .now) }
    private static var isDecember: Bool { Calendar.current.component(.month, from: .now) == 12 }
    /// 12月は次の年の目標を立てられるように、翌年を開く。
    private static var defaultYear: Int { isDecember ? thisYear + 1 : thisYear }

    private var goals: [Goal] { store.goals.filter { $0.year == year } }
    private var years: [Int] {
        Set(store.goals.map(\.year) + [Self.thisYear, Self.defaultYear]).sorted()
    }
    private var total: Double {
        goals.isEmpty ? 0 : goals.map(\.rate).reduce(0, +) / Double(goals.count)
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("年", selection: $year) {
                    ForEach(years, id: \.self) { Text(verbatim: "\($0)年").tag($0) }
                }
                if goals.isEmpty {
                    ContentUnavailableView("今年やることを決めよう", systemImage: "flag",
                                           description: Text("右上の＋から目標を足します。"))
                } else {
                    Section("年間の達成率") {
                        Gauge(value: total) {
                            Text("全体")
                        } currentValueLabel: {
                            Text(total, format: .percent.precision(.fractionLength(0)))
                        }
                        .tint(.orange)
                        Text("1年のうち \(Goal.elapsed(year: year), format: .percent.precision(.fractionLength(0))) が過ぎました")
                            .font(.footnote)
                    }
                    Section("やること") {
                        ForEach(goals) { GoalRow(goal: $0) }
                            .onDelete { $0.map { goals[$0].id }.forEach(store.delete) }
                    }
                    Section("月ごとに進めた回数") { monthlyChart }
                }
            }
            .navigationTitle("年間の目標")
            .toolbar {
                Button("目標を足す", systemImage: "plus") { adding = true }
            }
            .sheet(isPresented: $adding) { AddGoalView(year: year) }
        }
    }

    private var monthlyChart: some View {
        let months = goals.flatMap(\.records)
            .filter { Calendar.current.component(.year, from: $0) == year }
            .map { Calendar.current.component(.month, from: $0) }
        let counts = Dictionary(grouping: months, by: { $0 }).mapValues(\.count)
        return Chart(1...12, id: \.self) { month in
            BarMark(x: .value("月", "\(month)"), y: .value("回数", counts[month] ?? 0))
                .foregroundStyle(.orange)
        }
        .frame(height: 140)
    }
}

private struct GoalRow: View {
    @Environment(GoalStore.self) private var store
    let goal: Goal

    var body: some View {
        let status = goal.status()
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(goal.title).font(.headline)
                Spacer()
                Text(status.text).font(.caption.bold()).foregroundStyle(status.color)
            }
            ProgressView(value: goal.rate).tint(status.color == .gray ? .orange : status.color)
            HStack {
                Text("\(goal.done) / \(goal.target)\(goal.unit)").monospacedDigit()
                Spacer()
                Button("1つ戻す", systemImage: "minus.circle") { store.undo(goal.id) }
                    .disabled(goal.done == 0)
                Button("1つ進める", systemImage: "plus.circle.fill") { store.record(goal.id) }
                    .disabled(goal.done >= goal.target)
            }
            .labelStyle(.iconOnly)
            .font(.title2)
            .buttonStyle(.borderless)
        }
    }
}

private struct AddGoalView: View {
    @Environment(GoalStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let year: Int
    @State private var title = ""
    @State private var target = 12
    @State private var unit = "回"

    private var name: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                TextField("例：本を読む", text: $title)
                Stepper("目標の数：\(target)", value: $target, in: 1...365)
                Picker("単位", selection: $unit) {
                    ForEach(["回", "冊", "日", "個", "か所"], id: \.self) { Text($0) }
                }
            }
            .navigationTitle(Text(verbatim: "\(year)年の目標"))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("やめる") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("足す") {
                        store.add(Goal(year: year, title: name, target: target, unit: unit))
                        dismiss()
                    }
                    .disabled(name.isEmpty)
                }
            }
        }
    }
}
