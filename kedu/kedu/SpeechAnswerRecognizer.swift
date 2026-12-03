import Foundation
import Combine
import Speech
import AVFoundation

// MARK: - 発話で答える（音声認識）
// 出題された単語の言語（en / zh / es …）のロケールで SFSpeechRecognizer を動かし、
// 話し終わり（無音が続く）を検知して、認識したテキストを返す。

@MainActor
final class SpeechAnswerRecognizer: ObservableObject {

    @Published private(set) var isListening = false
    /// 認識中の途中経過（画面にリアルタイム表示する）
    @Published private(set) var transcript = ""
    @Published private(set) var errorMessage: String?

    /// 話し終わりとみなす無音の長さ
    private static let silenceSeconds: TimeInterval = 1.6
    /// 最初の発話を待つ時間
    private static let initialWaitSeconds: TimeInterval = 6

    private var audioEngine: AVAudioEngine?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var timeoutTask: Task<Void, Never>?
    private var onFinish: ((String) -> Void)?

    // MARK: - 開始・停止

    /// 聞き取りを開始する。話し終わる（または停止する）と `onFinish` に認識結果を渡す。
    func start(languageCode: String, onFinish: @escaping (String) -> Void) async {
        guard !isListening else { return }
        errorMessage = nil
        transcript = ""

        guard await requestPermissions() else {
            errorMessage = "マイクと音声認識の許可が必要です。設定アプリで kedu を許可してください。"
            return
        }
        let locale = Locale(identifier: languageBCP47Code(languageCode))
        guard let recognizer = SFSpeechRecognizer(locale: locale), recognizer.isAvailable else {
            errorMessage = "この言語の音声認識は現在利用できません。入力で答えてください。"
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .measurement,
                                    options: [.duckOthers, .defaultToSpeaker])
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let engine = AVAudioEngine()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format,
                             block: Self.makeTapBlock(request: request))
            engine.prepare()
            try engine.start()

            self.audioEngine = engine
            self.request = request
            self.onFinish = onFinish
            self.isListening = true
            self.task = recognizer.recognitionTask(
                with: request,
                resultHandler: Self.makeResultHandler { [weak self] text, isFinal, error in
                    self?.handleResult(text: text, isFinal: isFinal, error: error)
                }
            )
            scheduleTimeout(after: Self.initialWaitSeconds)
        } catch {
            teardown()
            errorMessage = "マイクを開始できませんでした。入力で答えてください。"
        }
    }

    /// ユーザーが停止した（話し終わった）とき。ここまでの認識結果を答えとして渡す。
    func stop() {
        finish(deliver: true)
    }

    /// 画面を閉じるときなど。結果は渡さずに止める。
    func cancel() {
        finish(deliver: false)
    }

    // MARK: - 権限

    private func requestPermissions() async -> Bool {
        guard await Self.requestSpeechAuthorization() else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }

    nonisolated private static func requestSpeechAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { status in
                continuation.resume(returning: status == .authorized)
            }
        }
    }

    // MARK: - 認識結果

    private func handleResult(text: String?, isFinal: Bool, error: Error?) {
        guard isListening else { return }
        if let text, !text.isEmpty {
            transcript = text
            scheduleTimeout(after: Self.silenceSeconds)
        }
        if isFinal || error != nil {
            finish(deliver: true)
        }
    }

    private func scheduleTimeout(after seconds: TimeInterval) {
        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.finish(deliver: true)
        }
    }

    private func finish(deliver: Bool) {
        guard isListening else { return }
        let text = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        let callback = onFinish
        teardown()
        guard deliver else { return }
        if text.isEmpty {
            errorMessage = "聞き取れませんでした。もう一度話すか、入力で答えてください。"
        } else {
            callback?(text)
        }
    }

    private func teardown() {
        isListening = false
        timeoutTask?.cancel()
        timeoutTask = nil
        audioEngine?.stop()
        audioEngine?.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        audioEngine = nil
        request = nil
        task = nil
        onFinish = nil
        // 録音用に切り替えた音声セッションを、kfit と同じ「他アプリの音を止めない」設定に戻す
        KfitAudioSession.activateAmbientMixing()
    }

    // MARK: - オーディオスレッドから呼ばれるクロージャ
    // クラスは MainActor 隔離のため、audio / 認識スレッドで呼ばれるクロージャは
    // nonisolated なコンテキストで生成する。

    nonisolated private static func makeTapBlock(
        request: SFSpeechAudioBufferRecognitionRequest
    ) -> AVAudioNodeTapBlock {
        { buffer, _ in request.append(buffer) }
    }

    nonisolated private static func makeResultHandler(
        _ onUpdate: @escaping @MainActor @Sendable (String?, Bool, Error?) -> Void
    ) -> (SFSpeechRecognitionResult?, Error?) -> Void {
        { result, error in
            let text = result?.bestTranscription.formattedString
            let isFinal = result?.isFinal ?? false
            Task { @MainActor in onUpdate(text, isFinal, error) }
        }
    }
}
