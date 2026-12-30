import SwiftUI

struct Card: Identifiable {
    let id: Int
    let emoji: String
    let title: String
    let hint: String

    static let all: [Card] = [
        ("💧", "水を一杯ゆっくり飲む", "起きた体へのおはようです。"),
        ("🪟", "窓を開けて深呼吸を3回", "空気を入れ替えると気分も替わります。"),
        ("🧹", "机の上を1分だけ片付ける", "全部でなくて大丈夫。1分で終わりです。"),
        ("🚶", "いつもと違う道を少し歩く", "知らないものを一つ見つけましょう。"),
        ("💬", "誰かに「ありがとう」を伝える", "短いひとことで十分です。"),
        ("📖", "本を1ページだけ開く", "1ページでやめてもかまいません。"),
        ("🙆", "背伸びを10秒する", "両手を天井へ。声が出てもOK。"),
        ("📵", "朝の5分、スマホを置く", "このカードを閉じたらスタート。"),
        ("✍️", "今日やることを1つだけ書く", "1つ終われば今日は合格です。"),
        ("🛏️", "布団をととのえる", "帰ってきた自分がよろこびます。"),
        ("🌿", "空を30秒ながめる", "雲の形に名前をつけてもいい。"),
        ("🎵", "好きな曲を1曲、最後まで聴く", "ながら聴きではなく、ちゃんと。"),
        ("🗑️", "いらない物を1つ捨てる", "レシート1枚でも数えます。"),
        ("🍵", "温かい飲み物をいれる", "湯気を見る時間もセットです。"),
    ].enumerated().map { Card(id: $0.offset, emoji: $0.element.0, title: $0.element.1, hint: $0.element.2) }
}

struct Entry: Codable {
    var cardID: Int
    var done: Bool
}

@Observable
final class Store {
    private static let key = "entries.v1"
    private(set) var entries: [String: Entry]

    init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        entries = data.flatMap { try? JSONDecoder().decode([String: Entry].self, from: $0) } ?? [:]
    }

    private var todayKey: String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    var today: Entry? { entries[todayKey] }
    var doneCount: Int { entries.values.filter(\.done).count }

    func draw() {
        guard today == nil else { return }
        entries[todayKey] = Entry(cardID: Card.all.randomElement()!.id, done: false)
        save()
    }

    func complete() {
        guard var entry = today else { return }
        entry.done = true
        entries[todayKey] = entry
        save()
    }

    private func save() {
        UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: Self.key)
    }
}
