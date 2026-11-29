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

#pragma once

#include <stdbool.h>
#include <stdint.h>

#include "muse_pixel.h"

typedef struct {
    uint16_t squats;
    uint16_t steps;
    uint8_t mindful;
    uint8_t stretch;
    uint8_t yoga;
    uint8_t pets;    /* face pets today; 10 pets = 10 health points */
    uint8_t score;   /* 0..100, last check or live */
    uint8_t streak;  /* consecutive days at 60+ points */
    uint32_t distance_m; /* steps * 0.75 m */
    uint16_t kcal;       /* ~50 kcal per km walked */
} muse_fit_today_t;

void muse_fit_init(void);
void muse_fit_note_squat(void);
void muse_fit_note_step(void);
/* Add a finished walk's steps to today's total (1 health point per 10 steps). */
void muse_fit_note_steps(int n);
void muse_fit_note_timer(const char *name);
/* Count a finished timer and add `secs` to today's timer total. */
void muse_fit_note_timer_s(const char *name, int secs);
/* One finished HR reading; today's average is the mean of these. */
void muse_fit_note_hr(int bpm);
void muse_fit_note_pet(void);
void muse_fit_today(muse_fit_today_t *out);
/* Walking: 0.75 m per step, about 50 kcal per km. */
uint32_t muse_fit_distance_m(int steps);
uint32_t muse_fit_walk_kcal(int steps);
int muse_fit_score(void);
int muse_fit_streak(void);
/* Overall grade for today's activity: "Good", "So so", or "Bad". */
const char *muse_fit_grade(void);
/* One-line next step that matches the grade. */
const char *muse_fit_advice(void);
/* Face diagnosis from today's stretch / mindful / yoga / squats / steps. */
void muse_fit_check(void);
/* Stop every other measurement so only `keep` runs. */
enum {
    MUSE_SOLO_NONE = 0,
    MUSE_SOLO_STEPS,
    MUSE_SOLO_SQUAT,
    MUSE_SOLO_HR,
    MUSE_SOLO_CAM,
    MUSE_SOLO_TIMER,
    MUSE_SOLO_HEALTH,
};
void muse_fit_solo(int keep);
bool muse_fit_busy(void);
bool muse_fit_active(void);
void muse_fit_tick(void);
void muse_fit_advance(void);
void muse_fit_fill_pose(muse_pose_t *pose);
