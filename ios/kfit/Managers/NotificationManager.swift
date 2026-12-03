import UserNotifications
import UIKit
import Combine

// MARK: - ユーザー設定モデル

/// 1件のリマインダー設定（UserDefaults に JSON で保存）
struct ReminderConfig: Codable {
    var enabled: Bool
    var hour: Int
    var minute: Int
}

/// 通知設定をまとめて保持（時間帯別リマインダー + ストリークアラート）
struct NotificationPrefs: Codable {
    var amReminder:        ReminderConfig
    var noonReminder:      ReminderConfig
    var afternoonReminder: ReminderConfig
    var pmReminder:        ReminderConfig
    var streakAlert:       ReminderConfig

    static let defaultPrefs = NotificationPrefs(
        amReminder:        ReminderConfig(enabled: false, hour: 6,  minute: 0),
        noonReminder:      ReminderConfig(enabled: false, hour: 10, minute: 0),
        afternoonReminder: ReminderConfig(enabled: false, hour: 14, minute: 0),
        pmReminder:        ReminderConfig(enabled: false, hour: 18, minute: 0),
        streakAlert:       ReminderConfig(enabled: true,  hour: 22, minute: 0)
    )

    subscript(id: String) -> ReminderConfig {
        get {
            switch id {
            case NotificationManager.ID.amReminder:        return amReminder
            case NotificationManager.ID.noonReminder:      return noonReminder
            case NotificationManager.ID.afternoonReminder: return afternoonReminder
            case NotificationManager.ID.pmReminder:        return pmReminder
            case NotificationManager.ID.streakAlert:       return streakAlert
            default: return ReminderConfig(enabled: false, hour: 0, minute: 0)
            }
        }
        set {
            switch id {
            case NotificationManager.ID.amReminder:        amReminder        = newValue
            case NotificationManager.ID.noonReminder:      noonReminder      = newValue
            case NotificationManager.ID.afternoonReminder: afternoonReminder = newValue
            case NotificationManager.ID.pmReminder:        pmReminder        = newValue
            case NotificationManager.ID.streakAlert:       streakAlert       = newValue
            default: break
            }
        }
    }
}

// MARK: - バッジ内容

/// アプリアイコンのバッジ1件ぶんの内容と、解消のためにやること
struct BadgeAlert: Identifiable, Equatable {
    enum Kind: String {
        case race, diet, streak
    }

    let kind: Kind
    /// バッジの内容（見出し）
    let title: String
    /// 補足（日付など）
    let detail: String
    /// バッジを解消するためにやること
    let resolution: String

    var id: String { kind.rawValue }
}

// MARK: - NotificationManager

@MainActor
final class NotificationManager: ObservableObject {
    static let shared = NotificationManager()
    private init() {}

    @Published var prefs: NotificationPrefs = NotificationManager.loadPrefs()

    // MARK: - 通知 ID 定数

    enum ID {
        static let amReminder        = "fitingo.am.reminder"
        static let noonReminder      = "fitingo.noon.reminder"
        static let afternoonReminder = "fitingo.afternoon.reminder"
        static let pmReminder        = "fitingo.pm.reminder"
        static let streakAlert       = "fitingo.streak.alert"
        static var all: [String] {
            [amReminder, noonReminder, afternoonReminder, pmReminder, streakAlert]
        }
    }

    // MARK: - 通知メッセージ定数

    static let messages: [String: (title: String, body: String)] = [
        ID.amReminder:        ("🌅 朝の時間帯",           "朝のルーティンを始めよう！"),
        ID.noonReminder:      ("☀️ 昼の時間帯",           "お昼のルーティンを記録しよう！"),
        ID.afternoonReminder: ("🌤️ 午後の時間帯",         "午後のルーティンも頑張ろう！"),
        ID.pmReminder:        ("🌆 夜の時間帯",           "今日の最後のルーティンを記録しよう！"),
        ID.streakAlert:       ("🚨 ストリークが途絶えそう！", "今日はまだ記録していません。連続記録が途絶えちゃうよ！"),
    ]

    // MARK: - UserDefaults 永続化

    private static let prefsKey = "fitingo.notificationPrefs"

    static func loadPrefs() -> NotificationPrefs {
        guard let data = UserDefaults.standard.data(forKey: prefsKey),
              let decoded = try? JSONDecoder().decode(NotificationPrefs.self, from: data)
        else { return .defaultPrefs }
        return decoded
    }

    func savePrefs() {
        guard let data = try? JSONEncoder().encode(prefs) else { return }
        UserDefaults.standard.set(data, forKey: Self.prefsKey)
    }

    // MARK: - 権限リクエスト

    @discardableResult
    func requestPermission() async -> Bool {
        do {
            return try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound])
        } catch {
            dlog("[NotificationManager] permission error: \(error)")
            return false
        }
    }

    // MARK: - 全通知をスケジュール（prefs に従う）

    func scheduleAllDaily() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ID.all)

        for id in ID.all {
            let cfg = prefs[id]
            guard cfg.enabled else { continue }
            let msg = Self.messages[id] ?? (title: id, body: "")
            add(id: id, hour: cfg.hour, minute: cfg.minute, title: msg.title, body: msg.body)
        }
        dlog("[NotificationManager] 通知スケジュール完了")
    }

    // MARK: - 1件だけ即時スケジュール／キャンセル（設定画面でON/OFFしたとき）

    func applyOne(id: String) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [id])
        let cfg = prefs[id]
        guard cfg.enabled else { return }
        let msg = Self.messages[id] ?? (title: id, body: "")
        add(id: id, hour: cfg.hour, minute: cfg.minute, title: msg.title, body: msg.body)
    }

    // MARK: - トレーニング記録後に呼ぶ（ストリークアラートをリフレッシュ）

    func handleWorkoutRecorded() {
        applyOne(id: ID.streakAlert)
    }

    // MARK: - 全削除（ログアウト時など）

    func removeAll() {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: ID.all)
    }

    // MARK: - デバッグ

    func debugPrintPending() async {
        let requests = await UNUserNotificationCenter.current().pendingNotificationRequests()
        dlog("[NotificationManager] Pending: \(requests.map { $0.identifier })")
    }

    // MARK: - アプリアイコンのバッジ（赤い数字）

    /// 期限が近いとみなす日数
    static let badgeDeadlineWindowDays = 14

    /// バッジ件数を再計算してアプリアイコンに反映する（件数 0 でバッジは消える）。
    /// 通知の権限（.badge）が無い場合は反映されない。
    func refreshAppBadge(streak: Int, lastActiveDate: Date?) async {
        let count = Self.badgeCount(streak: streak, lastActiveDate: lastActiveDate)
        do {
            try await UNUserNotificationCenter.current().setBadgeCount(count)
        } catch {
            dlog("[NotificationManager] badge error: \(error)")
        }
    }

    /// バッジ件数（= アラート件数）
    static func badgeCount(streak: Int, lastActiveDate: Date?, now: Date = Date()) -> Int {
        badgeAlerts(streak: streak, lastActiveDate: lastActiveDate, now: now).count
    }

    /// バッジ1件ぶんの内容。ROUTINE ページの通知カードにも同じものを表示する。
    /// ① レース日程が期限日数以内  ② ダイエット目標日が期限日数以内
    /// ③ ストリーク中なのに今日まだ活動していない（切れそう）
    static func badgeAlerts(streak: Int, lastActiveDate: Date?, now: Date = Date()) -> [BadgeAlert] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)

        /// 期限日数以内なら今日からの残り日数を返す（過ぎている・遠い場合は nil）
        func daysIfWithinWindow(_ date: Date) -> Int? {
            guard let days = cal.dateComponents([.day], from: today, to: cal.startOfDay(for: date)).day,
                  days >= 0, days <= badgeDeadlineWindowDays else { return nil }
            return days
        }
        func remainingText(_ days: Int) -> String { days == 0 ? "今日" : "あと\(days)日" }

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "ja_JP")
        dateFormatter.dateFormat = "M月d日(E)"

        var alerts: [BadgeAlert] = []

        let race = RaceGoalManager.shared.settings
        if race.isEnabled, let days = daysIfWithinWindow(race.raceDate) {
            let name = race.raceType == .custom && !race.customName.isEmpty
                ? race.customName : race.raceType.displayName
            alerts.append(BadgeAlert(
                kind: .race,
                title: "\(race.raceType.emoji) レース \(remainingText(days))",
                detail: "\(name)（\(dateFormatter.string(from: race.raceDate))）",
                resolution: "レース当日を過ぎるとバッジは消えます。日程の変更・目標のOFFでも解消できます。"
            ))
        }

        let diet = DietGoalManager.shared.settings
        if let days = daysIfWithinWindow(diet.targetDate) {
            alerts.append(BadgeAlert(
                kind: .diet,
                title: "🎯 ダイエット目標日 \(remainingText(days))",
                detail: "目標日 \(dateFormatter.string(from: diet.targetDate))",
                resolution: "目標日を過ぎるとバッジは消えます。目標日の更新でも解消できます。"
            ))
        }

        let activeToday = AuthenticationManager.isActiveToday(lastActiveDate: lastActiveDate, now: now)
        if streak > 0 && !activeToday {
            alerts.append(BadgeAlert(
                kind: .streak,
                title: "\(streak)日連続が途切れそう",
                detail: "今日はまだ活動の記録がありません。",
                resolution: "今日のうちにトレーニングなど何か1つ記録すると解消します。"
            ))
        }

        return alerts
    }

    // MARK: - Private helpers

    private func add(id: String, hour: Int, minute: Int, title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body  = body
        content.sound = .default
        content.threadIdentifier = "fitingo.training"

        var comps    = DateComponents()
        comps.hour   = hour
        comps.minute = minute

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error { dlog("[NotificationManager] add error (\(id)): \(error)") }
        }
    }
}
