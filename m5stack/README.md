# Fitin on M5Stack CoreS3

Fitingo のマスコット **Fitin（フィッティン）** を、M5Stack CoreS3 上の Muse ガジェットとして動かすファームウェア差分です。

ベースは Meta の [muse-gadget-sdk](https://github.com/facebookincubator/muse-gadget-sdk)（Apache-2.0）。このフォルダは **Fitin 用の上書きファイルだけ** を持ちます。SDK 本体や SDK トークンは含めません。

## できること

- キャラ選択: **Muse** / **Fitin**（ヘッダーの名前をタップ、または SETTING）
- 画面は 3 枚: 右スワイプで **GO**、中央がホーム、左スワイプで SETTING
- GO: スクワット、歩数、心拍（Port B）、カメラ、Timers（瞑想/ストレッチ/ヨガ）、Health
- 前面カメラで写真。Health では顔写真のあとに心拍を測り、活動と合わせて Muse が Good / So so / Bad と対応策を出す
- BMI270 でスクワット 20 回完了。歩数はポケットに入れても止まらず、スリープ中も計測が続く
- Health ポイント（スクワット・**10歩で1点**・タイマー・10回なでる）
- 1日 60 点以上で達成。ヘッダー `H94(D1)` は今日の点と連続日。タップで Health チェック
- SETTING → **Sensors**: Camera / HR sensor / Sound のオンオフ
- 歩数・距離・活動カロリー・スクワット・平均心拍・タイマー時間・当日点・累計点を microSD の `FITIN.CSV` にその日の行として更新
- キャラは連続達成するほど大きく逞しく、今日の点が少ないと薄い色・溜まると濃い色
- 日付・時刻・Wi-Fi・バッテリーはヘッダー右詰め
- Muse の返事や Health 診断は日本語で、ゴシック体（Noto Sans JP）で画面に出せる

CoreS3 に振動モーターはないため、うるさいスピーカーランブルは出さず、完了時などは短い可愛いチャープだけにしています。

## 操作方法

画面は横 320×240。中央がホーム（キャラ）、**右にスワイプ**で GO、**左にスワイプ**で SETTING。

### 話しかける

側面の **PWR** を押しているあいだ話す。離すと Muse / Fitin が答え、画面にキャプションが出ます。Muse アプリ（Developer mode）で `MuseGadget` としてペアし、SDK トークンがデバイスに入っている必要があります。

### ホームのヘッダー

右詰めの帯に、左から次の順です。

| 表示 | 操作 |
|---|---|
| **Muse**（ラベンダー） / **Fitin**（グリーン） | タップでキャラ切替 |
| **H94(D1)** | 今日の Health 点と連続達成日。タップで Health チェック |
| 日付・時刻 | 表示のみ |
| Wi-Fi・バッテリー | 表示のみ |

キャラはストリーク 0 日だと小さめ、7 日で最大。今日の Health 点が少ないと色が薄く、60 点付近で本色、それ以上はさらに濃くなります。

### ホームの四隅

キャラの四隅のアイコンで、GO と同じ動作をすぐ始められます。

| 位置 | マーク | 動作 |
|---|---|---|
| 左上 | 足 | **Steps**。止まっているときはタップで開始。計測中は画面を約 2.5 秒長押しして足マークを出し、その足を約 2 秒長押しで一時停止。止まっているときに長押しで終了し、その歩数を今日の合計へ加算（10歩=1点） |
| 右上 | カメラ | Camera ファインダー（SETTING → Sensors でカメラ Off のときは非表示）。画面タップで 3・2・1 のあと撮影。左上の戻るでホームへ |
| 左下 | 時計 | Mindful 1分タイマー |
| 右下 | ハート | Health 診断。カメラ On なら画面タップで 3・2・1 のあと顔写真。HR Sensor On なら続けて Port B で心拍を測ってから診断 |

中央のキャラをタップするとなでられます。10 回でハート +10 点（上限 20）。歩数を測っているあいだは誤タップ防止のため効きません。キャラを **3 秒以上長押し**すると、GitHub / Facebook / Instagram の QR が出ます。タップで閉じます。

### Steps（歩数）

ポケットに入れたまま歩き続けられるようにしています。

1. **開始** — ホーム左上の足、または GO の Steps をタップ
2. **計測中** — 画面全体のタップやスワイプは効かない。ポケットの押し込みでは止まらない。画面がスリープしても歩数は続く
3. **一時停止** — 画面を約 2.5 秒長押しすると左上に足マークが出る。その足を約 2 秒長押し。ポケットの押し込みでは止まらない。スリープ中も同じ（先に起こすだけで計測は続く）
4. **再開** — 一時停止中に足または GO の Steps をタップ
5. **終了** — 一時停止中に足または GO の Steps を長押し。その回の歩数を今日の合計へ加算（10歩=Health 1点）。歩幅 0.75 m で距離を出し、距離から活動カロリー（約 50 kcal/km）を出す。結果は画面に残り、その日の合計距離とカロリーは SD の `FITIN.CSV` に書く

### Camera（カメラ）

前面の GC0308。SETTING → Sensors の **Camera** が On のときだけ使えます。Off にするとホーム右上のシャッターと GO の Camera が消え、Health は顔写真なしで診断します。

1. ホーム右上のカメラ、または GO の **Camera** をタップ → ファインダー
2. 画面をタップすると大きく **3・2・1**、そのあと撮影
3. 写真を Muse に送り、写っているものを説明する
4. 左上の戻るでホームへ

Health から開いたファインダーも同じです（タップでカウントダウン）。

### HR（心拍）

本体右側面の **Port B**（Grove）に心拍センサーを繋ぎます。SETTING → Sensors の **HR sensor** が On のときだけ使えます。Off にすると GO の HR ボタンが消え、Health は心拍を測りません。

| センサー | 配線 |
|---|---|
| M5Stack Unit Heart（MAX30100 / MAX30102） | I2C。G8=SDA、G9=SCL |
| アナログ脈波センサー | 信号を G8 へ |

1. GO の **HR** をタップするとホームへ戻る
2. センサーに指を乗せる。画面に `FINGER ON` → `HOLD` → `HR 74 BPM`
3. 脈が取れたら BPM を表示（目安 4〜10 秒）。もう一度 HR を押すと中止
4. 結果は Health 診断の材料にも使う

### Health（健康診断）

今日の活動（歩数・スクワット・タイマー・なでる）と、任意で顔写真・心拍から、Muse が今の状態を出します。ヘッダーの **H94(D1)**、ホーム右下のハート、GO の **Health** のどれでも始まります。

順番は次のとおりです。使わないセンサーは SETTING → Sensors で Off にするとその段を飛ばします。

1. **Camera On** — ファインダー。画面タップで 3・2・1 のあと顔写真
2. **HR sensor On** — 「心拍を測ります / 指を乗せて」。Port B に指を乗せる
3. Muse が **Good / So so / Bad** と、短い日本語の対応策を画面に出す

Wi-Fi や Muse が使えないときは、その日の点数からローカルで Good / So so / Bad を出します。

### GO（右スワイプ）

ボタンを押すとすぐ始まり、ホームへ戻ります。計測中は画面ロックのため GO へスワイプできません。一時停止してから操作します。

| ボタン | 操作 |
|---|---|
| **Steps** | 上の「Steps（歩数）」と同じ。タップで開始/再開、長押しで終了。距離とカロリーも記録 |
| **Squats** | 胸のあたりで持つ。タップで開始/一時停止、長押しでゼロ終了。20 回で完了 |
| **HR** | SETTING → Sensors で HR Sensor が On のとき表示。Port B の心拍センサーに指をのせる。脈が取れたら BPM を表示。もう一度押すと中止 |
| **Timers** | タップして Mindful（1分）/ Stretch（3分）/ Yoga（5分）を選ぶ |
| **Camera** | SETTING → Sensors でカメラ On のとき表示。タップでファインダー。左上の戻るでホームへ。画面をもう一度タップすると、大きく 3・2・1 が出たあと撮影し、Muse が写っているものを説明 |
| **Health** | カメラ On ならファインダー → 3・2・1 → 顔写真。HR Sensor On ならそのあと Port B で心拍。最後に Muse が Good / So so / Bad と対応策を表示。どちらも Off なら活動だけから診断 |

タイマーの途中・終了は短いチャープだけ（うるさいビープは出さない）。

### SETTING（左スワイプ）

ホームから左スワイプ。Bluetooth の下に **Sensors** があります。

| 項目 | 内容 |
|---|---|
| Wi-Fi / Muse / Bluetooth | ネットワークとペアリング |
| Character | Muse / Fitin。ヘッダーの名前タップでも切替 |
| **Sensors** | **Camera** オン/オフ。**HR sensor** オン/オフ。**Sound**（スピーカー・音量・マイク） |
| Sleep / Battery / Timers | スリープ時間、電池、タイマーの別名入口 |

Camera を Off にすると右上のシャッターが消え、Health は顔写真なし。HR sensor を Off にすると GO の HR が消え、Health は心拍を測らない。

### SDカード

底面の microSD（FAT32）に、その日の記録を **1 ファイルで更新**します。カードが無いときは本体メモリ（NVS）に当日分だけ残ります。接点を画面と同じ向きにして挿します。

ファイル: `/FITIN.CSV`

| 列 | 内容 |
|---|---|
| **date** | 日付（YYYY-MM-DD） |
| **steps** | その日の歩数合計 |
| **squats** | その日のスクワット回数 |
| **hr_avg** | その日に測った心拍の平均（回/分）。未計測は 0 |
| **timer_s** | 瞑想・ストレッチ・ヨガを完了した秒の合計 |
| **points** | その日の Health 点 |
| **points_total** | その日までの累計点（当日を含む） |
| **dist_m** | その日の合計移動距離（メートル。歩幅 0.75 m） |
| **kcal** | その距離からの活動カロリー（約 50 kcal/km） |

同じ日付の行は上書きします。日付が変わると新しい行を足します。パソコンにカードを挿せば表計算ソフトで開けます。

## ビルド

必要: ESP-IDF v6、USB 接続した M5Stack CoreS3。

```bash
# 1. Meta SDK を隣に置く（初回のみ）
git clone https://github.com/facebookincubator/muse-gadget-sdk.git ../muse-gadget-sdk

# 2. この差分を SDK に重ねる
./sync_to_sdk.sh ../muse-gadget-sdk

# 3. ビルドして書き込む
. "$HOME/esp/esp-idf-v6/export.sh"
cd ../muse-gadget-sdk/esp32
idf.py -B build-muse-m5stack-cores3 build
idf.py -B build-muse-m5stack-cores3 -p /dev/cu.usbmodem1101 flash
```

シリアルポートは環境で変わります（`ls /dev/cu.usbmodem*`）。

### SDK トークン

[gadgets.muse.ai](https://gadgets.muse.ai/settings/sdk-tokens) のトークンは **デバイスの NVS にだけ** 入れてください。リポジトリや `sdkconfig` に書かないこと。

Muse アプリ（Developer mode）から `MuseGadget` としてペアします。

## ローカルからの再同期

`../muse-gadget-sdk` で開発した変更を、この Fitingo リポジトリへ取り込む:

```bash
./sync_from_sdk.sh ../muse-gadget-sdk
```

## ライセンス

- `firmware/` のうち Meta SDK 由来のファイル: Apache-2.0（上流の著作権表示を維持）
- Fitin 向けの追加（スクワット、Health、キャラ選択など）: kfit と同じ MIT
