import SwiftUI

/// 目標のアイコン。押すと一覧から選べる。
struct IconButton: View {
    @Binding var emoji: String
    @State private var choosing = false

    var body: some View {
        Button { choosing = true } label: {
            GoalIcon(emoji: emoji, size: 26).frame(width: 46, height: 46)
                .background(.white.opacity(0.14), in: .circle)
                .overlay { Circle().strokeBorder(.white.opacity(0.5)) }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "pencil.circle.fill").font(.system(size: 16))
                        .symbolRenderingMode(.palette).foregroundStyle(Color(red: 0.75, green: 0.12, blue: 0.2), .white)
                        .offset(x: 3, y: 2)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("アイコンを選ぶ").accessibilityValue(GoalIcon.art(emoji)?.name ?? emoji)
        .sheet(isPresented: $choosing) { IconPicker(emoji: $emoji) }
    }
}

private struct IconPicker: View {
    @Binding var emoji: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(GoalIcon.groups, id: \.name) { group in
                        Text(group.name).font(.subheadline.bold()).padding(.top, 8).accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: Array(repeating: GridItem(spacing: 8), count: 5), spacing: 8) {
                            ForEach(group.all) { art in
                                let on = GoalIcon.art(emoji)?.image == art.image
                                Button { emoji = art.emoji; dismiss() } label: {
                                    GoalIcon(emoji: art.emoji, size: 42).frame(maxWidth: .infinity).frame(height: 64)
                                        .background(.white.opacity(on ? 0.2 : 0), in: .rect(cornerRadius: 16))
                                        .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(.white, lineWidth: on ? 2 : 0) }
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(art.name).accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                    }
                }
                .padding(.horizontal).padding(.bottom, 24)
            }
            .navigationTitle("アイコンを選ぶ").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("閉じる", systemImage: "xmark") { dismiss() } } }
        }
        .foregroundStyle(.primary).tint(.primary)
        .presentationDetents([.medium, .large])
    }
}
