import Foundation

// MARK: - 単語テストの答え合わせ（入力・音声認識の結果を正解と照合する）
// Foundation のみに依存する純粋なロジック。UI・音声認識とは独立してテストできる。

/// 答え合わせの結果
enum WordQuizJudgement: Equatable {
    /// 一致（大文字小文字・句読点・空白・全角半角の違いは無視）
    case correct
    /// アクセント記号・声調記号の違いだけ（正解扱い）
    case accentMismatch
    /// 1〜2 文字のつづり違い（正解扱い。音声認識の揺れやタイプミスを許容）
    case typo
    case wrong

    var isAccepted: Bool { self != .wrong }

    fileprivate var rank: Int {
        switch self {
        case .correct:        return 3
        case .accentMismatch: return 2
        case .typo:           return 1
        case .wrong:          return 0
        }
    }
}

enum WordQuizMatcher {

    private struct Candidate {
        let text: String
        let isPinyin: Bool
    }

    /// 入力（タイプ or 音声認識の結果）が正解かを判定する。
    /// - Parameters:
    ///   - answer: 正解（外国語）。`/` 区切りで複数の正解を指定できる（例: "color/colour"）
    ///   - languageCode: 正解の言語コード（zh は声調なし・数字なしのピンイン入力も許容）
    ///   - pronunciation: 発音（zh のときのみ、ピンインとして正解に加える）
    static func judge(input: String,
                      answer: String,
                      languageCode: String,
                      pronunciation: String? = nil) -> WordQuizJudgement {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .wrong }

        var best = WordQuizJudgement.wrong
        for candidate in candidates(answer: answer, languageCode: languageCode, pronunciation: pronunciation) {
            let result = compare(input: trimmed, candidate: candidate, languageCode: languageCode)
            if result.rank > best.rank { best = result }
            if best == .correct { break }
        }
        return best
    }

    /// 統計の重複判定などに使う正規化キー（大文字小文字・句読点・空白を無視、アクセントは区別）
    static func normalizedKey(_ text: String) -> String {
        key(text, loose: false, dropDigits: false)
    }

    // MARK: - 内部

    private static func candidates(answer: String,
                                   languageCode: String,
                                   pronunciation: String?) -> [Candidate] {
        var result: [Candidate] = answer
            .split(whereSeparator: { $0 == "/" || $0 == "／" })
            .map { Candidate(text: $0.trimmingCharacters(in: .whitespacesAndNewlines), isPinyin: false) }
            .filter { !$0.text.isEmpty }
        if result.isEmpty {
            result = [Candidate(text: answer, isPinyin: false)]
        }
        if languageCode.lowercased().hasPrefix("zh"),
           let pinyin = pronunciation?.trimmingCharacters(in: .whitespacesAndNewlines),
           !pinyin.isEmpty {
            result.append(Candidate(text: pinyin, isPinyin: true))
        }
        return result
    }

    private static func compare(input: String,
                                candidate: Candidate,
                                languageCode: String) -> WordQuizJudgement {
        let drop = candidate.isPinyin
        let strictAnswer = key(candidate.text, loose: false, dropDigits: drop)
        guard !strictAnswer.isEmpty else { return .wrong }

        if key(input, loose: false, dropDigits: drop) == strictAnswer { return .correct }

        let looseAnswer = key(candidate.text, loose: true, dropDigits: drop)
        let looseInput  = key(input, loose: true, dropDigits: drop)
        if looseInput == looseAnswer { return .accentMismatch }

        let allowed = allowedTypos(length: looseAnswer.count, languageCode: languageCode)
        if allowed > 0, editDistance(looseInput, looseAnswer) <= allowed { return .typo }
        return .wrong
    }

    /// 比較用キー: 正規化 → 大文字小文字・全角半角を畳む → 文字と数字だけを残す。
    private static func key(_ text: String, loose: Bool, dropDigits: Bool) -> String {
        var options: String.CompareOptions = [.caseInsensitive, .widthInsensitive]
        if loose { options.insert(.diacriticInsensitive) }
        let folded = text.precomposedStringWithCanonicalMapping.folding(options: options, locale: nil)
        return String(folded.filter { $0.isLetter || (!dropDigits && $0.isNumber) })
    }

    /// 許容するつづり違いの文字数。1 文字が持つ情報量が大きい中国語・韓国語・日本語は許容しない。
    private static func allowedTypos(length: Int, languageCode: String) -> Int {
        let lang = languageCode.lowercased()
        if lang.hasPrefix("zh") || lang.hasPrefix("ko") || lang.hasPrefix("ja") { return 0 }
        if length >= 11 { return 2 }
        if length >= 5 { return 1 }
        return 0
    }

    private static func editDistance(_ lhs: String, _ rhs: String) -> Int {
        let a = Array(lhs), b = Array(rhs)
        if a.isEmpty { return b.count }
        if b.isEmpty { return a.count }
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1,
                                 current[j - 1] + 1,
                                 previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}
