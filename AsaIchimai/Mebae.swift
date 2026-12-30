import SwiftUI

/// このアプリのオリジナルキャラ「めばえ」。
struct Mebae: View {
    var happy = false

    var body: some View {
        ZStack {
            Ellipse().fill(.green).frame(width: 34, height: 18)
                .rotationEffect(.degrees(-30)).offset(x: 8, y: -52)
            UnevenRoundedRectangle(topLeadingRadius: 55, bottomLeadingRadius: 30,
                                   bottomTrailingRadius: 30, topTrailingRadius: 55)
                .fill(.white).frame(width: 110, height: 90)
                .shadow(color: .brown.opacity(0.2), radius: 6, y: 4)
            HStack(spacing: 30) { eye; eye }.offset(y: -6)
            Capsule().fill(.brown).frame(width: happy ? 22 : 10, height: happy ? 8 : 4)
                .offset(y: 14)
        }
        .frame(width: 130, height: 130)
        .accessibilityHidden(true)
    }

    private var eye: some View {
        Capsule().fill(.brown).frame(width: 9, height: happy ? 4 : 11)
    }
}

struct MorningBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 1, green: 0.87, blue: 0.72), Color(red: 1, green: 0.97, blue: 0.9)],
                       startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}
