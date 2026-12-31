import Photos
import SwiftUI

/// 月のふりかえり。見えているものが、そのまま1枚の画像になる。
struct MonthView: View {
    @State var month: Date
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showNames = true
    @State private var image: UIImage?
    @State private var saved: Saved?

    private enum Saved { case done, denied, failed }
    private var months: [Date] { store.reviewMonths }
    private var style: LightStyle { store.light }
    private var title: String { month.formatted(.dateTime.year().month().locale(cal.locale!)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if let image {
                        Image(uiImage: image).resizable().scaledToFit()
                            .clipShape(.rect(cornerRadius: 28)).shadow(color: .black.opacity(0.35), radius: 18, y: 8)
                            .accessibilityLabel(summary)
                            .transition(.opacity)
                    }
                    HStack(spacing: 12) {
                        Button(action: save) { Label(saved == .done ? "保存しました" : "保存", systemImage: saved == .done ? "checkmark" : "square.and.arrow.down").frame(maxWidth: .infinity) }
                            .buttonStyle(.glass).controlSize(.large).font(.headline).disabled(saved == .done)
                        if let image {
                            ShareLink(item: Image(uiImage: image), preview: SharePreview("\(title)のふりかえり", image: Image(uiImage: image))) {
                                Label("共有", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                            }
                            .mainButton()
                        }
                    }
                    if saved == .denied { Text("iPhoneの設定アプリで、写真への追加を許可してください。").font(.footnote) }
                    if saved == .failed { Text("保存できませんでした。もう一度お試しください。").font(.footnote) }
                    Toggle("目標の名前を入れる", isOn: $showNames).tint(.coral).padding(18).glass()
                }
                .padding()
            }
            .scrollIndicators(.hidden)
            .foregroundStyle(.white)
            .background { Scenery(flowers: store.flowers).overlay(Color(red: 0.05, green: 0.02, blue: 0.13).opacity(0.62)).ignoresSafeArea() }
            .navigationTitle("ふりかえり").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("前の月", systemImage: "chevron.left") { move(-1) }.disabled(months.first == month)
                    Button("次の月", systemImage: "chevron.right") { move(1) }.disabled(months.last == month)
                }
                ToolbarItem(placement: .topBarTrailing) { Button("閉じる") { dismiss() } }
            }
            .tint(.white)
        }
        .onAppear { store.covered = true; render(); store.markReviewed(month) }
        .onDisappear { store.covered = false }
        .onChange(of: showNames) { render() }
        .onChange(of: store.photo?.image) { render() }
        .onChange(of: month) { render(); store.markReviewed(month) }
    }

    private var summary: String {
        let items = store.review(of: month)
        return "\(title)、\(items.reduce(0) { $0 + $1.done })回できました。" + items.map { "\($0.goal.title)、\($0.target)回のうち\($0.done)回" }.joined(separator: "。")
    }

    private func move(_ step: Int) {
        guard let i = months.firstIndex(of: month), months.indices.contains(i + step) else { return }
        month = months[i + step]
    }

    private func render() {
        let renderer = ImageRenderer(content: MonthCard(
            title: title, theme: (store.settings.theme ?? .auto).forMonth(month), buddy: store.buddy.image(store.goals.growth(on: min(cal.date(byAdding: .day, value: -1, to: cal.dateInterval(of: .month, for: month)!.end)!, .now)).stage), style: style, tint: store.settings.lightColor ?? .seasons,
            month: month, items: store.review(of: month), showNames: showNames, photo: store.photo, mode: store.settings.photoMode ?? .color, score: store.dayScore))
        renderer.scale = 3
        renderer.isOpaque = true
        saved = nil
        image = renderer.uiImage
    }

    private func save() {
        guard let image else { return }
        Task {
            guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else { return saved = .denied }
            do {
                try await Self.add(image)
                withAnimation { saved = .done }
            } catch { saved = .failed }
        }
    }

    /// 写真アプリは別のスレッドで書き込むので、画面の処理から切り離す。
    nonisolated private static func add(_ image: UIImage) async throws {
        try await PHPhotoLibrary.shared().performChanges { PHAssetChangeRequest.creationRequestForAsset(from: image) }
    }
}

/// 共有する画像。1080×1350。画像に書き出せないので、リキッドグラスは使わない。
private struct MonthCard: View {
    let title: String
    let theme: Theme
    /// その月の終わりの、キャラの姿。
    let buddy: String
    let style: LightStyle
    let tint: LightColor
    let month: Date
    let items: [(goal: Goal, done: Int, target: Int)]
    let showNames: Bool
    let photo: PhotoLight?
    let mode: PhotoMode
    let score: (String) -> Double?

    private var rate: Double {
        items.isEmpty ? 0 : items.map { min(Double($0.done) / Double($0.target), 1) }.reduce(0, +) / Double(items.count)
    }

    var body: some View {
        VStack(spacing: 10) {
            Text("\(title)のふりかえり").font(.system(size: 17, weight: .bold, design: .rounded))
            if style == .japan {
                ZStack(alignment: .topLeading) { light; number.padding(.top, 24) }.frame(height: 232)
            } else if style == .photo {
                HStack(spacing: 16) { number; light }.frame(height: 232)
            } else if style.hollow {
                ZStack { light; number }.frame(height: 232)
            } else {
                number
                light.frame(height: 166)
            }
            Text("\(items.reduce(0) { $0 + $1.done })回、できました。").font(.system(size: 14, weight: .semibold))
            goals
            Spacer(minLength: 0)
        }
        .padding(.top, 22).padding(.horizontal, 22)
        .foregroundStyle(.white)
        .frame(width: 360, height: 450)
        .overlay(alignment: .bottomTrailing) { Image(buddy).resizable().scaledToFit().frame(width: 66).padding(12) }
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 2) {
                Text("君の決意").font(.system(size: 12, weight: .bold, design: .rounded))
                Text("できた日に、光がともる。").font(.system(size: 9, weight: .medium, design: .rounded))
            }
            .foregroundStyle(.white.opacity(0.85)).padding(18)
        }
        .background {
            Image(theme.image).resizable().scaledToFill().frame(width: 360, height: 450, alignment: .bottom)
                .overlay(LinearGradient(colors: [Color(red: 0.05, green: 0.02, blue: 0.13).opacity(0.75), Color(red: 0.05, green: 0.02, blue: 0.13).opacity(0.5)],
                                        startPoint: .top, endPoint: .bottom))
        }
        .clipped()
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    private var light: some View { MonthLight(style: style, tint: tint, month: month, photo: photo, mode: mode, rate: rate, score: score) }

    private var number: some View {
        VStack(spacing: 0) {
            Text(rate, format: .percent.precision(.fractionLength(0))).font(.system(size: 42, weight: .bold, design: .rounded)).monospacedDigit()
            Text("達成率").font(.system(size: 11))
        }
    }

    /// 名前を入れるなら3つまで縦に、入れないなら絵文字だけを横に並べる。
    @ViewBuilder private var goals: some View {
        if showNames {
            VStack(alignment: .leading, spacing: 6) {
                ForEach(items.prefix(3), id: \.goal.id) { item in
                    HStack(spacing: 8) {
                        GoalIcon(emoji: item.goal.emoji, size: 14)
                        Text(item.goal.title).fontWeight(.semibold).lineLimit(1)
                        Text("\(item.done) / \(item.target)回").monospacedDigit().opacity(0.85).fixedSize()
                    }
                }
                if items.count > 3 { Text("ほか\(items.count - 3)つ").opacity(0.85) }
            }
            .font(.system(size: 13))
            .frame(maxWidth: 230)
        } else {
            HStack(spacing: 16) {
                ForEach(items.prefix(5), id: \.goal.id) { item in
                    VStack(spacing: 2) {
                        GoalIcon(emoji: item.goal.emoji, size: 26)
                        Text("\(item.done) / \(item.target)").font(.system(size: 12)).monospacedDigit().opacity(0.85)
                    }
                }
            }
        }
    }
}
