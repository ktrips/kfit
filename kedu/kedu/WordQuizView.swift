import SwiftUI
import Combine

// MARK: - 単語テスト
// Duolingo で投稿した単語の日本語訳を表示し、外国語を「発話」または「入力」で答えさせる。
// 答えは WordQuizMatcher で照合し、結果は習熟度として保存して、次回以降の出題に反映する。

// MARK: - セッション（出題の進行・採点）

@MainActor
final class WordQuizSession: ObservableObject {

    enum Phase: Equatable {
        case asking
        case feedback(WordQuizJudgement)
        case finished
    }

    /// 1 回のテストで出題する最大数
    static let sessionSize = 12

    let allWords: [WordQuizWord]

    @Published private(set) var questions: [WordQuizWord] = []
    @Published private(set) var index = 0
    @Published private(set) var phase: Phase = .asking
    /// 回答（スキップ含む）した数。進捗バーに使う
    @Published private(set) var answeredCount = 0
    @Published private(set) var correctCount = 0
    @Published private(set) var wrongWords: [WordQuizWord] = []
    /// 直前の答え（不正解時に正解と並べて表示する）
    @Published private(set) var lastInput = ""

    private var stats = WordQuizStats.load()

    init(words: [WordQuizWord]) {
        self.allWords = words
        startNewSession()
    }

    var total: Int { questions.count }
    var current: WordQuizWord? { questions.indices.contains(index) ? questions[index] : nil }

    func startNewSession() {
        begin(WordQuizPlanner.pick(from: allWords, count: Self.sessionSize, stats: stats))
    }

    /// 直前のテストで間違えた単語だけをもう一度出題する
    func startReviewOfWrongWords() {
        begin(wrongWords.shuffled())
    }

    private func begin(_ newQuestions: [WordQuizWord]) {
        questions = newQuestions
        index = 0
        answeredCount = 0
        correctCount = 0
        wrongWords = []
        lastInput = ""
        phase = newQuestions.isEmpty ? .finished : .asking
    }

    /// 入力 or 発話の結果で回答する
    func submit(_ input: String) {
        guard phase == .asking, let word = current else { return }
        let judgement = WordQuizMatcher.judge(input: input,
                                              answer: word.answer,
                                              languageCode: word.languageCode,
                                              pronunciation: word.pronunciation)
        lastInput = input
        finishQuestion(word, judgement: judgement)
    }

    /// 分からないときはスキップ（不正解扱い。正解を表示して覚える）
    func skip() {
        guard phase == .asking, let word = current else { return }
        lastInput = ""
        finishQuestion(word, judgement: .wrong)
    }

    func next() {
        guard case .feedback = phase else { return }
        DuolingoTextExtractor.shared.stopSpeaking()
        index += 1
        if index >= questions.count {
            stats.save()
            phase = .finished
        } else {
            phase = .asking
        }
    }

    /// 正解の発音をもう一度聞く
    func replayAnswer() {
        guard let word = current else { return }
        DuolingoTextExtractor.shared.speak(phrase: word.answer, languageCode: word.languageCode)
    }

    private func finishQuestion(_ word: WordQuizWord, judgement: WordQuizJudgement) {
        answeredCount += 1
        if judgement.isAccepted {
            correctCount += 1
        } else {
            wrongWords.append(word)
        }
        stats.record(word, accepted: judgement.isAccepted)
        stats.save()
        phase = .feedback(judgement)
        // 正解の発音を流して、耳でも覚える
        DuolingoTextExtractor.shared.speak(phrase: word.answer, languageCode: word.languageCode)
    }
}

// MARK: - 画面

struct WordQuizView: View {

    @Environment(\.dismiss) private var dismiss
    @StateObject private var session: WordQuizSession
    @StateObject private var recognizer = SpeechAnswerRecognizer()
    @State private var textMode = false
    @State private var typedAnswer = ""
    @FocusState private var textFocused: Bool

    private let green = Color(hex: "#58CC02")
    private let greenShadow = Color(hex: "#58A700")
    private let blue = Color(hex: "#1CB0F6")
    private let blueShadow = Color(hex: "#1899D6")

    init(words: [WordQuizWord]) {
        _session = StateObject(wrappedValue: WordQuizSession(words: words))
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Color(.systemBackground).ignoresSafeArea()

            if session.phase == .finished {
                resultView
            } else {
                quizBody
                if case .feedback(let judgement) = session.phase, let word = session.current {
                    feedbackPanel(judgement, word: word)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session.phase)
        .onChange(of: session.index) { _, _ in
            typedAnswer = ""
            textFocused = false
        }
        .onDisappear {
            recognizer.cancel()
            DuolingoTextExtractor.shared.stopSpeaking()
        }
    }

    // MARK: 出題画面

    private var quizBody: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 20)
                .padding(.top, 12)

            if let word = session.current {
                Text("次の語句を\(WordQuizLanguage.name(word.languageCode))で答えてください")
                    .font(.system(size: 22, weight: .heavy, design: .rounded))
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 24)

                Spacer(minLength: 12)
                promptCard(word)
                Spacer(minLength: 12)

                if recognizer.isListening {
                    listeningCaption(word)
                } else if let message = recognizer.errorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundColor(Color(hex: "#EA2B2B"))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 8)
                }

                controls(word)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                    .disabled(session.phase != .asking)
                    .opacity(session.phase == .asking ? 1 : 0.35)
            }
        }
    }

    private var topBar: some View {
        let progress = Double(session.answeredCount) / Double(max(session.total, 1))
        return HStack(spacing: 14) {
            Button {
                recognizer.cancel()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(.systemGray5))
                    Capsule().fill(green)
                        .frame(width: max(14, geo.size.width * progress))
                        .animation(.easeOut(duration: 0.3), value: progress)
                }
            }
            .frame(height: 16)
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill").foregroundColor(green)
                Text("\(session.answeredCount) / \(session.total)")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
                    .foregroundColor(green)
            }
        }
    }

    /// 重なったカードの一番手前に、出題（日本語）を大きく表示する
    private func promptCard(_ word: WordQuizWord) -> some View {
        ZStack {
            ForEach((1...4).reversed(), id: \.self) { depth in
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(.systemBackground))
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(Color(.systemGray4).opacity(1.0 - Double(depth) * 0.2), lineWidth: 2)
                    )
                    .scaleEffect(1 - CGFloat(depth) * 0.04)
                    .offset(y: -CGFloat(depth) * 9)
            }
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(.systemBackground))
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color(.systemGray4), lineWidth: 2)
                )
                .overlay(
                    Text(word.prompt)
                        .font(.system(size: 36, weight: .bold))
                        .minimumScaleFactor(0.4)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.primary)
                        .padding(24)
                )
        }
        .frame(height: 250)
        .padding(.horizontal, 44)
        .id(word.id)
        .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                removal: .opacity))
    }

    private func listeningCaption(_ word: WordQuizWord) -> some View {
        VStack(spacing: 6) {
            Text(recognizer.transcript.isEmpty ? "聞いています… \(WordQuizLanguage.name(word.languageCode))で話してください" : recognizer.transcript)
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(recognizer.transcript.isEmpty ? .secondary : .primary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Text("話し終わると自動で答え合わせします")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.bottom, 10)
    }

    // MARK: 操作（マイク / スキップ / 入力）

    @ViewBuilder
    private func controls(_ word: WordQuizWord) -> some View {
        VStack(spacing: 16) {
            if textMode {
                HStack(spacing: 10) {
                    TextField("\(WordQuizLanguage.name(word.languageCode))で入力", text: $typedAnswer)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($textFocused)
                        .onSubmit { submitTyped() }
                        .padding(14)
                        .background(Color(.systemGray6))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    Button { submitTyped() } label: {
                        Image(systemName: "checkmark")
                            .font(.system(size: 20, weight: .heavy))
                            .foregroundColor(.white)
                            .frame(width: 56, height: 52)
                            .background(green)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .shadow(color: greenShadow, radius: 0, y: 4)
                    }
                    .disabled(typedAnswer.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else {
                HStack(spacing: 12) {
                    Button { toggleListening(word) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: recognizer.isListening ? "stop.fill" : "mic.fill")
                                .font(.system(size: 26, weight: .bold))
                            Text(recognizer.isListening ? "話し終わった" : "話して答える")
                                .font(.system(size: 17, weight: .heavy, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 60)
                        .background(recognizer.isListening ? Color(hex: "#FF4B4B") : blue)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .shadow(color: recognizer.isListening ? Color(hex: "#EA2B2B") : blueShadow,
                                radius: 0, y: 5)
                    }
                    Button {
                        recognizer.cancel()
                        session.skip()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(blue)
                            .frame(width: 66, height: 60)
                            .background(Color(.systemBackground))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color(.systemGray4), lineWidth: 2)
                            )
                            .shadow(color: Color(.systemGray4), radius: 0, y: 5)
                    }
                    .accessibilityLabel("スキップ")
                }
            }

            Button {
                recognizer.cancel()
                textMode.toggle()
                textFocused = textMode
            } label: {
                Text(textMode ? "話して答える" : "答えを入力する")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.secondary)
                    .textCase(.uppercase)
            }
        }
    }

    private func toggleListening(_ word: WordQuizWord) {
        if recognizer.isListening {
            recognizer.stop()
            return
        }
        DuolingoTextExtractor.shared.stopSpeaking()
        Task {
            await recognizer.start(languageCode: word.languageCode) { text in
                session.submit(text)
            }
        }
    }

    private func submitTyped() {
        let text = typedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        textFocused = false
        session.submit(text)
    }

    // MARK: 答え合わせの表示

    private func feedbackPanel(_ judgement: WordQuizJudgement, word: WordQuizWord) -> some View {
        let accepted = judgement.isAccepted
        let background = accepted ? Color(hex: "#D7FFB8") : Color(hex: "#FFDFE0")
        let accent = accepted ? Color(hex: "#58A700") : Color(hex: "#EA2B2B")
        let title: String = {
            switch judgement {
            case .correct:        return "正解！"
            case .accentMismatch: return "正解！ アクセント記号に注意"
            case .typo:           return "正解！ つづりに少し違いがあります"
            case .wrong:          return "不正解"
            }
        }()
        let isLast = session.index + 1 >= session.total

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: accepted ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.system(size: 26, weight: .bold))
                Text(title)
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                Spacer()
                Button { session.replayAnswer() } label: {
                    Image(systemName: "speaker.wave.2.fill")
                        .font(.system(size: 20, weight: .bold))
                }
                .accessibilityLabel("正解の発音を聞く")
            }
            .foregroundColor(accent)

            VStack(alignment: .leading, spacing: 4) {
                Text("正解: \(word.answer)")
                    .font(.system(size: 18, weight: .bold))
                if let pronunciation = word.pronunciation {
                    Text(pronunciation)
                        .font(.system(size: 14))
                        .opacity(0.8)
                }
                if !accepted, !session.lastInput.isEmpty {
                    Text("あなたの答え: \(session.lastInput)")
                        .font(.system(size: 14))
                        .opacity(0.8)
                }
            }
            .foregroundColor(accent)

            Button { session.next() } label: {
                Text(isLast ? "結果を見る" : "次へ")
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(accent)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .padding(20)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background.ignoresSafeArea(edges: .bottom))
    }

    // MARK: 結果画面

    private var resultView: some View {
        let total = max(session.total, 1)
        let percent = Int((Double(session.correctCount) / Double(total) * 100).rounded())
        let message: String = {
            switch percent {
            case 100:    return "パーフェクト！ 全問正解です 🎉"
            case 80...:  return "すばらしい！ あと少しで満点です"
            case 50...:  return "いい調子！ 間違えた単語を復習しましょう"
            default:     return "ここからが伸びしろ。復習してもう一度！"
            }
        }()

        return VStack(spacing: 20) {
            Spacer()
            Text(percent >= 80 ? "🏆" : "📚").font(.system(size: 72))
            Text("単語テスト 結果")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
            Text("\(session.correctCount) / \(session.total) 問正解（\(percent)%）")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundColor(green)
            Text(message)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            if !session.wrongWords.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("間違えた単語")
                        .font(.system(size: 13, weight: .heavy))
                        .foregroundColor(.secondary)
                    ForEach(session.wrongWords) { word in
                        HStack {
                            Text(word.prompt).fontWeight(.semibold)
                            Spacer()
                            Text(word.answer).foregroundColor(Color(hex: "#EA2B2B"))
                        }
                        .font(.system(size: 15))
                        Divider()
                    }
                }
                .padding(.horizontal, 28)
                .frame(maxHeight: 220)
            }

            Spacer()

            VStack(spacing: 12) {
                if !session.wrongWords.isEmpty {
                    resultButton("間違えた単語を復習", color: blue, shadow: blueShadow) {
                        session.startReviewOfWrongWords()
                    }
                }
                resultButton("もう一度テスト", color: green, shadow: greenShadow) {
                    session.startNewSession()
                }
                Button("閉じる") { dismiss() }
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundColor(.secondary)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func resultButton(_ title: String, color: Color, shadow: Color,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 17, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .shadow(color: shadow, radius: 0, y: 4)
        }
    }
}
