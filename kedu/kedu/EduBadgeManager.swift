import Foundation
import UIKit
import UserNotifications
import BackgroundTasks
import FirebaseAuth
import FirebaseFirestore

// MARK: - EduBadgeManager
// kedu のアプリアイコンに付く赤いバッジ（新着件数）を管理する。
//
// 「新着」= kedu を最後に離れた時刻（lastSeenAt）より後に、Edulingo のフィードへ追加された
// 学習投稿（Duolingo・読書・勉強・語学）。kfit・Duolingo・他アプリからの共有も、kedu 自身の
// 記録も、最終的にはすべて Firestore の publicProfiles/{uid}/posts に載るため、
// そこを見れば送信元を問わず検知できる（友達の投稿も同じフィードに載るので数える）。
//
// 動作:
//   - kedu を開く（.active）      : バッジを消し、lastSeenAt を現在時刻に更新
//   - kedu を離れる（.background）: lastSeenAt を更新し、バックグラウンド更新を予約
//   - バックグラウンド更新         : lastSeenAt 以降の新着件数を数えてバッジに反映
//
// 注意: バックグラウンド更新（BGAppRefreshTask）の実行タイミングは iOS が決める
// （使用頻度に応じて数十分〜数時間おき）。即時反映したい場合は FCM サイレントプッシュが必要。

@MainActor
final class EduBadgeManager {

    static let shared = EduBadgeManager()

    /// Info.plist の BGTaskSchedulerPermittedIdentifiers と一致させること
    nonisolated static let refreshTaskIdentifier = "com.ktrips.kedu.badge-refresh"

    /// 次回バックグラウンド更新を要求する最短間隔（実際の実行は iOS の判断）
    private static let refreshInterval: TimeInterval = 15 * 60
    /// 自分の投稿を数える最大件数（上限）
    private static let ownPostLimit = 50
    /// 友達 1 人あたりの投稿を数える最大件数（上限）
    private static let friendPostLimit = 20
    /// 通信がハングしてもバックグラウンド実行枠（約30秒）を使い切らないための上限
    private static let queryTimeoutSeconds: TimeInterval = 8

    private static let lastSeenKey = "keduBadgeLastSeenAt"

    private init() {}

    // MARK: - lastSeenAt（最後に kedu を見た時刻）

    private var lastSeenAt: Date? {
        get {
            let t = UserDefaults.standard.double(forKey: Self.lastSeenKey)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: Self.lastSeenKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.lastSeenKey)
            }
        }
    }

    // MARK: - ライフサイクル（keduApp から呼ぶ）

    /// アプリ起動時に 1 度だけ呼ぶ（BGTaskScheduler の register は起動完了前に必要）。
    func registerBackgroundTask() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTaskIdentifier,
                                        using: .main) { task in
            Task { @MainActor in
                EduBadgeManager.shared.handleBackgroundRefresh(task)
            }
        }
    }

    /// kedu が前面になったとき: 新着を「見た」扱いにしてバッジを消す。
    func appDidBecomeActive() {
        markSeen()
        Task { await requestAuthorizationIfNeeded() }
    }

    /// kedu を離れるとき: ここまでを「見た」扱いにし、バックグラウンド更新を予約する。
    func appDidEnterBackground() {
        lastSeenAt = Date()
        scheduleBackgroundRefresh()
    }

    /// ログイン完了時: 過去の投稿が一斉に新着扱いにならないよう、現在時刻を起点にする。
    func userDidSignIn() {
        markSeen()
        Task { await requestAuthorizationIfNeeded() }
    }

    /// ログアウト時: バッジと予約を片付ける。
    func userDidSignOut() {
        lastSeenAt = nil
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskIdentifier)
        Task { await setBadge(0) }
    }

    // MARK: - 新着を見た扱いにする

    private func markSeen() {
        lastSeenAt = Date()
        Task { await setBadge(0) }
    }

    // MARK: - 通知権限（バッジのみ）

    /// バッジ表示にはユーザーの許可が要る。未確認のときだけ、バッジのみの許可を求める
    /// （アラート・サウンドは求めない）。
    func requestAuthorizationIfNeeded() async {
        guard Auth.auth().currentUser != nil else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        _ = try? await center.requestAuthorization(options: [.badge])
    }

    // MARK: - バックグラウンド更新

    func scheduleBackgroundRefresh() {
        guard Auth.auth().currentUser != nil else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskIdentifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: Self.refreshInterval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            dlog("[EduBadge] schedule error: \(error)")
        }
    }

    private func handleBackgroundRefresh(_ task: BGTask) {
        scheduleBackgroundRefresh()   // 次回分を先に予約（失敗・中断しても連鎖が切れない）
        let work = Task { @MainActor in
            await self.refreshBadge()
            task.setTaskCompleted(success: !Task.isCancelled)
        }
        task.expirationHandler = { work.cancel() }
    }

    // MARK: - バッジ更新

    /// lastSeenAt 以降の新着件数を数えて、アプリアイコンのバッジに反映する。
    func refreshBadge() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        guard let since = lastSeenAt else {
            // 起点が無い（初回）場合は新着扱いにせず、ここを起点にする
            lastSeenAt = Date()
            return
        }
        let count = await Self.countNewPosts(uid: uid, since: since)
        // 取得中に kedu が前面に来た場合、ユーザーは既に見ているのでバッジは付けない
        guard UIApplication.shared.applicationState != .active else { return }
        await setBadge(count)
    }

    private func setBadge(_ count: Int) async {
        do {
            try await UNUserNotificationCenter.current().setBadgeCount(count)
        } catch {
            // 権限が無い場合などは反映されない
            dlog("[EduBadge] badge error: \(error)")
        }
    }

    // MARK: - 新着件数の取得（Firestore）

    /// Edulingo フィードに載る投稿か（EdulingoView.fetchMyOwnPosts と同じ判定）。
    nonisolated static func isEduActivity(_ rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespaces)
        return name.localizedCaseInsensitiveContains("Duolingo")
            || name == "読書" || name == "勉強"
            || name.contains("語学")
    }

    /// 自分と友達の publicProfiles/{uid}/posts から、`since` より後の学習投稿を数える。
    nonisolated private static func countNewPosts(uid: String, since: Date) async -> Int {
        let friendIds: [String] = await withTimeout(seconds: queryTimeoutSeconds, default: []) {
            guard let snap = try? await Firestore.firestore()
                .collection("friendships")
                .whereField("members", arrayContains: uid)
                .getDocuments() else { return [] }
            return snap.documents.compactMap { doc in
                (doc.data()["members"] as? [String])?.first(where: { $0 != uid })
            }
        }

        return await withTaskGroup(of: Int.self) { group in
            group.addTask {
                await countPosts(authorUID: uid, since: since, limit: ownPostLimit)
            }
            for friendId in friendIds {
                group.addTask {
                    await countPosts(authorUID: friendId, since: since, limit: friendPostLimit)
                }
            }
            var total = 0
            for await n in group { total += n }
            return total
        }
    }

    nonisolated private static func countPosts(authorUID: String, since: Date, limit: Int) async -> Int {
        await withTimeout(seconds: queryTimeoutSeconds, default: 0) {
            guard let snap = try? await Firestore.firestore()
                .collection(FirestoreCollections.publicProfiles).document(authorUID)
                .collection(FirestoreCollections.posts)
                .whereField("timestamp", isGreaterThan: Timestamp(date: since))
                .order(by: "timestamp", descending: true)
                .limit(to: limit)
                .getDocuments() else { return 0 }
            return snap.documents.filter {
                isEduActivity($0.data()["activityName"] as? String ?? "")
            }.count
        }
    }
}
