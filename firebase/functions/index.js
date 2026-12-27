const functions = require('firebase-functions');
const admin = require('firebase-admin');
const jwt = require('jsonwebtoken');

admin.initializeApp();
const db = admin.firestore();

// Fitingo Plus（App Store 購入の検証・管理者プロモ・期限切れ処理）— plus.js
const plus = require('./plus');
const { plusStatusFromData } = plus;
exports.verifySubscription = plus.verifySubscription;
exports.setPromoUser = plus.setPromoUser;
exports.listPromoUsers = plus.listPromoUsers;
exports.appStoreNotifications = plus.appStoreNotifications;
exports.expirePlusDaily = plus.expirePlusDaily;

// 有料書籍の本文配信（Plus のみ全文）— books.js
const books = require('./books');
exports.createBookToken = books.createBookToken;
exports.getBook = books.getBook;

// ===== STREAK HELPERS =====
// The streak counter increments the moment a day first crosses either bar
// (XP >= 100 or achievement % >= 60) — not at day's end. A day that never
// crosses the bar simply isn't counted; streak is never reset to 0, so
// crossing the bar again on a later day resumes counting from wherever the
// streak left off.

// Calendar day key (yyyy-MM-dd) in Asia/Tokyo, matching the device-local
// dayKey the iOS client uses for its daily summary docs.
function jstDayKey(date) {
  const jst = new Date(date.toLocaleString('en-US', { timeZone: 'Asia/Tokyo' }));
  return `${jst.getFullYear()}-${String(jst.getMonth() + 1).padStart(2, '0')}-${String(jst.getDate()).padStart(2, '0')}`;
}

// 節目日数: 5,10,20,50,75,100,150,200、それ以降は50日毎（250, 300, ...）。
// 到達した瞬間だけtrueになる（streakは1日1回しか増えないため、この判定は
// 「増分後の値がちょうど節目と一致するか」でよく、跨ぎ判定は不要）。
const STREAK_MILESTONES = [5, 10, 20, 50, 75, 100, 150, 200];
const STREAK_MILESTONE_BONUS = 100;
function isStreakMilestone(streak) {
  return STREAK_MILESTONES.includes(streak) || (streak > 200 && streak % 50 === 0);
}

// Increments streak at most once per calendar day, guarded by
// streakLastCountedDay so concurrent triggers (an exercise write and a
// summary write landing close together) can't double-count the same day.
// When the new streak value lands exactly on a milestone (see
// isStreakMilestone), also awards a one-time +100 point bonus and sets
// pendingStreakMilestone so the iOS app can show a celebration screen
// (cleared by the client via clearPendingStreakMilestone() once shown).
async function incrementStreakOnceForDay(userRef, dayKey) {
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(userRef);
    const profile = snap.data() || {};
    if (profile.streakLastCountedDay === dayKey) return; // already counted today
    const newStreak = (profile.streak || 0) + 1;
    const update = {
      streak: newStreak,
      streakLastCountedDay: dayKey,
    };
    if (isStreakMilestone(newStreak)) {
      update.pendingStreakMilestone = newStreak;
      update.totalPoints = admin.firestore.FieldValue.increment(STREAK_MILESTONE_BONUS);
    }
    tx.update(userRef, update);
  });
}

// ===== POINTS CALCULATION =====
// Single source of truth: triggered when any exercise is recorded (web or iOS)
// Handles base points + form bonus + streak bonus + first-exercise-of-day bonus
exports.calculatePoints = functions.firestore
  .document('users/{userId}/completed-exercises/{exerciseId}')
  .onCreate(async (snap, context) => {
    const { userId } = context.params;
    const exerciseData = snap.data();

    try {
      const now = exerciseData.timestamp?.toDate
        ? exerciseData.timestamp.toDate()
        : new Date();
      const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0);
      const todayEnd   = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 59, 999);
      const userRef = db.collection('users').doc(userId);

      // 3つの読み取りは互いに独立している（このドキュメント自体は onCreate 時点で
      // 既にコミット済みなので、todaySnapshot の並列実行タイミングに関わらず含まれる）ため、
      // 直列awaitではなく並列実行してレイテンシを削減する。全運動記録のたびに
      // 実行される最も呼び出し頻度の高い関数のため効果が大きい。
      const [exerciseDoc, userDoc, todaySnapshot] = await Promise.all([
        db.collection('exercises').doc(exerciseData.exerciseId).get(),
        userRef.get(),
        db.collection('users').doc(userId)
          .collection('completed-exercises')
          .where('timestamp', '>=', admin.firestore.Timestamp.fromDate(todayStart))
          .where('timestamp', '<=', admin.firestore.Timestamp.fromDate(todayEnd))
          .limit(2) // "1件だけか、複数か" の判定にしか使わないため2件で十分
          .get(),
      ]);

      if (!exerciseDoc.exists) {
        console.error(`Exercise ${exerciseData.exerciseId} not found`);
        return null;
      }
      const exercise = exerciseDoc.data();

      // ── Base points ──────────────────────────────────────────────────────────
      let points = exerciseData.reps * exercise.basePoints;

      // ── Form bonus: +10% if formScore >= 90 (iOS motion sensor) ─────────────
      if (exerciseData.formScore && exerciseData.formScore >= 90) {
        points = Math.round(points * 1.1);
      }

      // ── Streak bonus: +5% per consecutive day (max +50%) ─────────────────────
      // The streak value used for this bonus reflects the day so far — it may
      // still tick up later in this same function call if this exercise pushes
      // today's XP over 100 (see below). Just read the current value here.
      const profile = userDoc.data() || {};

      const streak = profile.streak || 0;
      const streakMultiplier = Math.min(1 + streak * 0.05, 1.5);
      points = Math.round(points * streakMultiplier);

      // ── First-exercise-of-day bonus: +20% ─────────────────────────────────────
      if (todaySnapshot.size === 1) {
        // This document is the only one today → first exercise of day
        points = Math.round(points * 1.2);
      }

      // ── Write to Firestore (increment to avoid race conditions) ───────────────
      await userRef.update({
        totalPoints: admin.firestore.FieldValue.increment(points),
        lastActiveDate: admin.firestore.Timestamp.fromDate(now),
      });

      // Store actual earned points back on the exercise record for history display
      await snap.ref.update({ pointsEarned: points });

      // ── Streak: count today the moment cumulative exercise XP crosses 100 ────
      // exerciseXP is a running total kept on the daily summary doc so this
      // never needs a range query (and can't be thrown off by timezone-boundary
      // mismatches the way a "today" query on the timestamp field would be).
      const dayKey = jstDayKey(now);
      const summaryRef = userRef.collection('summaries').doc(`daily-${dayKey}`);
      const todayExerciseXP = await db.runTransaction(async (tx) => {
        const summarySnap = await tx.get(summaryRef);
        const newXP = (summarySnap.exists ? (summarySnap.data().exerciseXP || 0) : 0) + points;
        tx.set(summaryRef, { exerciseXP: newXP }, { merge: true });
        return newXP;
      });
      if (todayExerciseXP >= 100) {
        await incrementStreakOnceForDay(userRef, dayKey);
      }

      console.log(`[calculatePoints] user=${userId} base=${exerciseData.reps * exercise.basePoints} earned=${points} streak=${streak} todayExerciseXP=${todayExerciseXP}`);
      return null;
    } catch (error) {
      console.error('Error calculating points:', error);
      throw error;
    }
  });

// ===== STREAK: ACHIEVEMENT%/XP CROSSING (real-time) =====
// Fires whenever a daily summary doc (users/{uid}/summaries/daily-{yyyy-MM-dd})
// is written — i.e. whenever the iOS dashboard recomputes today's mandala
// completion % / XP. The moment either crosses its bar (percent >= 60 or
// achievementXP >= 100) that day is counted immediately, guarded so it only
// ever counts once (see incrementStreakOnceForDay). This is the "achievement
// %" half of the streak rule; the "exercise XP" half is handled inline in
// calculatePoints above so it counts the instant XP crosses 100 even before
// the dashboard has recomputed the summary for the day.
exports.evaluateStreakOnSummaryWrite = functions.firestore
  .document('users/{userId}/summaries/{summaryId}')
  .onWrite(async (change, context) => {
    const { userId, summaryId } = context.params;
    if (!summaryId.startsWith('daily-') || !change.after.exists) return null;

    const data = change.after.data() || {};
    const percent = data.achievementPercent || 0;
    const xp = data.achievementXP || 0;
    if (percent < 60 && xp < 100) return null;

    const dayKey = summaryId.slice('daily-'.length);
    await incrementStreakOnceForDay(db.collection('users').doc(userId), dayKey);
    return null;
  });

// ===== ACHIEVEMENT CHECKING =====
exports.checkAchievements = functions.firestore
  .document('users/{userId}/completed-exercises/{exerciseDoc}')
  .onCreate(async (snap, context) => {
    const { userId } = context.params;

    try {
      const userRef = db.collection('users').doc(userId);
      const achievementsRef = userRef.collection('achievements');
      const ACHIEVEMENT_COUNT = 7;

      const earnedAchievements = await achievementsRef.get();
      const earnedIds = new Set(earnedAchievements.docs.map((d) => d.id));

      // 全実績を獲得済みなら、completed-exercises 全件読み取りすら不要
      // （書き込みのたびに毎回フルスキャンしていたコストを回避）
      if (earnedIds.size >= ACHIEVEMENT_COUNT) return null;

      const userDoc = await userRef.get();
      const userProfile = userDoc.data();

      // completed-exercises の全件取得は、実際に必要な実績チェックが
      // 発生するまで遅延させ、1回の呼び出しにつき最大1回のみ実行する
      // （以前は early_bird 用にもう一度同じ全件取得をしていた）
      let allExercisesPromise = null;
      const getAllExercises = () => {
        if (!allExercisesPromise) {
          allExercisesPromise = userRef.collection('completed-exercises').get();
        }
        return allExercisesPromise;
      };

      const achievementsList = [
        {
          id: 'early_bird',
          name: 'Early Bird',
          description: '9時前に10回トレーニング達成',
          check: async () => {
            const docs = await getAllExercises();
            let count = 0;
            docs.forEach((doc) => {
              const t = doc.data().timestamp?.toDate?.();
              if (t && t.getHours() < 9) count++;
            });
            return count >= 10;
          },
        },
        {
          id: 'form_master',
          name: 'Form Master',
          description: 'フォームスコア90以上を50回達成',
          check: async () => {
            const docs = await getAllExercises();
            let n = 0;
            docs.forEach((doc) => {
              if (doc.data().formScore >= 90) n++;
            });
            return n >= 50;
          },
        },
        {
          id: 'iron_will',
          name: 'Iron Will',
          description: '30日連続達成',
          check: async () => (userProfile.streak || 0) >= 30,
        },
        {
          id: 'century_club',
          name: 'Century Club',
          description: '1日100rep以上',
          check: async () => {
            const now = snap.data().timestamp?.toDate?.() || new Date();
            const start = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0);
            const end   = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 23, 59, 59);
            const docs = await userRef.collection('completed-exercises')
              .where('timestamp', '>=', admin.firestore.Timestamp.fromDate(start))
              .where('timestamp', '<=', admin.firestore.Timestamp.fromDate(end))
              .get();
            let total = 0;
            docs.forEach((d) => { total += d.data().reps || 0; });
            return total >= 100;
          },
        },
        {
          id: 'pushup_master',
          name: 'Push Master',
          description: 'プッシュアップ累計500rep',
          check: async () => {
            const docs = await getAllExercises();
            let n = 0;
            docs.forEach((d) => {
              if (d.data().exerciseId === 'pushup') n += d.data().reps || 0;
            });
            return n >= 500;
          },
        },
        {
          id: 'squat_destroyer',
          name: 'Quad Destroyer',
          description: 'スクワット累計500rep',
          check: async () => {
            const docs = await getAllExercises();
            let n = 0;
            docs.forEach((d) => {
              if (d.data().exerciseId === 'squat') n += d.data().reps || 0;
            });
            return n >= 500;
          },
        },
        {
          id: 'situp_master',
          name: 'Core Strength',
          description: 'シットアップ累計500rep',
          check: async () => {
            const docs = await getAllExercises();
            let n = 0;
            docs.forEach((d) => {
              if (d.data().exerciseId === 'situp') n += d.data().reps || 0;
            });
            return n >= 500;
          },
        },
      ];

      for (const achievement of achievementsList) {
        if (!earnedIds.has(achievement.id)) {
          const isEarned = await achievement.check();
          if (isEarned) {
            await achievementsRef.doc(achievement.id).set({
              name: achievement.name,
              description: achievement.description,
              earnedDate: admin.firestore.Timestamp.now(),
              tier: 'gold',
            });
            console.log(`[checkAchievements] unlocked ${achievement.id} for user ${userId}`);
          }
        }
      }

      return null;
    } catch (error) {
      console.error('Error checking achievements:', error);
      throw error;
    }
  });

// ===== LEADERBOARD AGGREGATION =====
exports.generateWeeklyLeaderboard = functions.pubsub
  .schedule('every sunday 23:59')
  .timeZone('UTC')
  .onRun(async () => {
    try {
      const now = new Date();
      const weekNumber = getWeekNumber(now);
      const period = `week-${now.getFullYear()}-${String(weekNumber).padStart(2, '0')}`;

      const usersSnapshot = await db.collection('users').get();
      const weekStart = getWeekStart(now);
      const weekEnd   = new Date(weekStart.getTime() + 7 * 86400000);

      // ユーザーごとのクエリを直列awaitしていたため、ユーザー数が多いほど
      // 実行時間が線形に伸びていた（N+1）。独立したクエリなので並列実行する。
      const entries = (await Promise.all(usersSnapshot.docs.map(async (userDoc) => {
        const userId = userDoc.id;
        const profile = userDoc.data();

        const weekDocs = await db
          .collection('users').doc(userId)
          .collection('completed-exercises')
          .where('timestamp', '>=', weekStart)
          .where('timestamp', '<', weekEnd)
          .get();

        let weeklyPoints = 0;
        weekDocs.forEach((d) => { weeklyPoints += d.data().pointsEarned || d.data().points || 0; });

        return weeklyPoints > 0 ? { userId, username: profile.username, points: weeklyPoints } : null;
      }))).filter((e) => e !== null);

      entries.sort((a, b) => b.points - a.points);

      const leaderboardRef = db.collection('leaderboards').doc(period);
      const batch = db.batch();

      for (let i = 0; i < entries.length; i++) {
        const rank = i + 1;
        let bonus = 0;
        if (rank === 1) bonus = 500;
        else if (rank === 2) bonus = 300;
        else if (rank === 3) bonus = 200;
        else if (rank <= 10) bonus = 50;

        batch.set(leaderboardRef.collection('entries').doc(entries[i].userId), {
          ...entries[i],
          rank,
          bonusPoints: bonus,
          timestamp: admin.firestore.Timestamp.now(),
        });

        if (bonus > 0) {
          batch.update(db.collection('users').doc(entries[i].userId), {
            totalPoints: admin.firestore.FieldValue.increment(bonus),
          });
        }
      }

      await batch.commit();
      console.log(`[leaderboard] generated ${period}`);
      return null;
    } catch (error) {
      console.error('Error generating leaderboard:', error);
      throw error;
    }
  });

// ===== ACHIEVEMENT HISTORY RETENTION =====
// 週次・月次到達度カレンダー用に、当月＋前月（2ヶ月分）より前の月の到達度
// （summaries/daily-{yyyy-MM-dd}.achievementPercent）の平均を
// summaries/monthly-avg-{yyyy-MM} に集計する。iOS は保持期間より前の月をこの平均値で表示する
// （保持月数は iOS 側 DashboardView.achievementHistoryRetentionMonths と揃えること）。
//
// 日次ドキュメントは変更・削除しない。以前の設計では集計後に日次の achievementPercent を
// 削除していたが、日次ドキュメントの更新は evaluateStreakOnSummaryWrite を起動し、
// 過去日の XP が基準以上だと連続記録が誤って加算されるため、書き込まない方式にした。
const ACHIEVEMENT_HISTORY_RETENTION_MONTHS = 2;

// 保持期間より前の「まだ集計されていない月」を1回の実行で最大何ヶ月分まで遡るか。
// 集計済みの月（monthly-avg が存在）はスキップする（冪等）。
// 毎日実行する: 月1回だと、その日に失敗したり月初より後にデプロイしたりすると翌月まで平均が作られないため、
// 集計漏れの月を翌日には取り戻す（集計済みの月は読み取り1回でスキップするだけ）。
// iOS も monthly-avg が無い月は日別の記録から平均を計算して表示する。
const ACHIEVEMENT_AGGREGATE_BACKLOG_MONTHS = 12;

exports.aggregateMonthlyAchievement = functions
  .runWith({ timeoutSeconds: 540, memory: '256MB' })
  .pubsub
  .schedule('0 4 * * *') // 毎日 04:00 JST(集計漏れの月を取り戻す)
  .timeZone('Asia/Tokyo')
  .onRun(async () => {
    const now = new Date();

    // 保持境界: 当月から (RETENTION-1) ヶ月前の月初。これより古い月が集計対象。
    const cutoff = new Date(now.getFullYear(), now.getMonth(), 1);
    cutoff.setMonth(cutoff.getMonth() - (ACHIEVEMENT_HISTORY_RETENTION_MONTHS - 1));

    const targetMonthKeys = [];
    for (let i = 1; i <= ACHIEVEMENT_AGGREGATE_BACKLOG_MONTHS; i += 1) {
      const m = new Date(cutoff.getFullYear(), cutoff.getMonth() - i, 1);
      targetMonthKeys.push(`${m.getFullYear()}-${String(m.getMonth() + 1).padStart(2, '0')}`);
    }

    const userRefs = await db.collection('users').listDocuments();
    let aggregated = 0;

    for (const userRef of userRefs) {
      const summariesRef = userRef.collection('summaries');
      for (const monthKey of targetMonthKeys) {
        const avgRef = summariesRef.doc(`monthly-avg-${monthKey}`);
        if ((await avgRef.get()).exists) continue; // 集計済み

        const snap = await summariesRef
          .where(admin.firestore.FieldPath.documentId(), '>=', `daily-${monthKey}-01`)
          .where(admin.firestore.FieldPath.documentId(), '<', `daily-${monthKey}-32`)
          .get();
        const values = snap.docs
          .map((d) => d.data().achievementPercent)
          .filter((v) => typeof v === 'number');
        if (values.length === 0) continue;

        await avgRef.set({
          averageAchievementPercent: Math.round(values.reduce((a, b) => a + b, 0) / values.length),
          daysRecorded: values.length,
          computedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        aggregated += 1;
      }
    }

    const cutoffKey = `${cutoff.getFullYear()}-${String(cutoff.getMonth() + 1).padStart(2, '0')}`;
    console.log(`[aggregateMonthlyAchievement] cutoff=${cutoffKey} users=${userRefs.length} aggregated=${aggregated}`);
    return null;
  });

// ===== UTILITY =====
function getWeekNumber(date) {
  const start = new Date(date.getFullYear(), 0, 1);
  return Math.ceil(((date - start) / 86400000 + start.getDay() + 1) / 7);
}

function getWeekStart(date) {
  const d = new Date(date);
  const day = d.getDay();
  d.setDate(d.getDate() - day + (day === 0 ? -6 : 1));
  d.setHours(0, 0, 0, 0);
  return d;
}

// ===== RETENTION COHORT STATS =====
// 週1回、全ユーザーの retention/summary（クライアントが記録する活動日マップ）から
// 7/30/90 日継続率を集計し、public-stats/retention に公開する。
// LP・90日チャレンジページ・ストア文言の「90日継続率 X%」の唯一のデータソース。
//
// 定義:
//   継続日数 = 活動日マップ上で「3日以上空けずに」続いた期間の最長スパン
//              （この cohort 指標独自の基準。calculatePoints/evaluateStreakOnSummaryWrite
//               が管理するユーザー向け streak カウンター（到達度/XP基準・0にリセットしない）
//               とは別定義なので、streak の仕様変更時もここは追随不要）
//   Dn 継続率 = 初回活動から n 日以上経過したユーザーのうち、
//               継続日数が n 日以上に達した人の割合
exports.computeRetentionStats = functions.pubsub
  .schedule('every monday 03:00')
  .timeZone('Asia/Tokyo')
  .onRun(async () => {
    const MS_DAY = 86400000;
    const today = new Date();
    const MILESTONES = [7, 30, 90];
    const buckets = {};
    MILESTONES.forEach((n) => { buckets[n] = { eligible: 0, reached: 0 }; });

    const userRefs = await db.collection('users').listDocuments();

    // ユーザーごとの retention/summary 読み取りを直列awaitしていたため、
    // ユーザー数が多いほど実行時間が線形に伸びていた（N+1）。
    // 各ユーザーの読み取り・スパン計算は独立しているので並列実行し、
    // buckets への集計だけ後段でまとめて行う。
    const perUserResults = await Promise.all(userRefs.map(async (userRef) => {
      try {
        const snap = await userRef.collection('retention').doc('summary').get();
        if (!snap.exists) return null;
        const data = snap.data() || {};
        const days = Object.keys(data.days || {}).sort();
        if (days.length === 0) return null;

        // 3日猶予の最長継続スパンを計算
        let runStart = new Date(days[0]);
        let prev = new Date(days[0]);
        let longestSpan = 1;
        for (let i = 1; i < days.length; i++) {
          const cur = new Date(days[i]);
          const gap = Math.round((cur - prev) / MS_DAY);
          if (gap > 3) {
            runStart = cur; // 3日超の空白でリセット
          }
          longestSpan = Math.max(longestSpan, Math.round((cur - runStart) / MS_DAY) + 1);
          prev = cur;
        }

        const firstDay = new Date(data.firstActiveDay || days[0]);
        const daysSinceFirst = Math.round((today - firstDay) / MS_DAY);
        return { daysSinceFirst, longestSpan };
      } catch (e) {
        console.error(`retention read failed for ${userRef.id}:`, e);
        return null;
      }
    }));

    for (const result of perUserResults) {
      if (!result) continue;
      for (const n of MILESTONES) {
        if (result.daysSinceFirst >= n) {
          buckets[n].eligible += 1;
          if (result.longestSpan >= n) buckets[n].reached += 1;
        }
      }
    }

    const toStat = (b) => ({
      eligible: b.eligible,
      reached: b.reached,
      rate: b.eligible > 0 ? Math.round((b.reached / b.eligible) * 1000) / 10 : null,
    });

    await db.collection('public-stats').doc('retention').set({
      d7: toStat(buckets[7]),
      d30: toStat(buckets[30]),
      d90: toStat(buckets[90]),
      computedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    console.log('Retention stats:', JSON.stringify({
      d7: toStat(buckets[7]), d30: toStat(buckets[30]), d90: toStat(buckets[90]),
    }));
    return null;
  });

// ===== RETENTION DIAGNOSTICS（Admin専用） =====
// firebase/functions/scripts/check-retention-status.js のロジックを callable 化したもの。
// Firestore rules ではユーザーは自分のドキュメントしか読めないため、全ユーザー横断の
// 診断はサービスアカウント権限を持つ Cloud Function 経由でのみ可能。
// 呼び出し元は SettingsView / PremiumView の管理者パネル（plus.isAdmin 表示時のみ）。
const RETENTION_ADMIN_EMAIL = 'kenichiyoshida13@gmail.com';

exports.getRetentionDiagnostics = functions
  .runWith({ timeoutSeconds: 60, memory: '256MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }
    const email = (context.auth.token.email || '').toLowerCase();
    if (email !== RETENTION_ADMIN_EMAIL.toLowerCase()) {
      throw new functions.https.HttpsError('permission-denied', 'このレポートはAdminのみ閲覧できます');
    }

    const userRefs = await db.collection('users').listDocuments();

    const rows = await Promise.all(userRefs.map(async (userRef) => {
      try {
        const [userSnap, summarySnap] = await Promise.all([
          userRef.get(),
          userRef.collection('retention').doc('summary').get(),
        ]);
        const profile = userSnap.data() || {};
        const hasRetentionData = summarySnap.exists;
        const retention = hasRetentionData ? summarySnap.data() : {};

        const totalPoints = profile.totalPoints || 0;
        const streak = profile.streak || 0;
        const firstSetSeconds = typeof retention.firstSetSeconds === 'number' ? retention.firstSetSeconds : null;
        const firstActiveDay = retention.firstActiveDay || null;
        const totalActiveDays = retention.totalActiveDays || 0;
        const platforms = Object.keys(retention.platforms || {}).filter((k) => retention.platforms[k]);
        const firstPlatform = retention.firstPlatform || null;
        const lastPlatform = retention.lastPlatform || null;
        const firstSource = retention.firstSource || null;
        const firstReferrer = retention.firstReferrer || null;

        const isPreExistingUser = (totalPoints > 0 || streak > 0) && !hasRetentionData;
        let status;
        if (isPreExistingUser) {
          status = 'preExisting';
        } else if (firstSetSeconds !== null) {
          status = 'recorded';
        } else if (hasRetentionData) {
          status = 'nonTrainingFirst';
        } else {
          status = 'noActivity';
        }

        return {
          uid: userRef.id,
          username: profile.username || null,
          totalPoints, streak,
          firstActiveDay, totalActiveDays, firstSetSeconds,
          platforms, firstPlatform, lastPlatform, firstSource, firstReferrer,
          status,
        };
      } catch (e) {
        console.error(`retention diagnostics failed for ${userRef.id}:`, e);
        return null;
      }
    }));

    const validRows = rows.filter(Boolean);
    const summary = {
      total: validRows.length,
      preExisting: validRows.filter((r) => r.status === 'preExisting').length,
      nonTrainingFirst: validRows.filter((r) => r.status === 'nonTrainingFirst').length,
      recorded: validRows.filter((r) => r.status === 'recorded').length,
      noActivity: validRows.filter((r) => r.status === 'noActivity').length,
    };

    return { rows: validRows, summary };
  });

// ===== ADMIN: 連続記録の手動設定 =====
// 管理者パネル（PlusView.tsx）からのみ呼び出される。呼び出し元自身（context.auth.uid）の
// streak を任意の日数に上書きする。他ユーザーのuidを受け取らない設計にすることで、
// このAPIがAdmin本人の記録編集以外に転用されないようにしている。
exports.setAdminStreak = functions
  .runWith({ timeoutSeconds: 30, memory: '128MB' })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }
    const email = (context.auth.token.email || '').toLowerCase();
    if (email !== RETENTION_ADMIN_EMAIL.toLowerCase()) {
      throw new functions.https.HttpsError('permission-denied', 'この操作はAdminのみ実行できます');
    }

    const streak = Number(data && data.streak);
    if (!Number.isInteger(streak) || streak < 0 || streak > 100000) {
      throw new functions.https.HttpsError('invalid-argument', '連続記録は0〜100000の整数で指定してください');
    }

    const userRef = db.collection('users').doc(context.auth.uid);
    await userRef.update({ streak });

    return { streak };
  });

// ===== WEEKLY REPORT AI COMMENT =====
// 週次レポートカード用の AI コーチングコメントを生成する callable 関数。
// WeeklyReportView（iOS）から呼ばれ、結果は shared-reports ドキュメントにも保存される。
// 認証必須・Plus クォータ（AI_QUOTA）を消費しない（週1回の軽量呼び出しのため無料扱い）。
exports.generateWeeklyReport = functions
  .runWith({ timeoutSeconds: 60, memory: '256MB', secrets: ['OPENAI_API_KEY'] })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }

    const { streak = 0, weekSets = 0, weekXP = 0, avgHRV, sleepScore } = data || {};

    const apiKey = process.env.OPENAI_API_KEY;
    if (!apiKey) {
      // API キー未設定時はルールベースのコメントを返す（フォールバック）
      return { comment: generateRuleBasedComment(streak, weekSets, weekXP), aiGenerated: false };
    }

    // プロンプト構築（日本語・短めのコーチングコメント）
    let context_str = `ストリーク: ${streak}日連続、今週のセット: ${weekSets}回、XP: ${weekXP}`;
    if (avgHRV != null) context_str += `、平均HRV: ${Math.round(avgHRV)}ms`;
    if (sleepScore != null) context_str += `、睡眠スコア: ${sleepScore}/100`;

    const prompt = [
      'あなたは「Fitingo」というフィットネス習慣化アプリのコーチです。',
      `ユーザーの今週の実績: ${context_str}`,
      '',
      '以下の条件で日本語のコーチングコメントを1文（60文字以内）で生成してください:',
      '- 継続を褒め、次のアクションを1つだけ提案する',
      '- 数値に触れて具体的にする',
      '- 「今度こそ、続く。」というFitingoのメッセージと一致させる',
      '- 励ましを含め、前向きなトーンにする',
      '- マークダウン・記号は使わない。純粋なテキストのみ',
      '',
      'コメント（60文字以内）:',
    ].join('\n');

    try {
      const res = await fetch('https://api.openai.com/v1/chat/completions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${apiKey}` },
        body: JSON.stringify({
          model: 'gpt-4o-mini',
          max_completion_tokens: 150,
          temperature: 0.7,
          messages: [{ role: 'user', content: prompt }],
        }),
      });

      if (!res.ok) {
        const err = await res.text();
        console.error('generateWeeklyReport upstream error:', res.status, err.slice(0, 200));
        return { comment: generateRuleBasedComment(streak, weekSets, weekXP), aiGenerated: false };
      }

      const json = await res.json();
      const comment = ((json.choices?.[0]?.message?.content) || '').trim().slice(0, 80);
      return { comment: comment || generateRuleBasedComment(streak, weekSets, weekXP), aiGenerated: true };
    } catch (e) {
      console.error('generateWeeklyReport error:', e);
      return { comment: generateRuleBasedComment(streak, weekSets, weekXP), aiGenerated: false };
    }
  });

/** API キー未設定時のルールベースコメント生成（フォールバック） */
function generateRuleBasedComment(streak, weekSets, _weekXP) {
  if (streak >= 30) return `${streak}日連続！この調子で今月の目標も超えていこう 🔥`;
  if (streak >= 14) return `2週間以上継続中。${weekSets}セットの積み重ねが体を変える 💪`;
  if (streak >= 7)  return `1週間継続達成！来週は ${weekSets + 1}セット以上を目指そう ✨`;
  if (weekSets >= 10) return `今週${weekSets}セット！運動習慣が定着してきた証拠だよ 🌟`;
  if (weekSets >= 5)  return `今週${weekSets}セット達成。明日もスクワット5回から始めよう 🏃`;
  if (weekSets > 0)   return `最初の一歩を踏み出した。次は${weekSets + 1}セットを目指そう 👟`;
  return '今週もFitingoを開いてくれてありがとう。明日の90秒から始めよう 🌱';
}

// ===== AI PROXY =====
// 「AI 機能は別途 API キー要」の廃止（docs/ai_proxy_plan.md 参照）。
// サーバー側の API キーで AI を代理呼び出しし、ユーザーには API キーの
// 概念を一切見せない。コストは月次クォータで管理する。
//
// クォータ（1ヶ月あたりの呼び出し回数）:
//   Free: 5 回（オンボーディングで「写真だけで記録」を体験させる）
//   Plus: 300 回
//
// API キーの設定（Secret Manager）:
//   firebase functions:secrets:set OPENAI_API_KEY
// Plus 判定:
//   plus.js の plusStatusFromData（サーバーで検証した購入・管理者プロモ・管理者）
// 日次・カテゴリ別クォータ
// 90秒モード中（activeDays < 5）: 全カテゴリ合計 1/日
// 5〜9日（Free）:               カテゴリ別 1/日
// 10日以降（Free）:              AI停止 → Plus誘導
// Plus:                         カテゴリ別 3/日
// カスタムAPIキー登録済み:        無制限（自己負担）
const AI_QUOTA = { ninety: 1, free: 1, plus: 3 };
const AI_FREE_MAX_DAYS = 10;  // これ以降は Free ユーザーの AI 利用停止
const AI_DEFAULT_MODEL = 'gpt-5.4-mini';

exports.aiProxy = functions
  .runWith({ timeoutSeconds: 60, memory: '256MB', secrets: ['OPENAI_API_KEY'] })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }
    const uid = context.auth.uid;
    const prompt = (data && data.prompt) || '';
    const imageBase64 = data && data.imageBase64;
    // category: 'food' | 'edu' | 'diet' | 'general'
    const category = (data && data.category) || 'general';
    // 90秒モード中か（activeDays < 5、クライアント申告）
    const isNinetyMode = !!(data && data.isNinetyMode);
    // 連続活動日数（クライアント申告: RetentionTracker.localActiveDayCount / getActiveDays().length）
    const activeDays = typeof (data && data.activeDays) === 'number' ? data.activeDays : 0;

    if (!prompt || typeof prompt !== 'string' || prompt.length > 8000) {
      throw new functions.https.HttpsError('invalid-argument', 'prompt が不正です');
    }

    // ── ユーザー情報取得（Plus 判定 + カスタム API キー）──────────
    // 互いに独立した読み取りなので並列実行する
    const [userSnap, settingsSnap] = await Promise.all([
      db.collection('users').doc(uid).get(),
      db.collection('users').doc(uid).collection('settings').doc('ai').get(),
    ]);
    const userData = userSnap.data() || {};
    // Plus はサーバーで検証した購入・管理者のプロモ・管理者本人だけを根拠にする（期限も判定）
    const isPlus = plusStatusFromData(userData, context.auth.token.email).isPlus;

    // カスタム API キー（Firestore: users/{uid}/settings.openaiApiKey）
    const customApiKey = (settingsSnap.data() || {}).openaiApiKey || '';
    const usingCustomKey = customApiKey.length > 0;

    // ── 日次クォータチェック（カスタムキーがあれば無制限）────────
    const today = new Date().toISOString().slice(0, 10); // "2026-07-11"
    const usageRef = db.collection('users').doc(uid)
      .collection('ai-usage').doc(`daily-${today}`);

    if (!usingCustomKey) {
      const usageSnap = await usageRef.get();
      const usageData = usageSnap.data() || {};
      const catLabel = category === 'food' ? '食事AI' : category === 'edu' ? '語学AI' : 'AI';

      if (isNinetyMode) {
        // 90秒モード（0〜4日）: 全カテゴリ合計 1/日
        const totalToday = Object.entries(usageData)
          .filter(([k]) => k !== 'updatedAt')
          .reduce((sum, [, v]) => sum + (typeof v === 'number' ? v : 0), 0);
        if (totalToday >= AI_QUOTA.ninety) {
          throw new functions.https.HttpsError(
            'resource-exhausted',
            'QUOTA_NINETY|今日のAI枠を使いました。明日また試してね！\nAPIキーを登録すると何度でも使えます'
          );
        }
      } else if (!isPlus && activeDays >= AI_FREE_MAX_DAYS) {
        // 10日以降のFreeユーザー: AI停止 → Plus誘導
        throw new functions.https.HttpsError(
          'resource-exhausted',
          `QUOTA_REQUIRE_PLUS|${activeDays}日連続、すごい！\n${catLabel}をもっと使うには Fitingo Plus へ。\nPlusなら毎日3回使えます`
        );
      } else {
        // 5〜9日（Free: 1/日）または Plus（3/日）
        const categoryCount = usageData[category] || 0;
        const limit = isPlus ? AI_QUOTA.plus : AI_QUOTA.free;
        if (categoryCount >= limit) {
          const msg = isPlus
            ? `QUOTA_PLUS|今日の${catLabel}の上限（${limit}回）に達しました。明日またどうぞ！`
            : `QUOTA_FREE|今日の${catLabel}の無料枠（${limit}回）を使い切りました。\nPlusなら1日${AI_QUOTA.plus}回、APIキー登録で無制限に使えます`;
          throw new functions.https.HttpsError('resource-exhausted', msg);
        }
      }
    }

    // ── OpenAI 呼び出し ────────────────────────────────────────
    const apiKey = usingCustomKey ? customApiKey : process.env.OPENAI_API_KEY;
    if (!apiKey) {
      throw new functions.https.HttpsError('failed-precondition', 'AI プロキシが未設定です');
    }

    const content = imageBase64
      ? [
          { type: 'text', text: prompt },
          { type: 'image_url', image_url: { url: `data:image/jpeg;base64,${imageBase64}` } },
        ]
      : prompt;

    const res = await fetch('https://api.openai.com/v1/chat/completions', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: (data && data.model) || AI_DEFAULT_MODEL,
        max_completion_tokens: 1000,
        messages: [{ role: 'user', content }],
      }),
    });
    if (!res.ok) {
      const body = await res.text();
      console.error('aiProxy upstream error:', res.status, body.slice(0, 500));
      throw new functions.https.HttpsError('internal', 'AI 解析に失敗しました');
    }
    const json = await res.json();
    const text = (((json.choices || [])[0] || {}).message || {}).content || '';

    // 使用量を記録（カスタムキー使用時はカウントしない）
    if (!usingCustomKey) {
      await usageRef.set(
        {
          [category]: admin.firestore.FieldValue.increment(1),
          updatedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }

    return { text, usingCustomKey, isPlus };
  });

// ===== TESTFLIGHT: 招待の自動送信 =====
// Webでログインしたユーザーの認証済みメールアドレスを、App Store Connect API
// 経由で kfit の外部テストグループに追加する。Appleが自動でTestFlight招待
// メールを送信してくれるので、こちら側でメール送信の仕組みを持つ必要はない。
//
// 認証情報の設定（Secret Manager。値そのものはコード/リポジトリに置かない）:
//   firebase functions:secrets:set ASC_KEY_ID        # App Store Connect API キーのKey ID
//   firebase functions:secrets:set ASC_ISSUER_ID     # Issuer ID
//   firebase functions:secrets:set ASC_PRIVATE_KEY   # .p8 の中身をそのまま（BEGIN/END行含む）
//
// アプリ・外部テストグループのIDはハードコードせず、bundleId から都度解決する
// （App Store Connect 側でグループを作り直しても追随できるようにするため）。
const ASC_BUNDLE_ID = 'com.kfitappduo.app';
const ASC_API_BASE = 'https://api.appstoreconnect.apple.com/v1';

// Secret Manager への保存時、対話プロンプトへの貼り付けで改行が消えたり
// BEGIN/END の枠が欠けたりしがち（複数行シークレットにありがちな事故）なため、
// .p8 の中身がどんな形で保存されていても正しいPEMに正規化できるようにする。
function normalizePrivateKeyPem(raw) {
  let pem = raw.trim();
  // "\n" というリテラル文字列で保存されているケース
  if (pem.includes('\\n')) {
    pem = pem.replace(/\\n/g, '\n');
  }
  // BEGIN/END の枠が無く、base64本体だけが保存されているケース
  if (!pem.includes('BEGIN')) {
    const body = pem.replace(/\s+/g, '');
    pem = `-----BEGIN PRIVATE KEY-----\n${body.match(/.{1,64}/g).join('\n')}\n-----END PRIVATE KEY-----\n`;
  }
  return pem;
}

function ascToken() {
  const keyId = process.env.ASC_KEY_ID;
  const issuerId = process.env.ASC_ISSUER_ID;
  const privateKey = process.env.ASC_PRIVATE_KEY;
  if (!keyId || !issuerId || !privateKey) {
    throw new Error('App Store Connect API の認証情報が未設定です（ASC_KEY_ID/ASC_ISSUER_ID/ASC_PRIVATE_KEY）');
  }
  const pem = normalizePrivateKeyPem(privateKey);
  return jwt.sign({}, pem, {
    algorithm: 'ES256',
    expiresIn: '15m',
    issuer: issuerId,
    audience: 'appstoreconnect-v1',
    keyid: keyId,
  });
}

async function ascFetch(path, options = {}) {
  const token = ascToken();
  return fetch(`${ASC_API_BASE}${path}`, {
    ...options,
    headers: {
      Authorization: `Bearer ${token}`,
      'Content-Type': 'application/json',
      ...(options.headers || {}),
    },
  });
}

// コールドスタートまたぎのキャッシュ（App/グループIDは滅多に変わらないため）
let ascAppAndGroupCache = null;

async function resolveAscAppAndGroup() {
  if (ascAppAndGroupCache) return ascAppAndGroupCache;

  const appRes = await ascFetch(`/apps?filter[bundleId]=${encodeURIComponent(ASC_BUNDLE_ID)}`);
  if (!appRes.ok) {
    throw new Error(`App Store Connect: アプリ検索に失敗しました (HTTP ${appRes.status})`);
  }
  const appJson = await appRes.json();
  const appId = appJson.data && appJson.data[0] && appJson.data[0].id;
  if (!appId) {
    throw new Error(`App Store Connect: bundleId=${ASC_BUNDLE_ID} のアプリが見つかりません`);
  }

  const groupsRes = await ascFetch(`/apps/${appId}/betaGroups`);
  if (!groupsRes.ok) {
    throw new Error(`App Store Connect: 外部テストグループの取得に失敗しました (HTTP ${groupsRes.status})`);
  }
  const groupsJson = await groupsRes.json();
  const externalGroup = (groupsJson.data || []).find((g) => g.attributes && g.attributes.isInternalGroup === false);
  if (!externalGroup) {
    throw new Error('App Store Connect: 外部テストグループが見つかりません。App Store Connect で作成してください');
  }

  ascAppAndGroupCache = { appId, groupId: externalGroup.id };
  return ascAppAndGroupCache;
}

exports.inviteTestFlightTester = functions
  .runWith({ timeoutSeconds: 30, secrets: ['ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_PRIVATE_KEY'] })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }
    // クライアントからemailを受け取らず、検証済みのIDトークンのclaimだけを信頼する
    // （なりすましで任意のメールアドレスを招待できてしまうのを防ぐ）
    const email = context.auth.token.email;
    if (!email) {
      throw new functions.https.HttpsError('failed-precondition', 'アカウントにメールアドレスが登録されていません');
    }

    const fullName = context.auth.token.name || '';
    const [firstName, ...rest] = fullName.split(' ').filter(Boolean);
    const lastName = rest.join(' ') || undefined;

    try {
      const { groupId } = await resolveAscAppAndGroup();

      const res = await ascFetch('/betaTesters', {
        method: 'POST',
        body: JSON.stringify({
          data: {
            type: 'betaTesters',
            attributes: {
              email,
              ...(firstName ? { firstName } : {}),
              ...(lastName ? { lastName } : {}),
            },
            relationships: {
              betaGroups: { data: [{ type: 'betaGroups', id: groupId }] },
            },
          },
        }),
      });

      if (res.status === 201) {
        console.log(`[inviteTestFlightTester] invited ${email}`);
        return { status: 'invited' };
      }

      const body = await res.json().catch(() => ({}));
      const errors = body.errors || [];
      // 既に招待済み・登録済みの場合はエラー扱いにしない（呼び直しても安全なように）
      const alreadyInvited = res.status === 409 || errors.some((e) => /already|exist/i.test(e.detail || e.title || ''));
      if (alreadyInvited) {
        return { status: 'already_invited' };
      }

      console.error('[inviteTestFlightTester] ASC error', res.status, JSON.stringify(body).slice(0, 500));
      throw new functions.https.HttpsError('internal', 'TestFlight招待の送信に失敗しました');
    } catch (error) {
      if (error instanceof functions.https.HttpsError) throw error;
      console.error('[inviteTestFlightTester] error:', error);
      throw new functions.https.HttpsError('internal', error.message || 'TestFlight招待でエラーが発生しました');
    }
  });

// ── X 投稿チェック（カスタム項目「X更新」）────────────────────────
// 指定アカウントが since 以降に #hashtag を付けて投稿したかを X API v2 の recent search で調べる。
// recent search は直近7日分のみ対象で、読み取りには有料の API 枠が必要。
exports.checkXPost = functions
  .runWith({ timeoutSeconds: 20, memory: '256MB', secrets: ['X_BEARER_TOKEN'] })
  .https.onCall(async (data, context) => {
    if (!context.auth) {
      throw new functions.https.HttpsError('unauthenticated', 'ログインが必要です');
    }
    const handle = String((data && data.handle) || '').trim().replace(/^[@＠]/, '');
    const hashtag = String((data && data.hashtag) || '').trim().replace(/^[#＃]+/, '');
    if (!/^[A-Za-z0-9_]{1,15}$/.test(handle)) {
      throw new functions.https.HttpsError('invalid-argument', 'X アカウント名が不正です');
    }
    if (!hashtag || hashtag.length > 100 || /[\s"#＃()]/.test(hashtag)) {
      throw new functions.https.HttpsError('invalid-argument', 'ハッシュタグが不正です');
    }

    const now = Date.now();
    let since = new Date((data && data.since) || now - 24 * 3600 * 1000);
    if (isNaN(since.getTime()) || since.getTime() > now - 30 * 1000) {
      since = new Date(now - 24 * 3600 * 1000);
    }
    const oldest = now - 7 * 24 * 3600 * 1000 + 60 * 1000;
    if (since.getTime() < oldest) since = new Date(oldest);

    const token = process.env.X_BEARER_TOKEN;
    if (!token) {
      throw new functions.https.HttpsError('failed-precondition', 'X API が設定されていません');
    }

    const params = new URLSearchParams({
      query: `from:${handle} #${hashtag}`,
      start_time: since.toISOString(),
      max_results: '10',
    });
    const res = await fetch(`https://api.x.com/2/tweets/search/recent?${params}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (res.status === 429) {
      throw new functions.https.HttpsError('resource-exhausted', 'X API の利用上限に達しました');
    }
    if (!res.ok) {
      const body = await res.text().catch(() => '');
      console.error('[checkXPost] X API error', res.status, body.slice(0, 300));
      throw new functions.https.HttpsError('unavailable', `X API エラー (${res.status})`);
    }
    const json = await res.json();
    const posts = Array.isArray(json.data) ? json.data : [];
    return {
      found: posts.length > 0,
      count: posts.length,
      url: posts.length > 0 ? `https://x.com/${handle}/status/${posts[0].id}` : null,
    };
  });
