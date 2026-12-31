import SwiftUI

/// はじめて開いたときの案内。キャラを選ぶ → 光をためしてみる → 目標を決める。
struct GuideView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var step = {
        #if DEBUG
        // 画面確認用: `-demo -guide 2`
        return max(UserDefaults.standard.integer(forKey: "guide") - 1, 0)
        #else
        return 0
        #endif
    }()
    /// ためしに「できた」を押した回数。1回で1段階ずつ育つ。
    @State private var tries = 0
    @State private var shown = 0
    @State private var lit = Date.distantPast
    @State private var flights: [Flight] = []
    @State private var buddyPlace = Place()
    @State private var buttonPlace = Place()
    @State private var planning = false
    /// 目標が決まった。シートの裏で先に消えて、「きょう」を見せる。
    @State private var decided = false

    private static let last = 2
    private static let lights = [0] + Growth.steps

    var body: some View {
        ZStack {
            Scenery(flowers: step * 6 + shown * 3, paused: planning)
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 24) {
                        switch step {
                        case 0: choose
                        case 1: tryLight
                        default: year
                        }
                    }
                    .multilineTextAlignment(.center)
                    .padding(24)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height)
                }
                .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize)
            }
            .id(step).transition(.opacity)
        }
        .foregroundStyle(.white)
        .opacity(decided ? 0 : 1)
        .overlay { if !flights.isEmpty { Flights(flights: flights, target: buddyPlace) { _ in land() } ended: { id in flights.removeAll { $0.id == id } } } }
        .safeAreaInset(edge: .top) {
            HStack {
                if step > 0 { Button("もどる", systemImage: "chevron.left") { move(-1) }.labelStyle(.iconOnly) }
                Spacer()
                Button(store.goals.isEmpty ? "とばす" : "閉じる", action: close)
            }
            .buttonStyle(.glass).tint(.white).padding(.horizontal).opacity(decided ? 0 : 1)
        }
        .safeAreaInset(edge: .bottom) { bottom.opacity(decided ? 0 : 1) }
        .onChange(of: store.goals.count) { decided = true }
        .sensoryFeedback(.success, trigger: tries)
        .sensoryFeedback(.selection, trigger: store.buddy)
        .sheet(isPresented: $planning, onDismiss: { if !store.active.isEmpty { close() } }) { PlanView() }
        .accessibilityAddTraits(.isModal)
    }

    private var choose: some View {
        Group {
            VStack(spacing: 8) {
                Text("君の決意").font(.system(.largeTitle, design: .rounded, weight: .heavy))
                Text("できた日に、光がともる。").font(.system(.headline, design: .rounded))
            }
            .accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
            BuddyView(growth: Growth(empty: true), size: 170).padding(.vertical, 12)
            Text("1年いっしょに続けるキャラを、\n選んでください").font(.headline)
            HStack(spacing: 10) {
                ForEach(Buddy.allCases, id: \.self) { buddy in
                    let on = store.buddy == buddy
                    Button { withAnimation(.spring) { store.settings.buddy = buddy } } label: {
                        VStack(spacing: 6) {
                            Image(buddy.image(1)).resizable().scaledToFit().frame(height: 64).accessibilityHidden(true)
                            Text(buddy.rawValue).font(.footnote.weight(.bold)).lineLimit(1).minimumScaleFactor(0.6)
                        }
                        .padding(.horizontal, 4).frame(maxWidth: .infinity).padding(.vertical, 12).glass(20, interactive: true)
                        .overlay { RoundedRectangle(cornerRadius: 20).strokeBorder(.white, lineWidth: on ? 3 : 0) }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
    }

    private var tryLight: some View {
        Group {
            title("できた日に、押すだけ", "「できた」の光が\(store.buddy.rawValue)に入って、少しずつ育ちます。")
            BuddyView(growth: Growth(lights: Self.lights[shown]), happy: shown == Growth.steps.count, size: 180, lit: lit)
                .tracked(buddyPlace).padding(.vertical, 20)
            Text("光 \(Self.lights[shown])こ").font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText())
            HStack(spacing: 14) {
                Text("📖").font(.system(size: 34)).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text("本を読む").font(.headline)
                    Text(tries < Growth.steps.count ? "ためしに、押してみて" : "ここまで育ちます").font(.subheadline).opacity(0.85)
                }
                Spacer(minLength: 0)
                Button(action: tryOnce) {
                    Image(systemName: "checkmark").font(.title3.bold()).frame(width: 52, height: 52)
                        .background(tries < Growth.steps.count ? .white.opacity(0.16) : Color(red: 0.86, green: 0.13, blue: 0.2), in: .circle)
                        .overlay { Circle().strokeBorder(.white.opacity(tries < Growth.steps.count ? 0.95 : 0), lineWidth: 2) }
                }
                .buttonStyle(.plain).disabled(tries >= Growth.steps.count).tracked(buttonPlace)
                .accessibilityLabel("ためしに、できたを押す").accessibilityRemoveTraits(.isSelected)
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, 18).padding(.vertical, 14).glass()
        }
    }

    private var year: some View {
        Group {
            title("1年で、ひとつの景色に", "毎日の光がつながって、1年の形になります。\n休んだ日があっても、光は消えません。")
            let first = cal.date(byAdding: .day, value: -240, to: cal.startOfDay(for: .now))!
            YearLight(style: .rings, tint: .seasons, first: first, end: cal.date(byAdding: .day, value: 365, to: first)!, active: !planning) { key in
                key > dayKey(.now) ? nil : noise(Int(key.filter(\.isNumber)) ?? 0) < 0.75 ? 1 : 0
            }
            .frame(height: textSize.isAccessibilitySize ? 200 : 280)
            Label("決めた時刻に「やった？」と通知します。", systemImage: "bell.fill")
                .font(.subheadline).multilineTextAlignment(.leading).padding(16).glass()
        }
    }

    private func title(_ text: String, _ note: String) -> some View {
        VStack(spacing: 10) {
            Text(text).font(.system(.title, design: .rounded, weight: .bold)).lineLimit(1).minimumScaleFactor(0.5).accessibilityAddTraits(.isHeader)
            Text(note).font(.subheadline)
        }
    }

    private var bottom: some View {
        VStack(spacing: 14) {
            HStack(spacing: 8) {
                ForEach(0...Self.last, id: \.self) { Circle().fill(.white.opacity($0 == step ? 1 : 0.4)).frame(width: 7, height: 7) }
            }
            .accessibilityHidden(true)
            Button {
                if step < Self.last { move(1) } else if store.goals.isEmpty { planning = true } else { close() }
            } label: {
                Text(step < Self.last ? "つぎへ" : store.goals.isEmpty ? "目標を決める" : "閉じる").frame(maxWidth: .infinity)
            }
            .mainButton()
        }
        .padding(.horizontal).padding(.bottom, 8)
    }

    private func move(_ by: Int) {
        flights = []
        shown = tries
        withAnimation(.easeInOut(duration: 0.4)) { step += by }
    }

    private func tryOnce() {
        tries += 1
        guard !reduceMotion, let from = buttonPlace.point else { return land() }
        flights.append(Flight(from: from))
    }

    private func land() {
        lit = .now
        withAnimation { shown = min(shown + 1, tries) }
    }

    private func close() { withAnimation(.easeInOut(duration: 0.5)) { store.endGuide() } }
}
