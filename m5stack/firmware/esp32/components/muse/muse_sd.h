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
 * See the License for the specific language governing limitations
 * under the License.
 */

#pragma once

#include <stdint.h>

/*
 * CoreS3 microSD daily log. One CSV on the card; today's row is rewritten
 * as steps, squats, heart rate, timers and points change. No card is fine:
 * NVS still holds the current day.
 */

typedef struct {
    char date[16]; /* YYYY-MM-DD */
    uint32_t steps;
    uint32_t squats;
    uint32_t hr_avg;
    uint32_t timer_s;
    uint32_t points;
    uint32_t points_total;
    uint32_t dist_m;
    uint32_t kcal;
} muse_sd_row_t;

void muse_sd_init(void);
/* Copy `row` and flush to /sdcard/FITIN.CSV (debounced). */
void muse_sd_upsert(const muse_sd_row_t *row);
