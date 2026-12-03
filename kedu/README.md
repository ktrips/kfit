# kedu

kfit の **TOMO ページ**を独立した iOS アプリとして提供するプロジェクト。

## 概要

- **TOMOフィード**: kfit でアップロードされた写真・投稿をそのまま閲覧・交流できる
- **同じ Firebase**: kfit と同一の Firestore データを参照（投稿・写真・ユーザー情報を共有）
- **同じソースコード**: kfit の各ファイルをそのまま参照（コードの重複なし）
- **HealthKit 非連携**: kedu 単体では HealthKit を使用しない（`HealthKitManagerStub.swift` は共有ファイルの参照を満たすための no-op スタブ）

## 参照している kfit ファイル（27ファイル）

| カテゴリ | ファイル |
|---------|---------|
| Extensions | Color+Duo.swift, DebugLog.swift, UIImage+PhotoEnhance.swift |
| Models | IntakeSettings.swift, DailyIntake.swift, DailyFixedGoals.swift, TimeSlotGoals.swift, HabitStack.swift, DietGoalSettings.swift |
| Managers | AuthenticationManager.swift, PremiumManager.swift, TimeSlotManager.swift, DuolingoTextExtractor.swift, HabitStackManager.swift, NotificationManager.swift, PendingShareProcessor.swift |
| Views | TomoView.swift, FoodView.swift, GoalView.swift, GIFAnimationView.swift, LoginView.swift, MindfulnessSessionView.swift, StandPomodoroView.swift |
| Components | SharedAppComponents.swift, PremiumBadge.swift, PremiumView.swift |

## 新着バッジ（アプリアイコンの赤い数字）

kedu を離れている間に、Edulingo フィード（Duolingo・読書・勉強・語学）へ新しい投稿が追加されると、アプリアイコンに件数のバッジが付く。kfit・Duolingo・他アプリからの共有はいずれも Firestore の `publicProfiles/{uid}/posts` に載るため、送信元を問わず検知できる（友達の投稿も同じフィードに載るので数える）。

- kedu を開くとバッジが消え、離れた時点が「見た」起点になる（`EduBadgeManager.swift`）
- バックグラウンド更新（`BGAppRefreshTask`）で件数を数える。実行タイミングは iOS が決める（数十分〜数時間おき）。即時反映にはサイレントプッシュ（FCM）が必要
- 初回起動時にバッジのみの通知許可を求める（アラート・サウンドは求めない）
- Info.plist に `UIBackgroundModes: fetch` と `BGTaskSchedulerPermittedIdentifiers`（`com.ktrips.kedu.badge-refresh`）を設定済み
- 動作確認: 実機で Xcode のデバッグ中に一時停止し、LLDB で次を実行するとバックグラウンド更新を即時起動できる
  `e -l objc -- (void)[[BGTaskScheduler sharedScheduler] _simulateLaunchForTaskWithIdentifier:@"com.ktrips.kedu.badge-refresh"]`

## 単語テスト

Edulingo 画面上部の「🎯 単語テスト」から開始します。Duolingo で投稿した単語（`extractedPhrase` + `translationJA`、関連単語を含む）が出題対象です。

- 連携された単語は **言語ごと**（🇺🇸 英語／🇨🇳 中国語 …）に分けられ、言語を選んでテストを開始（2言語以上あれば「すべて」も選べる）
- 日本語訳が表示され、外国語を **発話（マイク）** または **入力** で答える（Duolingo 風 UI、1回12問）
- 判定は `WordQuizMatcher`：大文字小文字・全半角・記号を無視、アクセント違い／軽微なタイプミスは「惜しい」として正解扱い、中国語はピンインも許容
- 正解後は正しい発音を読み上げ。間違えた単語だけの復習も可能
- 習熟度は端末内（UserDefaults `keduWordQuizStats_v1`）に保存し、苦手な単語を優先出題
- 必要な権限：マイク・音声認識（`Info.plist`）

## セットアップ手順

### 1. Xcode でプロジェクトを開く
```
open /Users/kenichi.yoshida/Git/kfit/kedu/kedu.xcodeproj
```

### 2. Swift Package 依存関係を解決（Xcode が自動実行）
- Firebase iOS SDK (FirebaseAuth, FirebaseFirestore)
- GoogleSignIn-iOS

### 3. Signing & Capabilities
- Team: N5H836M425（自動署名）
- Bundle ID: `com.ktrips.kedu`
- HealthKit capability は不要

### 4. GoogleService-Info.plist
- kfit のものをコピー済み（同じ Firebase プロジェクトを使用）
- 別の Firebase プロジェクトを使う場合は差し替えてください

### 5. ビルド & 実行
- Xcode で **kedu** スキームを選択
- Cmd+R でシミュレーターまたは実機で起動

## アーキテクチャ

```
kedu (独立 iOS アプリ)
├── keduApp.swift           ← エントリポイント（Firebase 初期化・認証）
├── kedu/Info.plist         ← カメラ・Google URL scheme 記述
├── kedu/kedu.entitlements  ← 空（HealthKit entitlement なし）
├── GoogleService-Info.plist← Firebase 設定（kfit と同じ）
└── [kfit ソース参照]
    ├── TomoView.swift      ← メインビュー
    ├── FoodView.swift      ← 食事写真詳細
    ├── GoalView.swift      ← FIT写真詳細
    └── ...全マネージャー・モデル
```

## データ共有の仕組み

kfit と kedu は同じ Firebase プロジェクトの Firestore にアクセスするため：
- kfit で投稿した写真は kedu の TOMO フィードにも表示される
- kedu でいいね・コメントした内容は kfit 側にも反映される
- ユーザー認証（Google Sign-In）は共通
