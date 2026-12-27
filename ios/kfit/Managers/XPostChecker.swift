import Foundation
#if canImport(FirebaseFunctions)
import FirebaseFunctions
#endif

/// 「X更新」カスタム項目の自動チェック。
/// 設定の X アカウントが今日そのハッシュタグで投稿していれば、その日の項目を完了にする。
/// X API の読み取りは有料枠を消費するため、項目ごとに15分に1回までしか問い合わせない。
@MainActor
final class XPostChecker {
    static let shared = XPostChecker()
    static let handleKey = "sns.x.handle"

    private let minInterval: TimeInterval = 15 * 60
    private var isChecking = false
    private init() {}

    /// "@name"・"name"・"https://x.com/name" のどれでも "name" にそろえる
    static func normalizedHandle(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        for host in ["x.com/", "twitter.com/"] {
            if let r = s.range(of: host, options: .caseInsensitive) { s = String(s[r.upperBound...]) }
        }
        s = String(s.split(whereSeparator: { $0 == "/" || $0 == "?" }).first ?? "")
        if s.hasPrefix("@") || s.hasPrefix("＠") { s.removeFirst() }
        return s
    }

    /// "#タグ"・"＃タグ"・"タグ" を "タグ" にそろえる（空白は除く）
    static func normalizedTag(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasPrefix("#") || s.hasPrefix("＃") { s.removeFirst() }
        return s.filter { !$0.isWhitespace }
    }

    static var registeredHandle: String {
        normalizedHandle(UserDefaults.standard.string(forKey: handleKey) ?? "")
    }

    /// 未完了の「X更新」項目をチェックし、見つかったものを完了にする。1件でも完了にしたら true
    @discardableResult
    func checkTodayGoals(force: Bool = false) async -> Bool {
        guard !isChecking else { return false }
        let handle = Self.registeredHandle
        guard !handle.isEmpty,
              let goals = DailyFixedGoals.loadSaved()?.customGoals.filter(\.isXPost),
              !goals.isEmpty else { return false }

        let manager = TimeSlotManager.shared
        let pending = goals.filter {
            !manager.progress.globalProgress.completedCustomGoalIds.contains(Self.goalId($0))
        }
        guard !pending.isEmpty else { return false }

        isChecking = true
        defer { isChecking = false }

        let startOfDay = Calendar.current.startOfDay(for: Date())
        var completedAny = false
        for goal in pending {
            let tag = Self.normalizedTag(goal.xHashtag ?? "")
            guard !tag.isEmpty else { continue }
            let throttleKey = "xpost.lastCheck.\(goal.id.uuidString)"
            if !force,
               let last = UserDefaults.standard.object(forKey: throttleKey) as? Date,
               Date().timeIntervalSince(last) < minInterval {
                continue
            }
            UserDefaults.standard.set(Date(), forKey: throttleKey)

            guard await hasPost(handle: handle, hashtag: tag, since: startOfDay) else { continue }
            await manager.completeCustomGoalIfNeeded(id: Self.goalId(goal))
            completedAny = true
        }
        return completedAny
    }

    private static func goalId(_ goal: DailyCustomGoal) -> String {
        "daily_custom_\(goal.id.uuidString)"
    }

    private func hasPost(handle: String, hashtag: String, since: Date) async -> Bool {
        #if canImport(FirebaseFunctions)
        do {
            let result = try await Functions.functions(region: "us-central1")
                .httpsCallable("checkXPost")
                .call([
                    "handle": handle,
                    "hashtag": hashtag,
                    "since": ISO8601DateFormatter().string(from: since),
                ])
            let data = result.data as? [String: Any]
            return (data?["found"] as? Bool) ?? false
        } catch {
            print("⚠️ [XPostChecker] #\(hashtag) の確認に失敗: \(error.localizedDescription)")
            return false
        }
        #else
        return false
        #endif
    }
}
