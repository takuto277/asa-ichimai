import Foundation

/// 背景のテーマ。「おまかせ」は月と時刻で切り替わる。
enum Theme: String, Codable, CaseIterable {
    case auto = "おまかせ", dawn = "初日の出", night = "新年の夜", sakura = "桜", summer = "夏", autumn = "紅葉"

    /// 12〜2月は新年、3〜5月は桜、6〜8月は夏、9〜11月は紅葉。
    static func automatic(month: Int, hour: Int) -> Theme {
        switch month {
        case 3...5: .sakura
        case 6...8: .summer
        case 9...11: .autumn
        default: isDark(hour) ? .night : .dawn
        }
    }

    static func isDark(_ hour: Int) -> Bool { !(5..<17).contains(hour) }

    /// いま表示するテーマ。季節のテーマは、おまかせのときだけ夜に暗くする。
    var current: (theme: Theme, dimmed: Bool) { at(.now) }

    func at(_ date: Date) -> (theme: Theme, dimmed: Bool) {
        guard self == .auto else { return (self, false) }
        var month = cal.component(.month, from: date), hour = cal.component(.hour, from: date)
        #if DEBUG
        // 画面確認用: `-month 4 -hour 21` で起動する
        month = UserDefaults.standard.string(forKey: "month").flatMap(Int.init) ?? month
        hour = UserDefaults.standard.string(forKey: "hour").flatMap(Int.init) ?? hour
        #endif
        let theme = Self.automatic(month: month, hour: hour)
        return (theme, theme != .dawn && theme != .night && Self.isDark(hour))
    }

    /// ふりかえりの画像に使うテーマ。「おまかせ」なら、その月の昼の景色。
    func forMonth(_ month: Date) -> Theme {
        self == .auto ? Self.automatic(month: cal.component(.month, from: month), hour: 12) : self
    }

    var image: String {
        switch self {
        case .auto, .dawn: "dawn"
        case .night: "night"
        case .sakura: "sakura"
        case .summer: "summer"
        case .autumn: "autumn"
        }
    }

    /// めばえの衣装。新年は紅白の紐と鈴。
    var mascot: String {
        switch self {
        case .sakura: "mebae-sakura"
        case .summer: "mebae-summer"
        case .autumn: "mebae-autumn"
        default: "mebae"
        }
    }

    /// できた回数だけ増えるもの。
    var bloom: String {
        switch self {
        case .sakura: "桜"
        case .summer: "朝顔"
        case .autumn: "もみじ"
        default: "梅の花"
        }
    }
}
