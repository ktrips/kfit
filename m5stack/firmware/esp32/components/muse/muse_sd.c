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

#include "muse_sd.h"

#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include "bsp/esp-bsp.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"
#include "freertos/task.h"

#include "muse_board.h"
#include "muse_hr.h"
#include "muse_mem.h"
#include "muse_squat.h"

static const char *TAG = "muse_sd";

#define PATH BSP_SD_MOUNT_POINT "/FITIN.CSV"
#define HDR "date,steps,squats,hr_avg,timer_s,points,points_total,dist_m,kcal\n"
#define MAX_ROWS 400
#define LINE 128
#define DEBOUNCE_MS 1200
#define QMAX 4
#define LOCK_MS 120
#define MOUNT_BACKOFF_MS 30000
#define MOUNT_BACKOFF_LONG_MS 60000

static SemaphoreHandle_t s_mu;
static TaskHandle_t s_task;
static muse_sd_row_t s_q[QMAX];
static int s_qn;
static bool s_mounted;
static bool s_warned;
static int s_mount_fails;
static int64_t s_mount_next_us;

static bool lock_disp(void)
{
    /* Never wait forever: LCD and SD share SPI, and AW9523 (SD power)
     * shares I2C1 with the IMU. A stuck mount used to freeze Steps/HR. */
    return muse_board && muse_board->display_lock && muse_board->display_lock(LOCK_MS);
}

static void unlock_disp(void)
{
    if (muse_board && muse_board->display_unlock) {
        muse_board->display_unlock();
    }
}

static bool sensors_busy(void)
{
    return muse_steps_active() || muse_squat_active() || muse_hr_active();
}

static void requeue(const muse_sd_row_t *local, int n)
{
    if (!local || n <= 0) {
        return;
    }
    xSemaphoreTake(s_mu, portMAX_DELAY);
    int room = QMAX - s_qn;
    if (room > 0) {
        if (n > room) {
            n = room;
        }
        memmove(s_q + n, s_q, sizeof(s_q[0]) * (size_t)s_qn);
        memcpy(s_q, local, sizeof(local[0]) * (size_t)n);
        s_qn += n;
    } else {
        s_q[QMAX - 1] = local[n - 1];
    }
    xSemaphoreGive(s_mu);
}

static bool mount(void)
{
    if (s_mounted) {
        return true;
    }
    int64_t now = esp_timer_get_time();
    if (s_mount_next_us && now < s_mount_next_us) {
        return false;
    }
    bool locked = lock_disp();
    if (!locked) {
        return false;
    }
    esp_err_t err = bsp_sdcard_mount();
    unlock_disp();
    if (err == ESP_OK || err == ESP_ERR_INVALID_STATE) {
        s_mounted = true;
        s_warned = false;
        s_mount_fails = 0;
        s_mount_next_us = 0;
        ESP_LOGI(TAG, "mounted %s", PATH);
        return true;
    }
    s_mount_fails++;
    int wait_ms = s_mount_fails >= 3 ? MOUNT_BACKOFF_LONG_MS : MOUNT_BACKOFF_MS;
    s_mount_next_us = now + (int64_t)wait_ms * 1000;
    if (!s_warned) {
        ESP_LOGW(TAG, "no SD (%s)", esp_err_to_name(err));
        s_warned = true;
    }
    return false;
}

static int load_rows(muse_sd_row_t *rows, int cap)
{
    FILE *f = fopen(PATH, "r");
    if (!f) {
        return 0;
    }
    char line[LINE];
    int n = 0;
    if (!fgets(line, sizeof(line), f)) {
        fclose(f);
        return 0;
    }
    while (n < cap && fgets(line, sizeof(line), f)) {
        muse_sd_row_t r;
        memset(&r, 0, sizeof(r));
        unsigned steps = 0, squats = 0, hr = 0, timer_s = 0, pts = 0, tot = 0, dist = 0, kcal = 0;
        int got = sscanf(line, " %15[^,],%u,%u,%u,%u,%u,%u,%u,%u", r.date, &steps, &squats, &hr,
                         &timer_s, &pts, &tot, &dist, &kcal);
        if (got < 7) {
            got = sscanf(line, " %15[^,],%u,%u,%u,%u,%u,%u", r.date, &steps, &squats, &hr, &timer_s,
                         &pts, &tot);
        }
        if (got >= 7 && r.date[0]) {
            r.steps = steps;
            r.squats = squats;
            r.hr_avg = hr;
            r.timer_s = timer_s;
            r.points = pts;
            r.points_total = tot;
            if (got >= 9) {
                r.dist_m = dist;
                r.kcal = kcal;
            } else {
                r.dist_m = steps * 75u / 100u;
                r.kcal = (r.dist_m * 50u + 500u) / 1000u;
            }
            rows[n++] = r;
        }
    }
    fclose(f);
    return n;
}

static bool write_rows(const muse_sd_row_t *rows, int n)
{
    FILE *f = fopen(PATH, "w");
    if (!f) {
        ESP_LOGW(TAG, "open %s failed", PATH);
        return false;
    }
    fputs(HDR, f);
    for (int i = 0; i < n; i++) {
        fprintf(f, "%s,%u,%u,%u,%u,%u,%u,%u,%u\n", rows[i].date, (unsigned)rows[i].steps,
                (unsigned)rows[i].squats, (unsigned)rows[i].hr_avg, (unsigned)rows[i].timer_s,
                (unsigned)rows[i].points, (unsigned)rows[i].points_total, (unsigned)rows[i].dist_m,
                (unsigned)rows[i].kcal);
    }
    fflush(f);
    fsync(fileno(f));
    fclose(f);
    return true;
}

static bool flush_row(const muse_sd_row_t *today)
{
    muse_sd_row_t *rows = heap_caps_malloc(sizeof(*rows) * MAX_ROWS, MUSE_BIG_CAPS);
    if (!rows) {
        ESP_LOGW(TAG, "no RAM for CSV");
        return false;
    }
    bool locked = lock_disp();
    if (!locked) {
        heap_caps_free(rows);
        return false;
    }
    int n = load_rows(rows, MAX_ROWS);
    int found = -1;
    for (int i = 0; i < n; i++) {
        if (strcmp(rows[i].date, today->date) == 0) {
            found = i;
            break;
        }
    }
    if (found >= 0) {
        rows[found] = *today;
    } else if (n < MAX_ROWS) {
        rows[n++] = *today;
    } else {
        memmove(rows, rows + 1, sizeof(rows[0]) * (MAX_ROWS - 1));
        rows[MAX_ROWS - 1] = *today;
        n = MAX_ROWS;
    }
    bool ok = write_rows(rows, n);
    unlock_disp();
    if (ok) {
        ESP_LOGI(TAG, "%s st=%u %um %ukcal sq=%u hr=%u t=%us p=%u tot=%u", today->date,
                 (unsigned)today->steps, (unsigned)today->dist_m, (unsigned)today->kcal,
                 (unsigned)today->squats, (unsigned)today->hr_avg, (unsigned)today->timer_s,
                 (unsigned)today->points, (unsigned)today->points_total);
    }
    heap_caps_free(rows);
    return ok;
}

static void drain(void)
{
    muse_sd_row_t local[QMAX];
    int n = 0;
    xSemaphoreTake(s_mu, portMAX_DELAY);
    n = s_qn;
    memcpy(local, s_q, sizeof(local[0]) * (size_t)n);
    s_qn = 0;
    xSemaphoreGive(s_mu);
    if (n <= 0) {
        return;
    }
    if (sensors_busy() || !mount()) {
        requeue(local, n);
        return;
    }
    for (int i = 0; i < n; i++) {
        if (local[i].date[0] && strcmp(local[i].date, "unknown") != 0) {
            if (!flush_row(&local[i])) {
                requeue(&local[i], 1);
            }
        }
    }
}

static void sd_task(void *arg)
{
    (void)arg;
    vTaskDelay(pdMS_TO_TICKS(2500));
    for (;;) {
        if (s_qn == 0) {
            ulTaskNotifyTake(pdTRUE, pdMS_TO_TICKS(20000));
        }
        if (sensors_busy()) {
            ulTaskNotifyTake(pdTRUE, pdMS_TO_TICKS(400));
            continue;
        }
        vTaskDelay(pdMS_TO_TICKS(DEBOUNCE_MS));
        while (ulTaskNotifyTake(pdTRUE, 0)) {
        }
        if (sensors_busy()) {
            continue;
        }
        drain();
        if (s_qn && !s_mounted) {
            ulTaskNotifyTake(pdTRUE, pdMS_TO_TICKS(MOUNT_BACKOFF_MS));
        }
    }
}

void muse_sd_init(void)
{
    if (!s_mu) {
        s_mu = xSemaphoreCreateMutex();
        if (!s_mu) {
            ESP_LOGW(TAG, "mutex");
            return;
        }
    }
    if (s_task) {
        return;
    }
    if (xTaskCreate(sd_task, "fit_sd", 6144, NULL, 3, &s_task) != pdPASS) {
        ESP_LOGW(TAG, "SD task");
        s_task = NULL;
    }
}

void muse_sd_upsert(const muse_sd_row_t *row)
{
    if (!row || !row->date[0] || strcmp(row->date, "unknown") == 0) {
        return;
    }
    if (!s_mu) {
        return;
    }
    xSemaphoreTake(s_mu, portMAX_DELAY);
    if (s_qn > 0 && strcmp(s_q[s_qn - 1].date, row->date) == 0) {
        s_q[s_qn - 1] = *row;
    } else if (s_qn < QMAX) {
        s_q[s_qn++] = *row;
    } else {
        s_q[QMAX - 1] = *row;
    }
    xSemaphoreGive(s_mu);
    if (s_task) {
        xTaskNotifyGive(s_task);
    }
}
