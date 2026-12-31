import Foundation

/// 背景のテーマ。「おまかせ」は月と時刻で切り替わる。
enum Theme: String, Codable, CaseIterable {
    case auto = "おまかせ", christmas = "クリスマス", dawn = "初日の出", night = "新年の夜", winter = "冬", sakura = "桜", summer = "夏", autumn = "紅葉"

    /// 12月1〜25日はクリスマス、12月26日〜1月6日は新年、2月末まで冬、3〜5月は桜、6〜8月は夏、9〜11月は紅葉。
    static func automatic(month: Int, day: Int, hour: Int) -> Theme {
        switch (month, day) {
        case (3...5, _): .sakura
        case (6...8, _): .summer
        case (9...11, _): .autumn
        case (12, ...25): .christmas
        case (12, _), (1, ...6): isDark(hour) ? .night : .dawn
        default: .winter
        }
    }

    /// 絵そのものが夜の景色。
    var isNight: Bool { self == .night || self == .christmas }

    static func isDark(_ hour: Int) -> Bool { !(5..<17).contains(hour) }

    /// いま表示するテーマ。季節のテーマは、おまかせのときだけ夜に暗くする。
    var current: (theme: Theme, dimmed: Bool) { at(.now) }

    func at(_ date: Date) -> (theme: Theme, dimmed: Bool) {
        guard self == .auto else { return (self, false) }
        var month = cal.component(.month, from: date), day = cal.component(.day, from: date), hour = cal.component(.hour, from: date)
        #if DEBUG
        // 画面確認用: `-month 12 -day 24 -hour 21` で起動する
        month = UserDefaults.standard.string(forKey: "month").flatMap(Int.init) ?? month
        day = UserDefaults.standard.string(forKey: "day").flatMap(Int.init) ?? day
        hour = UserDefaults.standard.string(forKey: "hour").flatMap(Int.init) ?? hour
        #endif
        let theme = Self.automatic(month: month, day: day, hour: hour)
        return (theme, theme != .dawn && !theme.isNight && Self.isDark(hour))
    }

    /// ふりかえりの画像に使うテーマ。「おまかせ」なら、その月のまん中の、昼の景色。
    func forMonth(_ month: Date) -> Theme {
        self == .auto ? Self.automatic(month: cal.component(.month, from: month), day: 15, hour: 12) : self
    }

    var image: String {
        switch self {
        case .auto, .dawn: "dawn"
        case .christmas: "christmas"
        case .winter: "winter"
        case .night: "night"
        case .sakura: "sakura"
        case .summer: "summer"
        case .autumn: "autumn"
        }
    }

    /// できた回数だけ増えるもの。
    var bloom: String {
        switch self {
        case .christmas, .winter: "雪の結晶"
        case .sakura: "桜"
        case .summer: "朝顔"
        case .autumn: "もみじ"
        default: "梅の花"
        }
    }
}
