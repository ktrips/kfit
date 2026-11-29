/*
 * Copyright (c) Meta Platforms, Inc. and affiliates.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing limitations under
 * the License.
 */

#include "muse_fit.h"

#include <stdio.h>
#include <string.h>

#include "sdkconfig.h"
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
#include "muse_cam.h"
#include "muse_hr.h"
#include "muse_sd.h"
#include "muse_squat.h"
#endif

#include "esp_log.h"
#include "esp_timer.h"
#include "nvs.h"

#include "muse_audio.h"
#include "muse_board.h"
#include "muse_clock.h"
#include "muse_settings.h"
#include "muse_state.h"
#include "muse_timer.h"

static const char *TAG = "muse_fit";

#define MAGIC_V1 0x46495431u   /* FIT1 */
#define MAGIC_V2 0x46495432u   /* FIT2: pets */
#define MAGIC_V3 0x46495433u   /* FIT3: streak */
#define MAGIC 0x46495434u      /* FIT4: timer_s, hr, lifetime points */
#define GOAL_PTS 60
#define SCAN_MS 1400
#define PAGE_MS 3800
#define TIP_MS 3200
#define LOOK_SCAN 0.0f
#define LOOK_GOOD 1.0f
#define LOOK_LOW 2.0f
#define LOOK_CALM 3.0f
#define LOOK_STRONG 4.0f
#define LOOK_WALK 5.0f

typedef struct {
    uint32_t magic;
    uint32_t day;
    uint16_t squats;
    uint16_t steps;
    uint8_t mindful;
    uint8_t stretch;
    uint8_t yoga;
    uint8_t last_score;
} blob_v1_t;

typedef struct {
    uint32_t magic;
    uint32_t day;
    uint16_t squats;
    uint16_t steps;
    uint8_t mindful;
    uint8_t stretch;
    uint8_t yoga;
    uint8_t last_score;
    uint8_t pets;
} blob_v2_t;

typedef struct {
    uint32_t magic;
    uint32_t day;
    uint16_t squats;
    uint16_t steps;
    uint8_t mindful;
    uint8_t stretch;
    uint8_t yoga;
    uint8_t last_score;
    uint8_t pets;
    uint8_t streak;
    uint32_t last_ok_day;
} blob_v3_t; /* load prefix for FIT3 NVS blobs */

typedef struct {
    uint32_t magic;
    uint32_t day;
    uint16_t squats;
    uint16_t steps;
    uint8_t mindful;
    uint8_t stretch;
    uint8_t yoga;
    uint8_t last_score;
    uint8_t pets;
    uint8_t streak;
    uint32_t last_ok_day;
    uint32_t ymd;           /* YYYYMMDD of `day`, for the SD log */
    uint16_t timer_s;       /* completed mindful+stretch+yoga seconds today */
    uint16_t hr_sum;
    uint8_t hr_n;
    uint32_t points_total;  /* sum of daily scores before today */
} blob_t;

static blob_t s;
static nvs_handle_t s_nvs;
static bool s_ok;
static int s_unsaved_steps;
static int s_page = -1;
static int64_t s_page_until_us;
static int64_t s_save_due_us;
static float s_look;

static int score_now(void);
static void save(void);
static void save_soon(int delay_ms);
static void flush_deferred(void);

uint32_t muse_fit_distance_m(int steps)
{
    if (steps <= 0) {
        return 0;
    }
    return (uint32_t)steps * 75u / 100u;
}

uint32_t muse_fit_walk_kcal(int steps)
{
    return (muse_fit_distance_m(steps) * 50u + 500u) / 1000u;
}

static uint32_t ymd_now(void)
{
    struct tm t;
    if (muse_clock_now(&t) && t.tm_year >= 120) {
        return ((uint32_t)(t.tm_year + 1900) * 10000u) + ((uint32_t)(t.tm_mon + 1) * 100u) +
               (uint32_t)t.tm_mday;
    }
    return 0;
}

static void fmt_ymd(uint32_t ymd, char *out, size_t n)
{
    if (!out || n < 16) {
        return;
    }
    if (ymd >= 20200101u && ymd <= 20991231u) {
        unsigned y = (unsigned)(ymd / 10000u);
        unsigned m = (unsigned)((ymd / 100u) % 100u);
        unsigned d = (unsigned)(ymd % 100u);
        if (m >= 1 && m <= 12 && d >= 1 && d <= 31) {
            snprintf(out, n, "%04u-%02u-%02u", y, m, d);
            return;
        }
    }
    snprintf(out, n, "unknown");
}

#if CONFIG_MUSE_BOARD_M5STACK_CORES3
static void flush_sd(void)
{
    muse_sd_row_t row;
    memset(&row, 0, sizeof(row));
    fmt_ymd(s.ymd ? s.ymd : ymd_now(), row.date, sizeof(row.date));
    row.steps = s.steps;
    row.squats = s.squats;
    row.hr_avg = s.hr_n ? ((uint32_t)s.hr_sum + s.hr_n / 2u) / s.hr_n : 0;
    row.timer_s = s.timer_s;
    row.points = (uint32_t)score_now();
    row.points_total = s.points_total + row.points;
    row.dist_m = muse_fit_distance_m((int)s.steps);
    row.kcal = muse_fit_walk_kcal((int)s.steps);
    muse_sd_upsert(&row);
}
#endif

static uint32_t day_id(void)
{
    struct tm t;
    if (muse_clock_now(&t)) {
        return ((uint32_t)t.tm_year << 16) | (uint16_t)t.tm_yday;
    }
    return 0;
}

static bool day_follows(uint32_t earlier, uint32_t later)
{
    if (!earlier || !later) {
        return false;
    }
    uint16_t y0 = (uint16_t)(earlier >> 16), d0 = (uint16_t)(earlier & 0xffff);
    uint16_t y1 = (uint16_t)(later >> 16), d1 = (uint16_t)(later & 0xffff);
    if (y0 == y1 && d1 == d0 + 1) {
        return true;
    }
    return y1 == y0 + 1 && d1 == 0 && d0 >= 364;
}

static void note_streak(void)
{
    if (score_now() < GOAL_PTS) {
        return;
    }
    uint32_t d = s.day ? s.day : day_id();
    if (!d || s.last_ok_day == d) {
        return;
    }
    if (day_follows(s.last_ok_day, d)) {
        if (s.streak < 250) {
            s.streak++;
        }
    } else {
        s.streak = 1;
    }
    s.last_ok_day = d;
    ESP_LOGI(TAG, "goal day %u streak %u", (unsigned)d, s.streak);
}

static void roll(void)
{
    uint32_t d = day_id();
    uint32_t y = ymd_now();
    if (s.day == 0 && d != 0) {
        s.day = d;
        if (y) {
            s.ymd = y;
        }
        return;
    }
    if (d != 0 && s.day != 0 && d != s.day) {
        if (s.last_ok_day != s.day) {
            s.streak = 0;
        }
        s.points_total += (uint32_t)score_now();
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
        flush_sd();
#endif
        s.squats = 0;
        s.steps = 0;
        s.mindful = 0;
        s.stretch = 0;
        s.yoga = 0;
        s.last_score = 0;
        s.pets = 0;
        s.timer_s = 0;
        s.hr_sum = 0;
        s.hr_n = 0;
        s.day = d;
        s.ymd = y;
        ESP_LOGI(TAG, "new day streak %u total %u", s.streak, (unsigned)s.points_total);
    } else if (s.day == 0) {
        s.day = d;
        if (y) {
            s.ymd = y;
        }
    } else if (y && !s.ymd) {
        s.ymd = y;
    }
}

static void save(void)
{
    if (!s_ok) {
        return;
    }
    s_save_due_us = 0;
    uint32_t y = ymd_now();
    if (y) {
        s.ymd = y;
    }
    s.magic = MAGIC;
    nvs_set_blob(s_nvs, "day", &s, sizeof(s));
    nvs_commit(s_nvs);
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    flush_sd();
#endif
}

static void save_soon(int delay_ms)
{
    if (!s_ok) {
        return;
    }
    int64_t due = esp_timer_get_time() + (int64_t)delay_ms * 1000;
    if (!s_save_due_us || due < s_save_due_us) {
        s_save_due_us = due;
    }
}

static void flush_deferred(void)
{
    if (!s_save_due_us || esp_timer_get_time() < s_save_due_us) {
        return;
    }
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    if (muse_steps_active() || muse_squat_active() || muse_hr_active()) {
        s_save_due_us = esp_timer_get_time() + 500000;
        return;
    }
#endif
    save();
}

static int score_now(void)
{
    int sc = 0;
    sc += s.mindful * 22;
    if (sc > 44) {
        sc = 44;
    }
    int st = s.stretch * 16;
    if (st > 32) {
        st = 32;
    }
    sc += st;
    int yg = s.yoga * 22;
    if (yg > 44) {
        yg = 44;
    }
    sc += yg;
    int sq = s.squats;
    if (sq > 30) {
        sq = 30;
    }
    sc += sq;
    int wp = s.steps / 10;   /* 10 steps = 1 health point */
    if (wp > 40) {
        wp = 40;
    }
    sc += wp;
    int pt = s.pets;
    if (pt > 20) {
        pt = 20;
    }
    sc += pt;
    if (sc > 100) {
        sc = 100;
    }
    return sc;
}

static void pick_look(int sc)
{
    if (sc >= 60 && s.squats >= 12) {
        s_look = LOOK_STRONG;
    } else if (sc >= 50) {
        s_look = LOOK_GOOD;
    } else if (s.mindful || s.yoga) {
        s_look = LOOK_CALM;
    } else if (s.steps >= 800) {
        s_look = LOOK_WALK;
    } else if (sc >= 20) {
        s_look = LOOK_GOOD;
    } else {
        s_look = LOOK_LOW;
    }
}

static const char *tip(void)
{
    if (s.mindful == 0 && s.stretch == 0 && s.yoga == 0 && s.squats == 0 && s.steps < 200) {
        return "TRY 1 MIN MINDFUL";
    }
    if (s.mindful == 0) {
        return "ADD A MINDFUL MIN";
    }
    if (s.stretch == 0 && s.yoga == 0) {
        return "STRETCH 3 MIN";
    }
    if (s.squats < 8 && s.steps < 1200) {
        return "WALK OR SQUATS";
    }
    if (s.steps < 1500 && s.squats >= 8) {
        return "TAKE A WALK";
    }
    if (s.yoga == 0 && s.stretch) {
        return "YOGA 5 MIN";
    }
    return "REST WELL";
}

const char *muse_fit_grade(void)
{
    roll();
    int sc = score_now();
    if (sc >= GOAL_PTS) {
        return "Good";
    }
    if (sc >= 30) {
        return "So so";
    }
    return "Bad";
}

const char *muse_fit_advice(void)
{
    roll();
    return tip();
}

static void show_page(int page)
{
    int sc = s.last_score;
    switch (page) {
    case 0:
        muse_state_set_caption("CHECKING...\nTODAY");
        s_look = LOOK_SCAN;
        s_page_until_us = esp_timer_get_time() + (int64_t)SCAN_MS * 1000;
        break;
    case 1:
        muse_state_set_caption("%s\n%s", muse_fit_grade(), tip());
        pick_look(sc);
        if (sc >= 50) {
            muse_state_make_happy();
        }
        if (muse_board->audio_init && muse_settings_speaker_on()) {
            muse_audio_power(true);
            muse_audio_chirp(sc >= 50);
        }
        s_page_until_us = esp_timer_get_time() + (int64_t)PAGE_MS * 1000;
        break;
    case 2:
        muse_state_set_caption("ST %d  +%d\nSQ %d  M%d T%d Y%d", (int)s.steps, (int)s.steps / 10,
                               (int)s.squats, (int)s.mindful, (int)s.stretch, (int)s.yoga);
        s_page_until_us = esp_timer_get_time() + (int64_t)PAGE_MS * 1000;
        break;
    case 3:
        muse_state_set_caption("%s", tip());
        s_page_until_us = esp_timer_get_time() + (int64_t)TIP_MS * 1000;
        break;
    default:
        s_page = -1;
        if (muse_state_mode(NULL) == MUSE_MODE_IDLE) {
            muse_state_set_caption("%s", "");
        }
        break;
    }
}

void muse_fit_init(void)
{
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    muse_sd_init();
#endif
    if (nvs_open("musefit", NVS_READWRITE, &s_nvs) != ESP_OK) {
        ESP_LOGW(TAG, "NVS open failed");
        return;
    }
    memset(&s, 0, sizeof(s));
    size_t n = sizeof(s);
    esp_err_t err = nvs_get_blob(s_nvs, "day", &s, &n);
    if (err == ESP_OK && s.magic == MAGIC && n >= sizeof(s)) {
        /* current blob */
    } else if (err == ESP_OK && (s.magic == MAGIC_V3 || s.magic == MAGIC_V2)) {
        s.timer_s = 0;
        s.hr_sum = 0;
        s.hr_n = 0;
        s.points_total = 0;
        s.ymd = 0;
        if (s.magic == MAGIC_V2) {
            s.streak = 0;
            s.last_ok_day = 0;
        }
        s.magic = MAGIC;
        s_ok = true;
        save();
    } else {
        blob_v2_t v2;
        size_t n2 = sizeof(v2);
        blob_v1_t v1;
        size_t n1 = sizeof(v1);
        memset(&s, 0, sizeof(s));
        if (nvs_get_blob(s_nvs, "day", &v2, &n2) == ESP_OK && v2.magic == MAGIC_V2) {
            s.day = v2.day;
            s.squats = v2.squats;
            s.steps = v2.steps;
            s.mindful = v2.mindful;
            s.stretch = v2.stretch;
            s.yoga = v2.yoga;
            s.last_score = v2.last_score;
            s.pets = v2.pets;
        } else if (nvs_get_blob(s_nvs, "day", &v1, &n1) == ESP_OK && v1.magic == MAGIC_V1) {
            s.day = v1.day;
            s.squats = v1.squats;
            s.steps = v1.steps;
            s.mindful = v1.mindful;
            s.stretch = v1.stretch;
            s.yoga = v1.yoga;
            s.last_score = v1.last_score;
        }
        s.magic = MAGIC;
        s_ok = true;
        save();
    }
    s_ok = true;
    roll();
    note_streak();
    ESP_LOGI(TAG, "today SQ %u ST %u M%d T%d Y%d P%d *%u", s.squats, s.steps, s.mindful, s.stretch,
             s.yoga, s.pets, s.streak);
}

void muse_fit_note_squat(void)
{
    roll();
    if (s.squats < 40000) {
        s.squats++;
        note_streak();
        /* IMU thread: RAM now, flash on the UI tick so Steps stays live. */
        save_soon(2000);
    }
}

void muse_fit_note_step(void)
{
    muse_fit_note_steps(1);
}

void muse_fit_note_steps(int n)
{
    if (n <= 0) {
        return;
    }
    roll();
    int room = 60000 - (int)s.steps;
    if (room <= 0) {
        return;
    }
    if (n > room) {
        n = room;
    }
    s.steps = (uint16_t)(s.steps + n);
    s_unsaved_steps = 0;
    note_streak();
    save();
}

void muse_fit_note_timer(const char *name)
{
    muse_fit_note_timer_s(name, 0);
}

void muse_fit_note_timer_s(const char *name, int secs)
{
    if (!name) {
        return;
    }
    roll();
    bool hit = false;
    if (strcmp(name, "MINDFUL") == 0 && s.mindful < 20) {
        s.mindful++;
        hit = true;
    } else if (strcmp(name, "STRETCH") == 0 && s.stretch < 20) {
        s.stretch++;
        hit = true;
    } else if (strcmp(name, "YOGA") == 0 && s.yoga < 20) {
        s.yoga++;
        hit = true;
    }
    if (secs > 0) {
        int room = 60000 - (int)s.timer_s;
        if (room > 0) {
            if (secs > room) {
                secs = room;
            }
            s.timer_s = (uint16_t)(s.timer_s + secs);
            hit = true;
        }
    }
    if (!hit) {
        return;
    }
    note_streak();
    save();
}

void muse_fit_note_hr(int bpm)
{
    if (bpm < 40 || bpm > 180) {
        return;
    }
    roll();
    if (s.hr_n >= 200) {
        return;
    }
    uint32_t sum = (uint32_t)s.hr_sum + (uint32_t)bpm;
    if (sum > 65535u) {
        return;
    }
    s.hr_sum = (uint16_t)sum;
    s.hr_n++;
    save_soon(200);
}

void muse_fit_note_pet(void)
{
    roll();
    if (s.pets < 40) {
        s.pets++;
        note_streak();
        save();
    }
}

void muse_fit_today(muse_fit_today_t *out)
{
    if (!out) {
        return;
    }
    roll();
    flush_deferred();
    out->squats = s.squats;
    out->steps = s.steps;
    out->mindful = s.mindful;
    out->stretch = s.stretch;
    out->yoga = s.yoga;
    out->pets = s.pets;
    out->score = (uint8_t)score_now();
    out->streak = s.streak;
    out->distance_m = muse_fit_distance_m((int)s.steps);
    uint32_t kcal = muse_fit_walk_kcal((int)s.steps);
    out->kcal = kcal > 65535u ? 65535u : (uint16_t)kcal;
}

int muse_fit_streak(void)
{
    roll();
    return (int)s.streak;
}

int muse_fit_score(void)
{
    roll();
    return s.last_score ? (int)s.last_score : score_now();
}

void muse_fit_solo(int keep)
{
    if (keep != MUSE_SOLO_TIMER) {
        muse_timer_stop();
    }
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    if (keep != MUSE_SOLO_STEPS && muse_steps_active()) {
        muse_steps_set_active(false);
    }
    if (keep != MUSE_SOLO_SQUAT && muse_squat_active()) {
        muse_squat_set_active(false);
    }
    if (keep != MUSE_SOLO_HR && keep != MUSE_SOLO_HEALTH) {
        muse_hr_stop();
    }
    if (keep != MUSE_SOLO_CAM && keep != MUSE_SOLO_HEALTH) {
        muse_cam_stop();
    }
#endif
    if (keep != MUSE_SOLO_HEALTH && s_page >= 0) {
        s_page = -1;
    }
}

bool muse_fit_busy(void)
{
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    return muse_steps_active() || muse_squat_active() || muse_hr_active() ||
           muse_cam_preview_active();
#else
    return muse_timer_active() || muse_fit_active();
#endif
}

void muse_fit_check(void)
{
    roll();
    if (s_unsaved_steps) {
        s_unsaved_steps = 0;
        save();
    }
    muse_fit_solo(MUSE_SOLO_HEALTH);
    s.last_score = (uint8_t)score_now();
    note_streak();
    save();
    pick_look(s.last_score);
    muse_state_poke();
    ESP_LOGI(TAG, "health %d SQ %u ST %u M%d T%d Y%d", s.last_score, s.squats, s.steps,
             s.mindful, s.stretch, s.yoga);
#if CONFIG_MUSE_BOARD_M5STACK_CORES3
    s_page = -1;
    if (s.last_score >= 50) {
        muse_state_make_happy();
    }
    muse_cam_health();
    return;
#endif
    s_page = 0;
    show_page(0);
}

bool muse_fit_active(void)
{
    return s_page >= 0;
}

void muse_fit_tick(void)
{
    if (s_page < 0) {
        return;
    }
    if (esp_timer_get_time() < s_page_until_us) {
        muse_state_poke();
        return;
    }
    s_page++;
    if (s_page > 3) {
        s_page = -1;
        if (muse_state_mode(NULL) == MUSE_MODE_IDLE) {
            muse_state_set_caption("%s", "");
        }
        return;
    }
    show_page(s_page);
}

void muse_fit_advance(void)
{
    if (s_page < 0) {
        return;
    }
    s_page_until_us = 0;
    muse_fit_tick();
}

void muse_fit_fill_pose(muse_pose_t *pose)
{
    if (!pose || s_page < 0) {
        return;
    }
    pose->move = MUSE_MOVE_HEALTH;
    pose->move_t = s_look;
    if (s_look == LOOK_CALM) {
        pose->move = MUSE_MOVE_MINDFUL;
    } else if (s_look == LOOK_WALK) {
        pose->move = MUSE_MOVE_WALK;
    } else if (s_look == LOOK_STRONG) {
        pose->move = MUSE_MOVE_SQUAT;
        pose->move_t = 0.25f;
    }
}
