# kfit（Fitingo）- 今度こそ、続く。記録ゼロ秒の90秒習慣化アプリ

ジムも、記録アプリも、3日で終わった。それは意志が弱いからではなく、記録が面倒だったから。
腕立て・スクワット・食事・語学・体重——数えるのも記録するのも、iPhoneとApple Watchが自動でやります。
あなたがすることは、最初は1日90秒だけ。
机の上の **Fitin（フィッティン）** は、スクワットや瞑想に一緒についてくる Fitingo のガジェットです。

🌐 **Web:** https://kfitapp.web.app （https://fit.ktrips.net）
📱 **iOS + Apple Watch** 対応（マスコット/ブランド名: Fitingo）
🦉 **Fitin** — M5Stack CoreS3 ガジェット（SETTING で Muse も選べる）→ [m5stack/](m5stack/)
📦 **GitHub:** https://github.com/ktrips/kfit

---

## 🎯 90秒モード（新規ユーザーのデフォルト画面）

継続活動日数が5日に達するまで、5タブ構成を見せず「今日の90秒」だけに絞った1画面で起動します。
FIT → DIET → FOOD → EDU の4モードを横スワイプで切り替え、各画面は次の3か所どこを押してもアクションが始まります。

| モード | やること | メッセージ |
|---|---|---|
| **FIT** | 90秒の自重トレーニング（モーション自動カウント） | [FIT 90秒] を押して始める、それだけ |
| **DIET** | 体重・体脂肪の記録（手入力/Withings連携/写真） | [DIET 90秒] を押して計測する、それだけ |
| **FOOD** | 食事写真をAIが自動解析（カロリー・PFC） | [FOOD 90秒] を押して撮る、それだけ |
| **EDU** | Duolingoのスクリーンショットから語学記録（iOSのみ） | [EDU 90秒] を押して記録する、それだけ |

5日連続で活動すると全機能（ROUTIN/FIT/MIND/FOOD/GOAL/TOMOタブ）が解放されます。

---

## 🎯 主な機能

| 機能 | Web | iOS | Watch |
|---|:---:|:---:|:---:|
| Googleログイン | ✅ | ✅ | — |
| 90秒モード（FIT/DIET/FOOD/EDU即実行ハブ） | ✅ | ✅ | — |
| トレーニング記録（手動） | ✅ | ✅ | ✅ |
| モーション自動検知 | — | ✅ | ✅ |
| フォーム動画（MP4：スクワット/腕立て/ランジ/レッグレイズ/バーピー） | ✅ | ✅ | ✅ |
| カロリー目標トラッキング・カスタマイズ | ✅ | ✅ | ✅ |
| HealthKit連携 | — | ✅ | ✅ |
| PFCバランス分析・目標設定 | — | ✅ | — |
| 睡眠スコア分析 | — | ✅ | — |
| 食事・水分記録（手入力） | ✅ | ✅ | ✅ |
| **AIフォトログ**（撮るだけでカロリー・PFC自動解析） | — | ✅ | — |
| **AI語学記録**（Duolingoスクショ→例文・発音生成） | — | ✅ | — |
| Diet Goal / GOALタブ（体重・体脂肪・カロリー計画） | ✅ | ✅ | — |
| MIND（睡眠・HRVストレス分析、**Plus限定**・Freeは完全ロック） | ✅ | ✅ | — |
| **TOMOフィード**（「今日やった」だけを友達と共有） | ✅ | ✅ | — |
| 時間帯別目標（夜中/朝/昼/午後/夜） | ✅ | ✅ | ✅ |
| 90日チャレンジ（連続記録） | ✅ | ✅ | — |
| **90日再検査チャレンジLP**（未ログイン登録・健診タイアップ） | ✅ | — | — |
| **週次AIレポート共有カード**（URL付きWeb閲覧・未ログイン可） | ✅ | ✅ | — |
| 継続コホート計測（7/30/90日継続率） | ✅ | ✅ | — |
| アチーブメント | ✅ | — | — |
| リーダーボード | ✅ | — | — |
| **Fitingo Plus**（サブスクリプション） | ✅ | ✅ | — |
| キーボードショートカット | ✅ | — | — |
| リアルタイム同期 | ✅ | ✅ | ✅ |

手元の画面で一緒に動くガジェットは **Fitin**（詳細は下の「Fitin」節、コードは [m5stack/](m5stack/)）。

---

## 🦉 Fitin（M5Stack CoreS3）

Fitingo の相棒キャラ **Fitin（フィッティン）** を、M5Stack CoreS3 で動かすガジェットです。SETTING ではこれまでの **Muse** も残せます。緑の体に Muse に似た顔と、黄色い小さなクチバシです。

ポケットや机の上に置いて、スクワット・歩き・瞑想・心拍・顔写真からの Health 診断をその場で始めます。iPhone がなくても単体でカウントと Health 点が貯まります（アプリ同期はこれから）。

### 操作（ホーム）

画面は 3 枚。中央がキャラ、**右スワイプで GO**、**左スワイプで SETTING**。側面の **PWR** を押しているあいだ話す。

ヘッダーは右詰め。左から **Muse / Fitin**（タップで切替）→ **H94(D1)**（今日の点と連続日。タップで Health）→ 日付・時刻・Wi-Fi・バッテリー。キャラは連続達成するほど大きく逞しく、今日の点が少ないと薄い色、溜まると濃い色になります。ホームのキャラをタップしてなでる（10回で +10 点）。3秒以上長押しすると GitHub / Facebook / Instagram の QR が出ます。

ホーム四隅: 左上の足が Steps、右上が Camera、左下が Mindful 1分、右下が Health。

### Camera / HR / Health

- **Camera** — 前面カメラ。SETTING → Sensors で On のとき、右上または GO からファインダー。画面タップで大きく 3・2・1 のあと撮影。左上の戻るでホームへ
- **HR** — 右側面 Port B の心拍センサー（Unit Heart など）。Sensors で On のとき GO に HR が出る。指を乗せて BPM を表示
- **Health** — カメラ On なら顔写真、HR On ならそのあと心拍、最後に Muse が Good / So so / Bad と短い対応策を出す。どちらも Off ならその日の活動だけから診断

### GO

| ボタン | 操作 |
|---|---|
| **Steps** | タップで開始。ポケットに入れても止まらず、スリープ中も計測が続く。一時停止は画面を約2.5秒長押しして足マークを出し、その足を約2秒長押し。止まっているときに長押しで終了し、その回の歩数を今日の合計へ加算（10歩=1点）。距離（歩幅 0.75 m）と活動カロリーも出し、その日の合計を `FITIN.CSV` に書く |
| **Squats** | 胸元で持つ。タップ開始/一時停止、長押しでゼロ。20回で完了 |
| **HR** | Sensors で HR Sensor が On のとき。Port B に指を乗せて BPM を表示 |
| **Timers** | タップして Mindful 1分 / Stretch 3分 / Yoga 5分 |
| **Camera** | Sensors で Camera が On のとき。ファインダー → 画面タップで 3・2・1 → 撮影 |
| **Health** | 顔写真（Camera On）→ 心拍（HR On）→ Muse が Good / So so / Bad と対応策 |

SETTING の **Sensors**（Bluetooth の下）で Camera / HR sensor / Sound を切り替えます。歩数・距離・活動カロリー・スクワット・平均心拍・タイマー時間・当日点・累計点は底面の microSD の `FITIN.CSV` に、その日の行を更新する形で残します。詳細な操作・配線・ビルドは [m5stack/README.md](m5stack/README.md)。ベースは Meta の muse-gadget-sdk。トークンはデバイスの NVS だけに入れ、GitHub には置きません。

---

## 🤖 AI機能（サーバー代理・APIキー不要がデフォルト）

Cloud Functions（`aiProxy`）がサーバー側キーで代理呼び出しするため、ユーザーは**APIキー設定なしで登録直後からAI機能が使えます**。
上級者は設定画面から自分のAPIキー（OpenAI/Anthropic/Google Gemini）を登録すれば無制限に利用可能です。

| 利用者 | クォータ | 備考 |
|---|---|---|
| 90秒モード中（活動0〜4日） | 全カテゴリ合計 **1回/日** | 「撮るだけで記録」を必ず体験させる |
| Free（活動5〜9日） | カテゴリ別 **1回/日** | 食事AI・語学AI それぞれ1回 |
| Free（活動10日以降） | **AI停止 → Plus誘導** | 継続実績を評価しつつアップグレードを提案 |
| Fitingo Plus | カテゴリ別 **3回/日** | 広告なし・全機能フルアクセス込み |
| 自分のAPIキー登録済み | 無制限（自己負担） | Free/Plus問わず常に無制限 |

デフォルトモデル: OpenAI `gpt-5.4-mini` / Anthropic `claude-haiku-4-5` / Google `gemini-3.1-flash-lite`（すべて現行世代の低価格モデル）。

---

## ⚡ パフォーマンス

- **30秒キャッシュ**: Firestoreクエリを最大90%削減
- **IndexedDB永続化**: オフライン対応
- **デバウンス**: Watch通信を70%削減
- **動画再生**: GIFからMP4へ移行（iOS Assets 54MB→6MB）。Webは960×540・音声なしに再エンコード（17.7MB→4.6MB）、firebase/reactを別チャンク化（メインJS 747KB→74KB）、Cache-Control修正

詳細: [PERFORMANCE_OPTIMIZATIONS.md](PERFORMANCE_OPTIMIZATIONS.md) ／ 全体構成: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

---

## 🔥 カロリートラッキング

| Exercise | kcal/rep | XP/rep |
|----------|----------|---------|
| Push-up | 0.5 | 2 |
| Squat | 0.6 | 2 |
| Sit-up | 0.3 | 1 |
| Lunge | 0.5 | 2 |
| Burpee | 1.0 | 5 |
| Plank | 0.1 | 1 |

**デフォルト目標**: 500 kcal/日（週間目標から自動計算）

---

## 🥗 PFCバランス分析（iOS）

HealthKitに記録された食事データからPFC（たんぱく質・脂質・炭水化物）を取得し、バランスをスコア化します。

| 栄養素 | 目標比率 | HealthKit識別子 |
|--------|---------|----------------|
| たんぱく質 | 15% | `.dietaryProtein` |
| 脂質 | 25% | `.dietaryFatTotal` |
| 炭水化物 | 60% | `.dietaryCarbohydrates` |

- **スコア範囲**: 0〜100点
- **評価**: 理想的 / 良好 / まずまず / 要改善 / バランス悪い
- **可視化**: ダッシュボードにドーナツ型PFC円グラフを表示
- **目標設定**: 「食事の計測」をONにすると目標スコア（50〜100点）を設定可能
- **IntakeSettings**でターゲット比率をカスタマイズ可能（`targetProteinPercent` / `targetFatPercent` / `targetCarbsPercent`）

---

## 😴 睡眠スコア分析（iOS・MINDタブ）

HealthKitの睡眠データを分析し、睡眠品質を0〜100点でスコア化します。Freeユーザーはスコア表示まで、詳細な平均値・回復提案はFitingo Plus限定です。

| 評価項目 | 配点 | 説明 |
|---------|------|------|
| 睡眠時間 | 最大50点 | 実績 ÷ 目標時間（設定値）× 50、上限100% |
| 就寝時刻 | 最大30点 | 24:00以前なら満点。以降10分遅れるごとに−1点 |
| 睡眠中断 | 最大20点 | 覚醒割合0%→20点、20%以上→0点（線形） |

- **評価**: 最高(90+) / 良好(80+) / 普通(70+) / 要改善(50+) / 不十分
- **ビジュアル**: 三分割リング（青: 睡眠時間 / ティール: 就寝時刻 / サーモン: 中断）、中央にスコアをスコア連動色で表示
- **データ精度**: Apple Watch のステージデータ（コア/深い/REM）を優先取得し、iPhone の InBed レコードとの二重カウントを自動排除

---

## 👥 TOMOフィード

共有されるのは「今日やった」という事実だけ。体重・食事の中身は共有されません。友達をGmailで追加し、いいね・コメントで励まし合います。Freeは友達3人まで、Plusは無制限。

## 💰 Fitingo Plus

| プラン | 月額 | 年額 |
|---|---|---|
| Free | 無料 | 無料 |
| **Fitingo Plus** | ¥480/月（7日間無料） | ¥3,800/年（14日間無料・約34%オフ） |

Plusで解放: AIクォータ3倍化+10日以降も継続利用、MIND全機能、FOOD/FIT写真フィード記録、TOMO友達無制限、BOOKS全文閲覧、Watchアプリ・ウィジェット、広告非表示。
詳細: [docs/monetization_plan.md](docs/monetization_plan.md)

---

## 🚀 クイックスタート

### Web
```bash
cd web
npm install
npm run dev  # http://localhost:5173
```

### iOS/Watch
```bash
cd ios
pod install
open kfit.xcworkspace
# Cmd+R
```

**重要**: `WatchHealthKitManager.swift`をXcodeで手動追加（ヘルパースクリプトは廃止済み）

詳細: [XCODE_SETUP.md](XCODE_SETUP.md)

### Fitin（M5Stack CoreS3）
```bash
cd m5stack
./sync_to_sdk.sh   # 隣の muse-gadget-sdk に Fitin 差分を重ねる
# その後 ESP-IDF で CoreS3 向けに build / flash（手順は m5stack/README.md）
```
詳細: [m5stack/README.md](m5stack/README.md)

---

## 📋 技術スタック

### Web
- React 18 + TypeScript + Vite
- Tailwind CSS + Fitingo Design System
- Zustand (状態管理)
- Firebase Auth + Firestore

### iOS/Watch
- SwiftUI + Combine
- CoreMotion (50Hz加速度計)
- WatchConnectivity (デバウンス付き)
- HealthKit (歩数・心拍数・平均心拍・HRV・睡眠・PFC栄養素)
- Vision + NaturalLanguage（Duolingoスクリーンショット OCR・言語検出）+ AVSpeechSynthesizer（発音再生）
- Firebase Auth + Firestore

### Fitin / M5Stack
- ESP-IDF v6 + Meta muse-gadget-sdk（差分は `m5stack/firmware/`）
- LVGL アバター（Muse / Fitin）
- BMI270（スクワット・歩数）

### バックエンド
- Firebase Authentication
- Firestore (Persistent Cache有効)
- Firebase Hosting
- Cloud Functions（`aiProxy` / `generateWeeklyReport` / `computeRetentionStats` 等）
- Secret Manager（AI APIキー保管、`functions:config` は廃止対応済み）

---

## 🏗️ プロジェクト構成

```
kfit/
├── web/src/
│   ├── components/
│   │   ├── DashboardView.tsx          # メインダッシュボード
│   │   ├── NinetySecondMode.tsx       # 90秒モード（FIT/DIET/FOOD/EDU）
│   │   ├── ExerciseTrackerView.tsx    # 手動入力
│   │   ├── DailyWorkoutFlow.tsx       # 5種目シーケンシャルフロー
│   │   ├── MindView.tsx               # HRVストレス分析・回復提案（Plus部分ロック）
│   │   ├── IntakeView.tsx             # 食事・水分記録
│   │   ├── DietGoalView.tsx           # Diet Goal（体重・カロリー計画）
│   │   ├── SharedReportView.tsx       # 週次レポート共有カード（未ログイン閲覧）
│   │   ├── AchievementsView.tsx       # バッジ
│   │   ├── LeaderboardView.tsx        # 週間ランキング
│   │   └── challenge/ChallengeLP.tsx  # 90日再検査チャレンジLP
│   └── services/
│       ├── firebase.ts                # 30秒キャッシュ付き
│       ├── timeSlotService.ts         # 時間帯別目標
│       └── retentionService.ts        # 継続コホート計測
│
├── ios/kfit/
│   ├── kfitApp.swift                  # アプリ起点 + 90秒モードハブ
│   ├── Views/DashboardView.swift      # カロリー目標編集
│   ├── Views/MindView.swift           # HRVストレス分析・回復提案（Plus部分ロック）
│   ├── Views/WeeklyReportView.swift   # 週次AIレポート・共有カード発行
│   ├── Managers/
│   │   ├── AuthenticationManager.swift   # キャッシュ戦略 + AIProxyClient
│   │   ├── PremiumManager.swift          # Fitingo Plus + isPlus Firestore同期
│   │   ├── AIQuotaManager.swift          # AIクォータUI用マネージャ
│   │   ├── RetentionTracker.swift        # 継続コホート計測
│   │   ├── DuolingoTextExtractor.swift   # OCR・語学AI生成・TTS
│   │   ├── HealthKitManager.swift        # カロリー計算
│   │   └── iOSWatchBridge.swift          # デバウンス付き同期
│   └── kfit.entitlements
│
├── ios/kfitWatch/
│   ├── Views/WatchDashboardView.swift    # 健康データ表示
│   ├── Managers/
│   │   ├── WatchHealthKitManager.swift   # HealthKit統合
│   │   └── WatchConnectivityManager.swift
│   └── kfitWatch.entitlements
├── ios/kfitWidget/                # iOSホーム画面ウィジェット（App Extension）
├── ios/kfitShare/                 # 共有シート拡張（App Extension）
├── ios/kfitWatchComplication/     # Watchコンプリケーション（App Extension）
├── ios/project.yml                # XcodeGen定義（.xcodeprojのソース・オブ・トゥルース）
├── ios/bump_version.sh            # Version/Build番号の一括更新（アーカイブ時に自動実行）
│
├── m5stack/                       # M5Stack CoreS3 上の Fitin ガジェット
│   ├── README.md                  # ビルド・フラッシュ手順
│   ├── firmware/                  # Muse SDK への上書き差分
│   ├── sync_from_sdk.sh           # ローカル SDK から差分を取り込む
│   └── sync_to_sdk.sh             # 差分を SDK に重ねる
│
├── firebase/functions/index.js    # aiProxy / generateWeeklyReport / computeRetentionStats 等
├── firebase/functions/scripts/    # 運用スクリプト（check-first-set-seconds.js 等）
├── SHARED_CONSTANTS.md            # プラットフォーム間共通定数
├── PERFORMANCE_OPTIMIZATIONS.md   # 最適化詳細
├── PLATFORM_FEATURES.md           # プラットフォーム別機能一覧
├── IMPLEMENTATION_SUMMARY.md      # 実装状況サマリー
└── XCODE_SETUP.md                # Xcode設定手順
```

---

## 🗄️ Firestore構造

```
users/{userId}/
├── profile                  # totalPoints, streak, isPlus
├── completed-exercises/     # 個別種目
├── completed-sets/          # セット単位（推奨）
├── weekly-goals/{weekId}    # 週間目標
├── ai-usage/{daily-YYYY-MM-DD}  # AIクォータ使用量（カテゴリ別）
├── settings/
│   ├── ai                  # カスタムAPIキー（自己登録時）
│   ├── calorie-goal        # カスタム目標
│   ├── weekly-goal         # セット目標
│   └── today-settings/     # タイムスロット目標
│       ├── globalGoals     # workoutEnabled, standEnabled,
│       │                   # sleepEnabled, sleepScoreThreshold,
│       │                   # pfcEnabled, pfcScoreThreshold
│       └── globalProgress  # workoutMinutes, standHours,
│                           # sleepScore, pfcScore
└── achievements/

shared-reports/{shareId}       # 週次レポート共有カード（未ログイン閲覧可）
challenge_registrations/{id}   # 90日再検査チャレンジ登録（未ログイン可）
challenge_analytics/{docId}    # チャレンジPV・登録数
public-stats/{docId}           # 公開継続率統計（7/30/90日）
leaderboards/{weekId}/entries/
```

**最適化**:
- 複合インデックス: `timestamp + exerciseId`
- キャッシュ優先: `getDocuments(source: .default)`
- バッチ更新: セット完了時に全種目まとめて送信

---

## 🎮 最近の主なアップデート

### 2026-11-29
- ✅ **Web を Firebase Hosting に再デプロイ**（https://kfitapp.web.app / https://fit.ktrips.net）
- ✅ **iOS 1.2 (Build 20) を TestFlight へ配布**: Watch アプリ同梱のまま App Store Connect へアップロードし、処理完了（VALID）
- ✅ **ホームの今週の到達度**: Weekly Points を大きく表示し、Monthly 合計を Total の左隣に。過去の週・月の到達度平均も確実に計算して表示
- ✅ **時間帯別タスクの完了判定**: Duolingo など同じ種類の活動を、時間帯ごとに1つずつ完了扱いに変更
- ✅ **起動直後の AdMob 音声をミュート**: アプリ全体の音声セッションを先にミュートして広告音が鳴らないように
- ✅ **ROUTIN/GOAL のトレーニング動画ローテーションから腹筋を除外**（専用 MP4 がない種目）
- ✅ **Fitin（M5Stack CoreS3）**: 心拍・カメラ・Sensors 設定と操作手順を README / `m5stack/` に追加

### 2026-10-10
- ✅ **パフォーマンス改善（iOS）**: ROUTIN のトレーニング動画が切り替わるたびに `DashboardView` 全体が再計算され、他タブ表示中も裏で動画再生・切り替えが続いていたのを修正（番号を動画部品内に移し、非表示中は停止、間隔を 9 秒に）。内容が変わらない進捗の Firestore 書き込みを省略
- ✅ **スパイラルが反映されない・引っ張って更新が終わらない不具合を修正（iOS）**: 進捗の保存（`TimeSlotManager.saveTodayProgress`）がサーバーの書き込み確認を上限なしで待ち、確認後にだけスパイラル再計算の通知を出していたため、電波が弱いと更新が終わらず反映もされなかった。通知を先に出し、保存の確認待ちは最大 8 秒に（書き込みは端末内に保持して接続時に送信）。引っ張って更新は Firestore の取得を並行・上限付きにし、最後にスパイラルの再計算と日次到達度の保存を行う

### 2026-10-03
- ✅ **パフォーマンス改善**: iOS の筋トレ動画を 17.3MB → 7.4MB（音声トラック削除・末尾のロゴカットを除去）、表示されていなかった GIF（5.5MB）を削除、Functions の起動時に不要なライブラリを読み込まないよう変更、スパイラル再計算時の設定 JSON の再デコードをキャッシュ化。詳細は PERFORMANCE_OPTIMIZATIONS.md

### 2026-09-26〜09-29
- ✅ **Plus を実際に購入できるよう整備（iOS）**: `Transaction.updates` の監視、承認待ち・未検証取引の扱い、無料トライアルと割引率を App Store の商品情報から表示、審査ガイドライン 3.1.2 の自動更新の説明と利用規約・プライバシーポリシーのリンク、サブスクリプション管理
- ✅ **Plus の判定をサーバーで一元管理**: 根拠は「サーバーで検証した App Store の購入」「管理者が付与したプロモ」「管理者本人」だけ。`firebase/functions/plus.js`（`verifySubscription`・`setPromoUser`・`listPromoUsers`・`appStoreNotifications`・`expirePlusDaily`）。`isPlus` などは Firestore ルールでクライアントから書き込み不可に。Plus コード（合言葉）は廃止
- ✅ **プロモ（無料の Plus ユーザー）**: 管理者（kenichiyoshida13@gmail.com）だけが Plus 画面の管理者パネルからメールアドレスで付与・解除（期間: 無期限／1か月／3か月／1年）
- ✅ **有料書籍の全文をサーバー配信に変更**: 全文 Markdown を公開ファイル（`web/public/books/`）から `firebase/functions/books/` へ移し、`getBook` が Plus の場合だけ全文を返す。Web の `?plus=1`（誰でも付けられた）を廃止し、iOS からは `createBookToken` の短時間トークン（`#bt=`）で開く
- ✅ **本番に残っていた旧関数 `updateStreaks` を削除**: 7/31 の方針変更（未達でも連続記録を 0 に戻さない）後も毎日動き、4 日以上空いたユーザーの連続記録を 0 にしていた
- ✅ **到達度の月平均の集計を開始**: `aggregateMonthlyAchievement`（毎日 04:00 JST。集計済みの月はスキップし、集計漏れの月を翌日に取り戻す）が当月・前月より前の月の平均を `summaries/monthly-avg-{yyyy-MM}` に集計。日次データは削除しない（旧設計の削除処理は、日次ドキュメントの更新で連続記録が誤って加算されるため廃止）
- ✅ **Cloud Functions を Node.js 22 に更新**（Node.js 20 は 2026-10-30 に廃止）
- ⚠️ 要設定: App Store Connect でのサブスクリプション商品の作成、`firebase/functions/.env` の `APP_APPLE_ID`（本番の購入の検証に必要）、App Store サーバ通知の URL 登録

### 2026-09-22
- ✅ **スパイラルの不具合3件を修正（iOS）**: ①日記・勉強などを投稿しても「毎日/曜日別のカスタム目標」がスパイラルに反映されなかった（時間帯別カスタム活動と勉強ノードしか投稿と照合していなかった）→ 名前照合を追加。②投稿後の更新が遅かった（Firestore保存を待ってから再計算していた）→ 先に即時再計算。③％が戻る: `TimeSlotManager.loadTodayProgress()`がタイムアウト時に進捗を空へ初期化／取得中のローカル変更をFirestoreの古い値で上書きしていた→ 今日分のローカル進捗を維持しマージ。あわせて`MandalaCompletionLogger.todayCompletedIds`が日付をまたぐと前日分を含む問題も修正

### 2026-09-15〜09-20
- ✅ **トレーニング動画をGIFからMP4へ全面移行**: iOSは新規`LoopingVideoView`（AVQueuePlayer + AVPlayerLooper、ミュート・無限ループ）で`GIFAnimationView`を置換、`ios/kfit/Videos/`にmp4を配置（`project.yml`で登録）。WebはDailyWorkoutFlow・LoginView・90秒モード・ホームトップを`<video autoPlay muted playsInline>`に変更。旧GIF計13ファイルはリポジトリから削除（iOS Assets.xcassets 54MB→6.2MB）
- ✅ **動画素材**: `fitingo_mv_{squat,pushups,lunge,legs,burpee}.mp4`（iOS）、Webは同5種。プランク・種目不明時のデフォルトは`fitingo_mv_squat.mp4`を流用（専用の`fitingo_mv.mp4`/`fitingo_mv_plank.mp4`は使用しない）
- ✅ **動画ローテーションのちらつき解消（Web）**: 新規`RotatingVideo`（2枚の`<video>`を裏でプリロードしopacityでクロスフェード）と`useLoopTrim`フック（各mp4末尾約1秒のロゴ/静止ポーズカットを再生せず、終端1秒手前で巻き戻す）。90秒モード/ホームトップのローテーションはスクワット/腕立て/ランジ/レッグレイズ/バーピーの5種目
- ✅ **iOS管理者パネルに連続記録の手動設定を追加**: Web版と同じCloud Function `setAdminStreak`を呼び出し
- ✅ **Webパフォーマンス改善**: mp4を960×540・音声なしに再エンコード（17.7MB→4.6MB）、`vite.config.ts`のmanualChunksでfirebase/reactを分離（メインJS 747KB→74KB、`dist` 20MB→7.4MB）、`mascot.png`を256pxに縮小、`firebase.json`のCache-Controlが`**`の後勝ちでJS/CSSの`immutable`を無効化していた不具合を修正（HTML 1時間／JS・CSS 1年／動画・画像 1週間）
- ✅ **ディスク枯渇によるXcodeビルド失敗（Libtool等）が再発**: DerivedData削除で解消。定期クリーンアップを推奨
- ⚠️ 未対応: iOS側mp4は1280×720のまま（約17MB）、iOSの動画にも末尾ロゴカットが含まれる（`LoopingVideoView`側でのトリムは未実装）

### 2026-09-14〜09-15
- ✅ **管理者パネルに連続記録の手動設定機能を追加**: Adminアカウント（kenichiyoshida13@gmail.com）自身のstreakをPlus画面から任意の日数に直接設定可能に（Cloud Function `setAdminStreak`でサーバー側もAdminメールを再検証）
- ✅ **スパイラル無限ローディングの残存経路を修正**: `HealthKitManager.requestAuthorization()`にタイムアウト保護が漏れていたのを追加。ストリーク節目お祝いモーダルの再表示ガードをUserDefaultsで永続化し、Firestore書き込み失敗時に再起動のたびに同じモーダルが表示され続ける不具合を修正
- ✅ **ROUTIN/FITページのトレーニング動画UIを刷新**: ROUTINはデフォルトで動画を表示しFitingoボタンは非表示（動画タップでトレーニング開始、「動画は隠す」で従来ボタンに切替・選択を永続化）。FITページにも同種の動画ボタンを追加し動画タップでトレーニング開始できるように統一。ヘッダー表示を「タップでトレーニング」に簡略化し、N/Nカウンターの位置に「動画は隠す」を移動（ROUTIN側）
- ✅ **今日のアクティビティのエクスパンドをGOALページからFITページへ移動**し、今日のアクティビティカードと1枚のカードに統合
- ✅ **Apple Watch Diet書籍カードを刷新**: 「AppleWatch Diet Ultra2」表示を削除し「AppleWatchだけでダイエットする100の方法」に変更、右上矢印を削除、「Plusユーザーなら全文無料で読める！」に統一
- ✅ **トレーニング動画素材の整理**: ファイル名の表記ゆれ（`fItingo_wo_pushups`等）を解消、ランジ用GIFを新素材`fitingo_wo_lunge.gif`に差し替え、芝生背景版`fitingo_wo.gif`を追加。動画切替時にGIFのGIF→GIF変換で瞳が緑ににじむ不具合、GIF切替時の白フラッシュ（`key`によるimg再マウント起因）をそれぞれ修正
- ✅ **FIT/GOALページのHealthKit再フェッチにTTLキャッシュを追加**: ROUTIN画面が常時バックグラウンド生存する設計のため、FIT/GOALタブ切替のたびに重複していたHealthKitクエリを15秒キャッシュで削減
- ✅ **ディスク枯渇によるXcodeビルド失敗（Libtool/CodeSign/内部不整合エラー）に繰り返し対応**: DerivedData・古いiOS DeviceSupportの定期的なクリーンアップで解消

### 2026-08-29〜09-10
- ✅ **ストリーク（連続記録）ロジックを全面刷新**: 「24時間活動なしでリセット」方式から、「1日の到達度60%以上 or XP100以上を達成した瞬間にリアルタイムでカウントアップ」方式へ変更。基準未達の日はカウントされないだけで0にリセットされない（Cloud Functions `calculatePoints`/`evaluateStreakOnSummaryWrite`が共通ヘルパー`incrementStreakOnceForDay`経由で判定、iOS側の重複計算ロジックは削除しサーバー側に一本化）
- ✅ **ストリーク節目お祝い機能**: 5, 10, 20, 50, 75, 100, 150, 200日、以降50日毎の到達時にお祝い画面（🔥+日数+「+100 XPボーナス！」）を表示し、+100ポイントを自動付与
- ✅ **毎日の目標に「歩数」を追加**: 設定 > 毎日の設定から歩数計測ON/OFFと目標歩数（デフォルト10,000歩）を設定可能に。スパイラルにも歩数ノードを追加し、Apple Healthの歩数が目標を超えると自動完了
- ✅ **スパイラルが読み込んだまま止まる不具合を修正**: Firestore取得・HealthKitフェッチにタイムアウト＋自己回復ウォッチドッグを追加。時間帯別目標設定のキャッシュTTL・保存デバウンスも整備
- ✅ **kfitへの共有（Duolingo/勉強/日記/食事）のカテゴリ分類を修正**: 食事のキーワード判定が存在せず常に「その他」になっていた不具合を修正し、共有時に実際の食事ログとしてスパイラルの食事ノードも完了するよう接続。コメントの無い画像共有もVision OCRでカテゴリ判定するフォールバックを追加
- ✅ **Web: iOSアプリ取得ボタンを設定画面に追加**、TestFlight未公開時の壊れたApp Storeリンクを修正
- ✅ **Googleログイン時にApp Store Connect API経由でTestFlight招待を自動送信**する仕組みを追加
- ✅ **全体的なパフォーマンス改善**: Cloud Functions（`calculatePoints`/`aiProxy`）の独立読み取りを並列化、HealthKitフェッチのタイムアウト保護を全経路に拡充、Webの本番バンドルをReact.lazyで分割（1,286KB→745KB、約42%減）、フィードのサムネイル画像デコードをキャッシュ経由に変更
- ✅ **未使用ファイル・コードの削除**: kedu/kmindとの相互参照をクロスチェックした上で、孤立していたSwiftビュー3件とWeb未使用コンポーネントを削除
- ✅ **Xcode署名チームIDの不整合を修正**（`project.yml`のDEVELOPMENT_TEAMを正しいApple Developerチームに統一）

### 2026-07-26〜07-29
- ✅ **Apple Watch Diet書籍カードの配置最適化**: 日本語名+Kindleバッジ表示に刷新しFITページにも追加。ROUTINページでは他コンテンツの最下部（Plus導線の下）に移動、FITページではPlus会員には非表示に変更（すでに全機能を使えるため訴求不要）
- ✅ **ROUTINトレーニングボタンのメッセージ強化**: 時間帯別の呼びかけメッセージに「夕方」区分（17〜19時）を追加し、より自然な声かけに
- ✅ **90秒モードのモード切替ボタン刷新**: FIT/DIET/FOOD/EDUの切替を小さいドットから、アイコン+ラベル（筋トレ/ダイエット/食事ログ/語学）+案内メッセージ付きの大きめボタンに変更
- ✅ **90秒モードFIT動画のタップ確実化・FOOD/EDUボタン拡大**
- ✅ **ROUTINページ到達度カレンダー刷新**: 週次到達度に今週のXPポイントとリング内の日別XPを追加、月次見出しを「◯月」に短縮しXP合計を併記
- ✅ **XPポイントカードをROUTINページからFITページへ移動**、到達度XP表示を右寄せに変更
- ✅ **FITページのカロリー収支カードを整理**
- ✅ **スパイラルの体重記録アイコン**: タップで手入力＋Apple Health保存に対応
- ✅ **FOODフィードをPlus限定に変更**、飲料ログは引き続き常時表示
- ✅ **アプリサイズ削減**: 重複GIF削除で約30MB削減、画像アセットの再圧縮・リサイズ、Watch旧アイコン残骸を削除
- ✅ **3分ストレッチから素材欠落メニューを削除**（「キャットとドッグ」「太陽礼拝」）
- ✅ **App Extension3種（Widget/Share/Watchコンプリケーション）にCFBundleDisplayNameを追加**
- ✅ **バージョン管理の統一**: `project.yml`/Info.plistを`1.2`系に統一し、アーカイブ時Build番号自動更新の整合性・dSYM欠落によるTestFlightアップロード失敗を修正

### 2026-07-12〜07-25
- ✅ **90秒モードのTestFlight検証**: 内部テスター3人へ配布完了。初回起動から最初の1セット完了までの秒数（`firstSetSeconds`）を計測し、全ユーザー分をまとめて確認する `firebase/functions/scripts/check-first-set-seconds.js` を追加
- ✅ **90秒モードのUI仕上げ**: Fitingoブランドに統一したデザインへ刷新。全ボタンを拡大、モード名の文字サイズを見出しと揃えて統一、連続日数の炎アイコンをFitingoアイコンに変更、食事/語学モードの動画表示を削除
- ✅ **バージョン管理の整備**: `CFBundleShortVersionString`/`CFBundleVersion` を `project.yml`（XcodeGenのソース・オブ・トゥルース）とInfo.plistで統一し `0.2 (1)` から再起動。`ios/bump_version.sh` でVersion/Build更新を一括化し、Xcodeアーカイブ時（`prebuildScripts`）に自動実行
- ✅ **TestFlightアップロード安定化**: FirebaseFirestoreInternal等のdSYM欠落によるアップロード失敗、WatchアプリAppIconの単一サイズ形式エラー、iPadマルチタスキング必須のオリエンテーション要件エラー、アイコン不足エラーなどApp Store Connect検証まわりの不具合を解消
- ✅ **Fitingo Plusの範囲拡大**: MINDタブを（睡眠スコアのみFree公開だった状態から）GOALタブと同じ完全ロック方式に変更。ROUTINページのXPカード・到達度カレンダーもPlus限定化。SETUPのタブ設定でGOAL/MINDタブをTOMOタブの下へ再配置
- ✅ **AI食事フォトログをFreeにも一部解放**: 1日1回までを上限にFreeユーザーでも利用可能に。TOMOフィードへの公開はデフォルトON
- ✅ **Routinページ刷新**: 日次到達度％を記録し週次・月次カレンダーで表示、XPポイントカードをタップでインライン展開、カロリー収支カードを削除し到達度計算をスパイラル中央と統一
- ✅ **SETUP画面の再構成**: 「詳細設定」を新設しテーマ・メニュー・AI・Watch・連動アプリ・SNS設定を集約、タブ設定はメイン画面に残しつつ通知バナー移動・見出し整理
- ✅ **バグ修正各種**: ポイント/ストリークの二重加算と週起算日の不一致を修正、90秒モードのセット記録保存失敗を握りつぶさないよう修正、SETUP画面の水分目標保存不具合を修正、スパイラル表示のたびにGood Job演出が誤発火する不具合を修正、Web版iOS起動ボタンが実際にはアプリを開けていなかったバグを修正（未公開のためTestFlightへフォールバック）
- ✅ **kedu**: EDU週間ランキングに日別の再生ポイント内訳を追加

### 2026-07（a.1.7.x系）
- ✅ **Good Job! 称賛演出**: 禁酒・勉強・語学などその日のタスクを完了すると、マスコットと称賛メッセージのオーバーレイでやる気を維持（iOS/Web）
- ✅ **ヘルプに「Fitingoの約束」とFAQ**: プレスリリース型のブランドメッセージと購入前FAQ 10問をiOS/Webのヘルプ先頭に掲載
- ✅ **TOMOフィード再生ハート**: 友達の投稿を再生するとハート+1、再生した側にもポイント+10（a.1.7.10）
- ✅ **「今度こそ、続く」ランディングページ**: Web の最初の画面をブランドLPに刷新（a.1.7.1）
- ✅ **90秒モードのボタン化**: 上のコンテンツ窓・中心ボタン・バッジの3か所どこを押しても開始。モード別メッセージ（始める/計測する/撮る/記録する）に統一、FIT→DIET→FOOD→EDU順
- ✅ **GIF描画の高速化**: バックグラウンド事前デコード + NSCacheキャッシュで、90秒モードのGIFがサクサク・高画質に
- ✅ **AI APIキー廃止（サーバー代理）**: `aiProxy` Cloud Functionが代理呼び出し。登録直後からAPIキー設定なしでAI機能が使える。日次・カテゴリ別クォータ + 10日以降はPlus誘導
- ✅ **Secret Manager移行**: `functions:config`（2027年3月廃止予定）から脱却、`OPENAI_API_KEY`をSecret Managerで管理
- ✅ **週次AIレポート共有カード**: `fit.ktrips.net/r/{id}` で未ログインでも閲覧可能なURL付き共有
- ✅ **継続コホート計測**: 7/30/90日継続率をCloud Functionsで集計、LPに公開統計を表示
- ✅ **90日再検査チャレンジLP**: 健康診断で「要改善」だった人向けの未ログイン登録・PV計測
- ✅ **MINDタブ部分開放**: 睡眠スコアはFree、詳細分析（HRV・回復提案）はPlus限定のぼかしプレビュー+ロック
- ✅ **フォトログ二重登録バグ修正**: 新規アップロード時にHealthKitへカロリー等が2回登録される不具合を修正

### a.0.11.4 (2026-05-29)
- ✅ **Mandala スパイラルチャート** (iOS): 全目標を渦巻き曼荼羅で可視化。完了ノードは光るリング表示、未完了はフェード、中央に全体達成率%
- ✅ **HRVグラフ** (iOS): MINDタブで心拍変動のトレンドグラフを表示
- ✅ **呼吸UI強化** (iOS): ガイド付き呼吸セッションにアニメーション視覚フィードバック

### v0.10.5 (2026-05-23)
- ✅ **GIFフォームアニメ**: スクワット・ランジ実施中に正しいフォームのGIFアニメを表示（iOS・Watch）
- ✅ **GoalView 大幅拡張**: 週間消費/摂取傾向チャート・AIによるカロリー目標逆算
- ✅ **Web — MIND・食事・Diet Goal**: HRVストレス分析・回復提案、食事/水分記録、Diet Goal管理をWebに追加

### v0.9.23 (2026-05-22)
- ✅ **下部メニュー刷新**: カスタムタブバーへ変更し `ROUTIN` / `FIT` / `MIND` / `FOOD` / `GOAL` / `TOMO` を表示
- ✅ **MINDタブ追加**: HRV・ストレス指数と回復提案を表示
- ✅ **Diet Goalタブ追加**: 目標体重・体脂肪率・カロリー計画をタイムラインで表示

### v0.6.0 (2026-05-15)
- ✅ **PFCバランス分析・睡眠スコア分析** (iOS): HealthKitから自動スコア化
- ✅ **フォトログ改善**: JSON解析の堅牢化、全LLMのエラーハンドリング強化

### v0.5.0 以前
- ✅ アチーブメント・リーダーボード（Web）、Apple Watch完全対応、HealthKit統合、週間目標・90日チャレンジ、リアルタイム同期

---

## 🔐 環境変数

### Web (.env)
```bash
VITE_FIREBASE_API_KEY=
VITE_FIREBASE_AUTH_DOMAIN=kfitapp.firebaseapp.com
VITE_FIREBASE_PROJECT_ID=kfitapp
VITE_FIREBASE_STORAGE_BUCKET=
VITE_FIREBASE_MESSAGING_SENDER_ID=
VITE_FIREBASE_APP_ID=
```

### iOS
`GoogleService-Info.plist` をFirebaseコンソールからダウンロード

### Firebase Functions Secrets
```bash
firebase functions:secrets:set OPENAI_API_KEY
```

---

## 🚢 デプロイ

### Web → Firebase Hosting
```bash
cd web && npm run build
firebase deploy --only hosting
```

### Cloud Functions
```bash
firebase deploy --only functions
```

### iOS TestFlight
```bash
cd ios
./bump_version.sh          # Build 番号を +1（project.yml と Info.plist を同時更新）
xcodegen generate && pod install
# Xcode: Product → Archive → Distribute App → App Store Connect
# または xcodebuild archive / -exportArchive のあと altool --upload-app
```

現行の TestFlight: **1.2 (Build 20)**（2026-11-29 アップロード、処理完了）

---

## 🧪 開発

```bash
# Web
npm run dev          # 開発サーバー
npm run build        # ビルド
npm run type-check   # TypeScript
npm run lint         # ESLint

# iOS
# Watch設定：WatchHealthKitManager.swift は Xcode で手動追加（XCODE_SETUP.md 参照）
```

---

## 📊 パフォーマンス指標

| 指標 | 最適化前 | 最適化後 | 改善率 |
|------|---------|---------|-------|
| iOS初回読み込み | 1.2s | 0.8s | 33% |
| iOSキャッシュ | 0.8s | 0.15s | 81% |
| Web初回読み込み | 1.5s | 1.0s | 33% |
| Webキャッシュ | 1.0s | 0.2s | 80% |
| Firestoreクエリ | 8回 | 3回 | 63% |
| Web メインJS | 747KB | 74KB | 90%削減 |
| Web フォーム動画（5本） | 17.7MB | 4.6MB | 74%削減 |
| iOS Assets.xcassets | 54MB | 6.2MB | 89%削減 |
| Watch通信 | 100% | 30% | 70%削減 |

---

## 🗺️ ロードマップ

戦略プランの詳細: [docs/SamBezThieMuskJobs_plan.md](docs/SamBezThieMuskJobs_plan.md)

### 短期（次のアクション）
- [x] 90秒モードをTestFlightで内部テスター3人に配布
- [ ] firstSetSecondsの計測結果を確認（全員120秒以内に1セット完了しているか判定）
- [ ] 90日再検査チャレンジLPをSNSに投稿し、登録率を検証
- [ ] App Store Connectにストア文言を反映
- [ ] AIクォータ残回数の常時表示UI

### 中期
- [ ] 90日再検査チャレンジの同期コホート機能とアプリ接続
- [ ] 健診ニッチ向けコンテンツ量産（書籍パイプライン汎用化）
- [ ] iOS/Watchアチーブメント・リーダーボードUI

### 長期
- [ ] 隣接ニッチ拡張（産後・単身赴任・更年期）
- [ ] 法人プラン（健康経営・ジム向け）

---

## 📄 ライセンス

MIT License

## 👤 作者

**Ktrips**
GitHub: [@ktrips](https://github.com/ktrips)

---

*Updated: 2026-10-27*
