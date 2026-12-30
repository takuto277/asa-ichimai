import SwiftUI

struct LetGoView: View {
    @State private var text = ""
    @State private var flying = false
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            MorningBackground()
            VStack(spacing: 24) {
                Text("手放す").font(.largeTitle.bold())
                Text("やめたいこと、もやもやを書いて、風にのせます。\n書いた内容は保存されません。")
                    .font(.footnote).multilineTextAlignment(.center)
                TextField("例：夜ふかし", text: $text, axis: .vertical)
                    .focused($focused)
                    .lineLimit(5, reservesSpace: true)
                    .padding()
                    .background(.white, in: .rect(cornerRadius: 16))
                    .offset(x: flying ? 300 : 0, y: flying ? -400 : 0)
                    .rotationEffect(.degrees(flying ? 40 : 0))
                    .scaleEffect(flying ? 0.2 : 1)
                    .opacity(flying ? 0 : 1)
                Button("風にのせる", action: release)
                    .buttonStyle(.borderedProminent).controlSize(.large)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || flying)
            }
            .foregroundStyle(.brown)
            .padding(32)
        }
        .onTapGesture { focused = false }
    }

    private func release() {
        focused = false
        withAnimation(.easeIn(duration: 1.2)) { flying = true } completion: {
            text = ""
            flying = false
        }
    }
}
