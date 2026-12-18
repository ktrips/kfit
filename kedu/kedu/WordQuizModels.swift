import Foundation

// MARK: - 単語テストの出題データ

/// 1 問分の単語。日本語（出題）を見て、外国語（正解）を入力または発話で答える。
struct WordQuizWord: Identifiable, Hashable {
    let id: String
    /// 出題（日本語訳）
    let prompt: String
    /// 正解（外国語）
    let answer: String
    let languageCode: String
    /// 発音記号・ピンイン等（あれば正解の補足として表示）
    let pronunciation: String?
    let timestamp: Date

    /// 学習履歴のキー（言語 + 正規化した正解）
    var statsKey: String {
        "\(languageCode.prefix(2).lowercased())|\(WordQuizMatcher.normalizedKey(answer))"
    }
}

enum WordQuizLanguage {
    /// `LanguageUtils` で未定義の追加言語（単語テスト用）
    private static let extraLanguages: [String: (flag: String, name: String)] = [
        "hi": ("🇮🇳", "ヒンディー語"),
        "nl": ("🇳🇱", "オランダ語"),
        "sv": ("🇸🇪", "スウェーデン語"),
        "tr": ("🇹🇷", "トルコ語"),
        "pl": ("🇵🇱", "ポーランド語"),
        "vi": ("🇻🇳", "ベトナム語"),
        "th": ("🇹🇭", "タイ語"),
        "id": ("🇮🇩", "インドネシア語"),
    ]

    /// 国旗つきの言語名（出題画面・言語選択チップ用）
    static func label(_ code: String) -> String {
        let prefix2 = String(code.prefix(2)).lowercased()
        if let extra = extraLanguages[prefix2] {
            return "\(extra.flag) \(extra.name)"
        }
        // LanguageUtils の共通定義を利用（en / zh / zh-Hant / ko / fr / es / de / pt / it / ru / ar）
        if prefix2 == "en" || ["zh", "cm", "ko", "fr", "es", "de", "pt", "it", "ru", "ar"].contains(prefix2) {
            return "\(languageFlag(code)) \(languageLabel(code))"
        }
        return "🌐 \(code)"
    }

    /// 「〇〇語」だけの短い名前（国旗なし）
    static func name(_ code: String) -> String {
        let prefix2 = String(code.prefix(2)).lowercased()
        if let extra = extraLanguages[prefix2] { return extra.name }
        if prefix2 == "en" || ["zh", "cm", "ko", "fr", "es", "de", "pt", "it", "ru", "ar"].contains(prefix2) {
            return languageLabel(code)
        }
        return code
    }
}

// MARK: - 出題する単語の抽出

enum WordQuizBuilder {

    /// 1 つの正解に対する最大文字数（長文は音声認識・入力ともに負担が大きいため除外）
    private static let maxAnswerLength = 80

    /// 自分が投稿した Duolingo の単語（外国語 + 日本語訳が揃ったもの）を出題候補にする。
    /// 友達の投稿は含めない。同じ単語は新しい投稿を優先して 1 つにまとめる。
    static func words(from items: [EduLogHistoryItem]) -> [WordQuizWord] {
        var byKey: [String: WordQuizWord] = [:]

        func add(id: String, phrase: String?, ja: String?, lang: String?,
                 pronunciation: String?, timestamp: Date) {
            let answer = (phrase ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let prompt = (ja ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !answer.isEmpty, !prompt.isEmpty, answer.count <= maxAnswerLength else { return }
            let code = (lang?.isEmpty == false ? lang! : "en")
            // 日本語の単語は「日本語を見て日本語で答える」ことになってしまうため対象外
            guard !code.lowercased().hasPrefix("ja") else { return }
            let pron = pronunciation?.trimmingCharacters(in: .whitespacesAndNewlines)
            let word = WordQuizWord(id: id, prompt: prompt, answer: answer, languageCode: code,
                                    pronunciation: (pron?.isEmpty == false) ? pron : nil,
                                    timestamp: timestamp)
            if let existing = byKey[word.statsKey], existing.timestamp >= timestamp { return }
            byKey[word.statsKey] = word
        }

        for item in items {
            if item.id.hasPrefix("friend_") { continue }
            add(id: item.id, phrase: item.extractedPhrase, ja: item.translationJA,
                lang: item.extractedLanguageCode, pronunciation: item.pronunciation,
                timestamp: item.timestamp)
            // 「単語」タグで生成された関連単語も出題対象にする
            for (i, related) in (item.relatedWords ?? []).enumerated() {
                add(id: "\(item.id)#r\(i)", phrase: related.text, ja: related.translationJA,
                    lang: item.extractedLanguageCode, pronunciation: nil,
                    timestamp: item.timestamp)
            }
        }
        return byKey.values.sorted { $0.timestamp > $1.timestamp }
    }
}

// MARK: - 言語ごとのテスト選択

/// 言語（2 文字コード）ごとの出題可能な単語数
struct WordQuizLanguageGroup: Identifiable, Hashable {
    /// 小文字 2 文字の言語コード（"en", "zh" など）
    let code: String
    let count: Int
    var id: String { code }
    var label: String { WordQuizLanguage.label(code) }
}

/// テスト開始時の選択（特定の言語 or すべて）。fullScreenCover(item:) 用。
struct WordQuizSelection: Identifiable {
    /// nil = すべての言語
    let languageCode: String?
    let words: [WordQuizWord]
    var id: String { languageCode ?? "all" }

    var title: String {
        languageCode.map { WordQuizLanguage.label($0) } ?? "🌐 すべての言語"
    }
}

extension WordQuizBuilder {
    /// 連携された単語を言語ごとにまとめる（単語数の多い順）
    static func languageGroups(from words: [WordQuizWord]) -> [WordQuizLanguageGroup] {
        let grouped = Dictionary(grouping: words) { String($0.languageCode.prefix(2)).lowercased() }
        return grouped
            .map { WordQuizLanguageGroup(code: $0.key, count: $0.value.count) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.code < $1.code }
    }

    /// 指定した言語の単語だけを返す（nil ならすべて）
    static func words(_ words: [WordQuizWord], languageCode: String?) -> [WordQuizWord] {
        guard let code = languageCode?.lowercased() else { return words }
        return words.filter { String($0.languageCode.prefix(2)).lowercased() == code }
    }
}

// MARK: - 学習履歴（正解・不正解の回数）

struct WordQuizStats {
    struct Entry: Codable {
        var correct = 0
        var wrong = 0
        var last = Date.distantPast
    }

    private static let storageKey = "keduWordQuizStats_v1"
    private(set) var entries: [String: Entry]

    static func load() -> WordQuizStats {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: Entry].self, from: data)
        else { return WordQuizStats(entries: [:]) }
        return WordQuizStats(entries: decoded)
    }

    func save() {
        guard let data = try? JSONEncoder().encode(entries) else { return }
        UserDefaults.standard.set(data, forKey: Self.storageKey)
    }

    mutating func record(_ word: WordQuizWord, accepted: Bool) {
        var entry = entries[word.statsKey] ?? Entry()
        if accepted { entry.correct += 1 } else { entry.wrong += 1 }
        entry.last = Date()
        entries[word.statsKey] = entry
    }

    /// 習熟度（小さいほど優先して出題する）。未出題は 0、間違いが多いほど負、正解が多いほど正。
    func mastery(of word: WordQuizWord) -> Double {
        guard let e = entries[word.statsKey] else { return 0 }
        return Double(e.correct) - 2 * Double(e.wrong)
    }
}

// MARK: - 出題プラン

enum WordQuizPlanner {
    /// 習熟度が低い単語（間違えた・未出題）を優先しつつ、毎回少しずつ顔ぶれが変わるように選ぶ。
    static func pick(from words: [WordQuizWord], count: Int, stats: WordQuizStats) -> [WordQuizWord] {
        let scored = words.map { (word: $0, score: stats.mastery(of: $0) + Double.random(in: 0..<2)) }
        let chosen = scored.sorted { $0.score < $1.score }.prefix(count).map(\.word)
        return chosen.shuffled()
    }
}
