import PhotosUI
import SwiftUI

struct YearView: View {
    @Environment(AppStore.self) private var store
    @State private var planning = false
    @State private var picked: PhotosPickerItem?
    @State private var reading = false
    @State private var unreadable = false
    @State private var showingSettings = false
    @State private var selected: Goal.ID? = {
        #if DEBUG
        // 画面確認用: `-tab 1 -goal 2` で、2つ目の目標を開く
        let n = UserDefaults.standard.integer(forKey: "goal"), goals = AppStore.shared.goals
        return goals.indices.contains(n - 1) ? goals[n - 1].id : nil
        #else
        return nil
        #endif
    }()
    @State private var reviewing = {
        #if DEBUG
        // 画面確認用: `-tab 1 -review 1` で、ふりかえりを開く
        return UserDefaults.standard.bool(forKey: "review")
        #else
        return false
        #endif
    }()

    /// 年をまたぐ短い目標があっても、いまの年より前には戻らない。
    private var year: Int {
        let now = cal.component(.year, from: .now)
        return max(store.active.map(\.year).min() ?? now, now)
    }

    private func newYear(_ y: Int) -> Date { cal.date(from: DateComponents(year: y, month: 1, day: 1))! }
    /// 前の年の12月に始めた目標があれば、その日から描く。
    private var firstDay: Date {
        let december = cal.date(from: DateComponents(year: year - 1, month: 12, day: 1))!
        return min(newYear(year), max(store.active.map(\.start).min() ?? newYear(year), december))
    }

    var body: some View {
        NavigationStack {
          ScrollView {
            VStack(spacing: 20) {
                lights
                if !store.reviewMonths.isEmpty {
                    Button { reviewing = true } label: {
                        Label("月のふりかえり", systemImage: "photo.on.rectangle.angled").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass(.regular.tint(.black.opacity(0.25)))).controlSize(.large).font(.headline)
                }
                if !store.needsReview.isEmpty { advice }
                ForEach(store.active) { goal in
                    Button { selected = goal.id } label: { GoalRow(goal: goal) }.buttonStyle(.plain)
                }
                if !store.finished.isEmpty {
                    Text("終わった目標").font(.headline).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                    ForEach(store.finished) { goal in
                        Button { selected = goal.id } label: { GoalRow(goal: goal) }.buttonStyle(.plain)
                    }
                }
                if !store.active.isEmpty { AdSlot() }
            }
            .padding()
          }
          .scrollIndicators(.hidden)
          .foregroundStyle(.white)
          .background {
              Scenery(flowers: store.flowers, paused: store.covered).overlay(Color(red: 0.05, green: 0.02, blue: 0.13).opacity(0.62)).ignoresSafeArea()
          }
          .navigationTitle(Text(verbatim: "\(year)年"))
          .toolbar {
              Button("設定", systemImage: "gearshape") { showingSettings = true }.tint(.white)
              Button("目標を足す", systemImage: "plus") { planning = true }.tint(.white)
          }
        }
        .sheet(isPresented: $planning) { PlanView() }
        .sheet(isPresented: $reviewing) { MonthView(month: store.monthToReview ?? store.reviewMonths.last ?? .now) }
        .sheet(isPresented: $showingSettings) { SettingsView() }
        .sheet(item: Binding(get: { selected.map(Selected.init) }, set: { selected = $0?.id })) { ReviseView(id: $0.id) }
    }

    private var light: Binding<LightStyle> {
        Binding(get: { store.settings.light ?? .rings }, set: { store.settings.light = $0 })
    }

    private var tint: Binding<LightColor> {
        Binding(get: { store.settings.lightColor ?? .seasons }, set: { store.settings.lightColor = $0 })
    }

    private var mode: Binding<PhotoMode> {
        Binding(get: { store.settings.photoMode ?? .color }, set: { store.settings.photoMode = $0 })
    }

    /// 1年の光。左右に送るか、下のメニューで形と色を選ぶ。
    private var lights: some View {
        VStack(spacing: 10) {
            shape
                .id(light.wrappedValue)
                .transition(.scale(scale: 0.92).combined(with: .opacity))
                .frame(height: 400)
                .contentShape(.rect)
                .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { value in
                    let x = value.translation.width
                    if abs(x) > 50, abs(x) > abs(value.translation.height) * 1.5 { turn(x < 0 ? 1 : -1) }
                })
            HStack(spacing: 7) {
                ForEach(LightStyle.allCases, id: \.self) { style in
                    Circle().fill(.white.opacity(style == light.wrappedValue ? 1 : 0.35)).frame(width: 6, height: 6)
                }
            }
            .accessibilityHidden(true)
            Menu {
                Picker("形", selection: light.animation()) {
                    ForEach(LightStyle.allCases, id: \.self) { Label($0.rawValue, systemImage: $0.icon).tag($0) }
                }
                Picker("色", selection: tint) {
                    ForEach(LightColor.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
            } label: {
                Label("\(light.wrappedValue.rawValue)・\(tint.wrappedValue.rawValue)", systemImage: light.wrappedValue.icon)
                    .font(.subheadline.weight(.semibold))
            }
            .buttonStyle(.glass(.regular.tint(.black.opacity(0.25))))
            .accessibilityLabel("光の形と色")
            if light.wrappedValue == .photo, store.photo != nil { photoMenu }
        }
    }

    @ViewBuilder private var shape: some View {
        if light.wrappedValue == .photo, store.photo == nil {
            VStack(spacing: 16) {
                if reading {
                    ProgressView().controlSize(.large).tint(.white)
                    Text("写真から光の場所を探しています")
                } else {
                    Image(systemName: "person.crop.rectangle").font(.system(size: 54, weight: .light))
                    Text("好きな写真を選ぶと、白黒の写真に\n1年の達成率の分だけ色がもどります。").multilineTextAlignment(.center)
                    PhotosPicker("写真を選ぶ", selection: $picked, matching: .images).mainButton()
                    Text("写真は、このiPhoneの中だけで使います。").font(.caption).opacity(0.85)
                    if unreadable { Text("この写真は使えませんでした。ほかの写真をお試しください。").font(.footnote) }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onChange(of: picked) { read() }
        } else {
            page(light.wrappedValue)
        }
    }

    private var photoMenu: some View {
        HStack(spacing: 10) {
            Menu {
                Picker("見せ方", selection: mode) { ForEach(PhotoMode.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
            } label: { Label(mode.wrappedValue.rawValue, systemImage: "paintpalette") }
            .accessibilityLabel("写真の見せ方")
            PhotosPicker(selection: $picked, matching: .images) { Text(reading ? "読み込み中…" : "写真を変える") }.disabled(reading)
            Button("写真を外す") { withAnimation { store.removePhoto() } }
        }
        .font(.footnote.weight(.semibold))
        .buttonStyle(.glass(.regular.tint(.black.opacity(0.25))))
        .onChange(of: picked) { read() }
    }

    private func read() {
        guard let item = picked else { return }
        picked = nil
        reading = true
        unreadable = false
        Task {
            let data = try? await item.loadTransferable(type: Data.self)
            let ok = if let data { await store.setPhoto(data) } else { false }
            withAnimation { (reading, unreadable) = (false, !ok) }
        }
    }

    private func turn(_ step: Int) {
        let all = LightStyle.allCases, i = all.firstIndex(of: light.wrappedValue)!
        withAnimation(.easeInOut(duration: 0.35)) { light.wrappedValue = all[(i + step + all.count) % all.count] }
    }

    private func page(_ style: LightStyle) -> some View {
        LightPage(style: style, tint: tint.wrappedValue, first: firstDay, end: newYear(year + 1),
                  rate: store.yearRate, condition: .some(store.condition), photo: store.photo, mode: mode.wrappedValue, active: !store.covered, score: store.dayScore)
    }

    private struct Selected: Identifiable { var id: Goal.ID }

    /// 見直しの案内。いくつあっても、1つの枠に小さくまとめる。
    private var advice: some View {
        VStack(spacing: 0) {
            ForEach(store.needsReview) { goal in
                let great = goal.health() == .great
                Button { selected = goal.id } label: {
                    HStack(spacing: 10) {
                        Image(systemName: great ? "arrow.up.circle.fill" : "arrow.triangle.2.circlepath.circle.fill")
                            .font(.title3).foregroundStyle(goal.health().color)
                        Text(goal.title).fontWeight(.semibold).lineLimit(1)
                        Spacer(minLength: 0)
                        Text(great ? "ペースを上げる" : "続けやすくする").font(.footnote).opacity(0.85).lineLimit(1).layoutPriority(1)
                        Image(systemName: "chevron.right").font(.caption2.bold()).opacity(0.7)
                    }
                    .font(.subheadline).frame(minHeight: 44).contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 4).glass()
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
                GoalIcon(emoji: goal.emoji, size: 23)
            }
            .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 4) {
                Text(goal.title).font(.headline)
                Text("\(goal.pace.label)・\(goal.doneCount) / \(goal.yearTarget)回").font(.subheadline).monospacedDigit().opacity(0.85)
                if let span = goal.span {
                    Text("\(span.rawValue)・\(goal.lastDay.formatted(.dateTime.month().day().locale(cal.locale!)))まで").font(.caption).monospacedDigit().opacity(0.85)
                }
            }
            Spacer(minLength: 0)
            Text(goal.health().label).font(.caption.bold())
                .padding(.horizontal, 10).padding(.vertical, 6).background(.black.opacity(0.25), in: .capsule)
        }
        .padding(16).glass(interactive: true)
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
        case .finished: "おわり"
        }
    }
    var color: Color {
        switch self {
        case .waiting, .warming: Petals.colors[4]
        case .good, .great, .finished: Petals.colors[1]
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
