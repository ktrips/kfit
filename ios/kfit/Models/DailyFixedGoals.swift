import Foundation

// MARK: - 毎日の設定モデル（SettingsView.swift から抽出）
// kfit・kmind 両方から参照されます

struct DailyCustomGoal: Codable, Identifiable, Equatable {
    let id: UUID
    var name: String
    var emoji: String
    /// 「X更新」項目のハッシュタグ（# なし）。設定されていれば、登録した X アカウントの今日の投稿を自動チェックする
    var xHashtag: String?
    init(name: String, emoji: String, xHashtag: String? = nil) {
        self.id = UUID(); self.name = name; self.emoji = emoji; self.xHashtag = xHashtag
    }

    static let xPostName = "X更新"
    var isXPost: Bool { !(xHashtag ?? "").isEmpty }
}

struct DailyFixedGoals: Codable, Equatable {
    var foodEnabled: Bool = false    // 🍽️ 食事2000kcal以上（Apple Health自動）
    var weightEnabled: Bool = false  // ⚖️ 体重計測（Apple Health自動）
    var stepsEnabled: Bool = false   // 🚶 歩数計測（Apple Health自動）
    var stepsGoal: Int = 10000       // 🚶 目標歩数
    var sleepEnabled: Bool = false   // 😴 睡眠計測（Apple Health自動）
    var sleepHoursGoal: Int = 7      // 😴 目標睡眠時間（時間）
    var customGoals: [DailyCustomGoal] = []  // 📱 カスタム項目（スクショで完了）
}

// MARK: - UserDefaults からの読み込み（各 View に重複していた処理を集約）

extension DailyFixedGoals {
    static let userDefaultsKey = "dailyFixedGoals_v1"

    /// 保存済みの毎日の設定。未保存・デコード失敗時は nil
    static func loadSaved() -> DailyFixedGoals? {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey) else { return nil }
        return try? JSONDecoder().decode(DailyFixedGoals.self, from: data)
    }
}

extension WeekdayGoal {
    static let userDefaultsKey = "weekdayGoals_v1"

    /// 今日（Calendar の weekday を 1=月 … 7=日 に変換）に対応する、目標が1つ以上ある曜日目標。無ければ nil
    static func todayFromDefaults(now: Date = Date()) -> WeekdayGoal? {
        guard let data = UserDefaults.standard.data(forKey: userDefaultsKey),
              let goals = try? JSONDecoder().decode([WeekdayGoal].self, from: data) else {
            return nil
        }
        let weekday = Calendar.current.component(.weekday, from: now)
        let mapped = weekday == 1 ? 7 : weekday - 1  // Calendar: 1=Sun, 2=Mon … → 1=月 … 7=日
        return goals.first(where: { $0.weekday == mapped && $0.hasAnyGoal })
    }
}
