import SwiftUI

/// 目標のアイコン。記録には絵文字で残し、同じ意味の絵があれば、画面では絵を出す。
/// 通知のように文字しか出せない場所では、絵文字をそのまま使う。
struct GoalIcon: View {
    let emoji: String
    var size: CGFloat = 34

    var body: some View {
        Group {
            if let art = Self.art(emoji) {
                Image("icon-\(art.image)").resizable().scaledToFit().frame(width: size * 1.25, height: size * 1.25)
            } else {
                Text(emoji).font(.system(size: size)).frame(minWidth: size * 1.25, minHeight: size * 1.25)
            }
        }
        .accessibilityHidden(true)
    }

    struct Art: Identifiable {
        var id: String { emoji }
        let emoji: String, image: String, name: String
    }

    static let groups: [(name: String, all: [Art])] = [
        ("体と暮らし", [
            .init(emoji: "🏃", image: "shoe", name: "運動靴"), .init(emoji: "🏋️", image: "dumbbell", name: "ダンベル"),
            .init(emoji: "🥗", image: "salad", name: "野菜の丼"), .init(emoji: "🍳", image: "pot", name: "土鍋"),
            .init(emoji: "💧", image: "water", name: "水"),
            .init(emoji: "🌙", image: "moon", name: "月"), .init(emoji: "⏰", image: "clock", name: "目覚まし時計"),
            .init(emoji: "🧘", image: "lotus", name: "蓮の花"), .init(emoji: "🧹", image: "broom", name: "ほうき"),
            .init(emoji: "📵", image: "phone", name: "スマートフォン"), .init(emoji: "💰", image: "piggy", name: "貯金箱"),
        ]),
        ("学びと仕事", [
            .init(emoji: "📖", image: "book", name: "本"), .init(emoji: "✏️", image: "study", name: "鉛筆とノート"),
            .init(emoji: "🎧", image: "headphones", name: "ヘッドホン"), .init(emoji: "✍️", image: "diary", name: "日記帳"),
            .init(emoji: "💻", image: "laptop", name: "パソコン"), .init(emoji: "💼", image: "briefcase", name: "かばん"),
        ]),
        ("人と楽しみ", [
            .init(emoji: "👪", image: "home", name: "家"), .init(emoji: "💌", image: "letter", name: "手紙"),
            .init(emoji: "🐶", image: "paw", name: "肉球"), .init(emoji: "🪴", image: "plant", name: "鉢植え"),
            .init(emoji: "🎨", image: "palette", name: "パレット"), .init(emoji: "🎹", image: "piano", name: "鍵盤"),
            .init(emoji: "📷", image: "camera", name: "カメラ"), .init(emoji: "🗺️", image: "map", name: "地図"),
            .init(emoji: "✈️", image: "suitcase", name: "旅行かばん"),
        ]),
        ("しるし", [
            .init(emoji: "🌟", image: "star", name: "星"), .init(emoji: "❤️", image: "heart", name: "ハート"),
            .init(emoji: "🔥", image: "flame", name: "炎"), .init(emoji: "🎯", image: "target", name: "的"),
            .init(emoji: "🏆", image: "trophy", name: "トロフィー"),
        ]),
    ]

    private static let table = Dictionary(uniqueKeysWithValues: groups.flatMap(\.all).map { (plain($0.emoji), $0) })
    static func art(_ emoji: String) -> Art? { table[plain(emoji)] }
    /// 同じ絵文字でも、見た目の指定(U+FE0F)が付くものと付かないものがある。
    private static func plain(_ emoji: String) -> String { String(emoji.unicodeScalars.filter { $0.value != 0xFE0F }.map(Character.init)) }
}
