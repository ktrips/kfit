import Foundation
import FirebaseFirestore

// MARK: - Edulingo 投稿の共通判定・Firestore パース
// EdulingoView / WatchEduSender / EduBadgeManager で重複していた
// 「教育コンテンツ判定」と「自分の Firestore 投稿 → EduLogHistoryItem 変換」を 1 箇所に集約する。

enum EduPostUtils {

    /// Edulingo フィード対象のアクティビティ名かどうか（Duolingo・読書・勉強・語学）。
    nonisolated static func isEduActivity(_ rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespaces)
        if name == "体重ログ" || name == "食事ログ" { return false }
        if name == "日記" || name == "フォト日記" { return false }
        return name.localizedCaseInsensitiveContains("Duolingo")
            || name == "読書" || name == "勉強"
            || name == "語学" || name.contains("語学")
    }

    /// `publicProfiles/{uid}/posts` のドキュメントを `EduLogHistoryItem` に変換する。
    /// 教育コンテンツ以外は `nil` を返す。
    /// - Parameter includeFullDetails: `false` の場合は Watch 送信用にサムネイル等を省略する。
    static func parseOwnPost(
        documentID: String,
        data: [String: Any],
        includeFullDetails: Bool = true
    ) -> EduLogHistoryItem? {
        let activityName = (data["activityName"] as? String ?? "")
            .trimmingCharacters(in: .whitespaces)
        guard isEduActivity(activityName) else { return nil }

        var item = EduLogHistoryItem(
            activityName: activityName,
            activityEmoji: data["activityEmoji"] as? String ?? "",
            comment: data["comment"] as? String ?? "",
            authorName: data["authorName"] as? String ?? "",
            authorPhotoURL: includeFullDetails ? (data["authorPhotoURL"] as? String ?? "") : "",
            isPublic: true
        )
        // data["id"] = ローカルの item.id (UUID)。documentID が自動生成 ID の旧形式と互換性を持つ
        let baseId = (data["id"] as? String) ?? documentID
        item.id = "own_\(baseId)"
        item.timestamp = (data["timestamp"] as? Timestamp)?.dateValue() ?? Date()
        item.extractedPhrase = data["extractedPhrase"] as? String
        item.extractedLanguageCode = data["extractedLanguageCode"] as? String
        item.translationJA = data["translationJA"] as? String
        item.exampleSentences = {
            guard let raw = data["exampleSentences"] as? [[String: Any]],
                  let d = try? JSONSerialization.data(withJSONObject: raw),
                  let decoded = try? JSONDecoder().decode([ExampleSentence].self, from: d)
            else { return nil }
            return decoded
        }()
        item.sharedUrl   = data["sharedUrl"]   as? String
        item.sharedTitle = data["sharedTitle"] as? String

        if includeFullDetails {
            item.likeCount = data["likeCount"] as? Int ?? 0
            item.thumbnailData = (data["thumbnail"] as? String).flatMap { Data(base64Encoded: $0) }
            item.pronunciation = data["pronunciation"] as? String
            item.grammarNote = data["grammarNote"] as? String
            item.mistakeNote = data["mistakeNote"] as? String
            item.sharedDescription = data["sharedDescription"] as? String
            item.sharedImageURL    = data["sharedImageURL"]    as? String
        }
        return item
    }
}
