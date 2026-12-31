#if DEBUG
import SwiftUI

/// 見本モードの中身。ここから目標と記録を作る。保存はしない。
struct Sample: Equatable {
    /// 目標ごとの、最近のペース(1で予定どおり)。数が目標の数になる。
    var paces = [0.9, 0.9]
    /// 始めてからの日数。
    var days = 60.0
    /// 光の数。nil なら、作った記録のとおり。
    var lights: Int?
    var fulfilled = false
    var forgot = false

    static let presets: [(name: String, sample: Sample)] = [
        ("目標なし", Sample(paces: [])), ("はじめたて", Sample(days: 3)), ("順調", Sample()),
        ("少しゆっくり", Sample(paces: [0.7, 0.6])), ("見直しどき", Sample(paces: [0.3, 0.4])), ("絶好調", Sample(paces: [1.2, 1.2])),
        ("答え忘れ", Sample(forgot: true)), ("やりとげた", Sample(days: 200, fulfilled: true)),
    ]

    private static let specs = [("本を読む", "📖", 5), ("体を動かす", "🏃", 4), ("英語を10分", "🎧", 3), ("早めに寝る", "🌙", 5)]
    /// 動かすたびに画面の行が入れかわらないよう、同じ番号を使い続ける。
    private static let ids = (0...specs.count).map { _ in UUID() }

    var goals: [Goal] {
        let today = cal.startOfDay(for: .now), month = cal.component(.month, from: today)
        let year = cal.component(.year, from: today) + (month == 12 ? 1 : 0)
        func make(_ i: Int, _ spec: (String, String, Int), _ rate: Double, _ days: Int, _ span: Span?) -> Goal {
            let start = cal.date(byAdding: .day, value: -days, to: today)!
            var goal = Goal(id: Self.ids[i], year: year, title: spec.0, emoji: spec.1, segments: [.init(start: start, pace: Pace(times: spec.2, period: .week))])
            goal.span = span
            // きのうからさかのぼって、決めた割合になるように「できた」をならべる
            let step = min(goal.pace.perDay * rate, 1)
            for back in stride(from: 1, through: days, by: 1) where !(forgot && span == nil && back <= 2) {
                let day = cal.date(byAdding: .day, value: -back, to: today)!
                if day < goal.end { goal.logs[dayKey(day)] = .init(done: (Double(back) * step + 0.5).rounded(.down) > (Double(back - 1) * step + 0.5).rounded(.down)) }
            }
            return goal
        }
        var all = paces.enumerated().map { make($0.offset, Self.specs[$0.offset], $0.element, Int(days), nil) }
        if fulfilled { all.append(make(Self.specs.count, ("水を飲む", "💧", 5), 1, 31, .days30)) }
        return all
    }

    static var limit: Int { specs.count }
    static func emoji(_ i: Int) -> String { specs[i].1 }
}

/// 見本を動かすパネル。画面の下に重ね、動かした結果をその場で見る。
struct SamplePanel: View {
    @Environment(AppStore.self) private var store
    @State private var open = true

    var body: some View {
        if let sample = Binding(Bindable(store).sample) {
            VStack(spacing: 10) {
                HStack {
                    Button { withAnimation(.spring(duration: 0.3)) { open.toggle() } } label: {
                        Label("見本モード", systemImage: open ? "chevron.down" : "chevron.up").font(.subheadline.bold()).frame(minHeight: 36).contentShape(.rect)
                    }
                    Spacer()
                    Text(store.condition.map { "調子 \(Int(($0 * 100).rounded()))%" } ?? "調子 なし").monospacedDigit()
                    Text("光 \(store.growth.lights)").monospacedDigit()
                }
                .font(.footnote)
                if open { controls(sample) }
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16).padding(.vertical, 8)
            .background(Color(red: 0.09, green: 0.05, blue: 0.12).opacity(0.96), in: .rect(cornerRadius: 24))
            .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.25)) }
            .foregroundStyle(.white)
            .padding(.horizontal, 12).padding(.bottom, 64)
        }
    }

    private func controls(_ sample: Binding<Sample>) -> some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Sample.presets, id: \.name) { preset in
                        let on = sample.wrappedValue == preset.sample
                        Button { sample.wrappedValue = preset.sample } label: {
                            Text(preset.name).font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 34)
                                .background(on ? Color.coral : .white.opacity(0.16), in: .capsule)
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            ForEach(sample.wrappedValue.paces.indices, id: \.self) { i in
                row("\(Sample.emoji(i)) ペース", "\(Int((pace(sample, i).wrappedValue * 100).rounded()))%") { Slider(value: pace(sample, i), in: 0...1.4, step: 0.05) }
            }
            row("日数", "\(Int(sample.wrappedValue.days))日") { Slider(value: natural(sample, \.days), in: 0...300, step: 1) }
            row("光の数", "\(store.growth.lights)") {
                Slider(value: Binding(get: { Double(min(store.growth.lights, 200)) }, set: { sample.wrappedValue.lights = Int($0) }), in: 0...200, step: 1)
            }
            HStack(spacing: 8) {
                chip("目標 −", sample.wrappedValue.paces.isEmpty) { sample.wrappedValue.paces.removeLast() }
                chip("目標 ＋", sample.wrappedValue.paces.count >= Sample.limit) { sample.wrappedValue.paces.append(0.9) }
                Spacer()
                Button("見本をやめる") { withAnimation { store.sample = nil } }.font(.footnote.bold()).foregroundStyle(Color.coral).frame(minHeight: 36)
            }
        }
        .tint(.coral)
    }

    private func pace(_ sample: Binding<Sample>, _ i: Int) -> Binding<Double> {
        Binding(get: { sample.wrappedValue.paces.indices.contains(i) ? sample.wrappedValue.paces[i] : 0 },
                set: { if sample.wrappedValue.paces.indices.contains(i) { sample.wrappedValue.lights = nil; sample.wrappedValue.paces[i] = $0 } })
    }

    /// 動かすと、手で決めた光の数を忘れて、記録のとおりに戻す。
    private func natural(_ sample: Binding<Sample>, _ key: WritableKeyPath<Sample, Double>) -> Binding<Double> {
        Binding(get: { sample.wrappedValue[keyPath: key] }, set: { sample.wrappedValue.lights = nil; sample.wrappedValue[keyPath: key] = $0 })
    }

    private func row(_ name: String, _ value: String, @ViewBuilder _ slider: () -> some View) -> some View {
        HStack(spacing: 10) {
            Text(name).frame(width: 76, alignment: .leading)
            slider().accessibilityLabel(name)
            Text(value).monospacedDigit().frame(width: 46, alignment: .trailing)
        }
        .font(.footnote)
    }

    private func chip(_ name: String, _ off: Bool, _ action: @escaping () -> Void) -> some View {
        Button(name, action: action).font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 34)
            .background(.white.opacity(0.16), in: .capsule).disabled(off).opacity(off ? 0.4 : 1)
    }
}
#endif
