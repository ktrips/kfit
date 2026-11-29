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

#include "muse_weather.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "esp_crt_bundle.h"
#include "esp_heap_caps.h"
#include "esp_http_client.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"
#include "freertos/task.h"

#include "muse_fit.h"
#include "muse_mem.h"
#include "muse_state.h"
#include "muse_wifi.h"

static const char *TAG = "muse_wx";

/* Default: Tokyo Station. CoreS3 has no GPS. */
#define WX_URL \
    "https://api.open-meteo.com/v1/forecast" \
    "?latitude=35.68&longitude=139.77" \
    "&daily=weather_code,temperature_2m_max,temperature_2m_min" \
    "&timezone=Asia%2FTokyo&forecast_days=1"

#define WX_BODY 1536
#define WX_OK_MS (60 * 60 * 1000)
#define WX_FAIL_MS (60 * 1000)
#define WX_WAIT_MS 15000

static char s_line[24] = "--";
static SemaphoreHandle_t s_mu;

static const char *code_jp(int code)
{
    if (code == 0) {
        return "晴れ";
    }
    if (code <= 3) {
        return "曇り";
    }
    if (code <= 48) {
        return "霧";
    }
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) {
        return "雨";
    }
    if ((code >= 71 && code <= 77) || (code >= 85 && code <= 86)) {
        return "雪";
    }
    if (code >= 95) {
        return "雷";
    }
    return "曇り";
}

static const char *after_key(const char *json, const char *key)
{
    const char *p = strstr(json, key);
    if (!p) {
        return NULL;
    }
    p = strchr(p + strlen(key), '[');
    return p ? p + 1 : NULL;
}

static bool parse_daily(const char *json)
{
    const char *code_s = after_key(json, "\"weather_code\"");
    const char *max_s = after_key(json, "\"temperature_2m_max\"");
    const char *min_s = after_key(json, "\"temperature_2m_min\"");
    if (!code_s || !max_s || !min_s) {
        return false;
    }
    int code = atoi(code_s);
    float tmin_f = (float)atof(min_s);
    float tmax_f = (float)atof(max_s);
    int tmin = (int)(tmin_f + (tmin_f >= 0 ? 0.5f : -0.5f));
    int tmax = (int)(tmax_f + (tmax_f >= 0 ? 0.5f : -0.5f));
    char line[24];
    snprintf(line, sizeof(line), "%s %d/%d", code_jp(code), tmin, tmax);
    if (s_mu && xSemaphoreTake(s_mu, pdMS_TO_TICKS(50)) == pdTRUE) {
        strlcpy(s_line, line, sizeof(s_line));
        xSemaphoreGive(s_mu);
    }
    return true;
}

typedef struct {
    char *buf;
    size_t len;
} resp_t;

static esp_err_t on_http(esp_http_client_event_t *evt)
{
    resp_t *r = evt->user_data;
    if (evt->event_id != HTTP_EVENT_ON_DATA || !r->buf) {
        return ESP_OK;
    }
    if (r->len + evt->data_len >= WX_BODY) {
        return ESP_OK;
    }
    memcpy(r->buf + r->len, evt->data, evt->data_len);
    r->len += evt->data_len;
    r->buf[r->len] = '\0';
    return ESP_OK;
}

static bool fetch_once(void)
{
    char *body = heap_caps_malloc(WX_BODY, MALLOC_CAP_SPIRAM | MALLOC_CAP_8BIT);
    if (!body) {
        body = malloc(WX_BODY);
    }
    if (!body) {
        return false;
    }
    resp_t r = { .buf = body, .len = 0 };
    body[0] = '\0';
    esp_http_client_config_t cfg = {
        .url = WX_URL,
        .timeout_ms = 12000,
        .buffer_size = 1024,
        .buffer_size_tx = 512,
        .event_handler = on_http,
        .user_data = &r,
        .crt_bundle_attach = esp_crt_bundle_attach,
    };
    esp_http_client_handle_t c = esp_http_client_init(&cfg);
    if (!c) {
        free(body);
        return false;
    }
    esp_http_client_set_header(c, "User-Agent", "Fitin/1.0");
    esp_err_t err = esp_http_client_perform(c);
    int status = esp_http_client_get_status_code(c);
    esp_http_client_cleanup(c);
    bool ok = err == ESP_OK && status == 200 && parse_daily(body);
    if (!ok) {
        ESP_LOGW(TAG, "fetch %s status %d len %u", esp_err_to_name(err), status, (unsigned)r.len);
    } else {
        ESP_LOGI(TAG, "%s", s_line);
    }
    free(body);
    return ok;
}

static void weather_task(void *arg)
{
    (void)arg;
    for (;;) {
        if (!muse_wifi_connected() || muse_fit_busy() || muse_state_asleep()) {
            vTaskDelay(pdMS_TO_TICKS(WX_WAIT_MS));
            continue;
        }
        bool ok = fetch_once();
        vTaskDelay(pdMS_TO_TICKS(ok ? WX_OK_MS : WX_FAIL_MS));
    }
}

void muse_weather_init(void)
{
    s_mu = xSemaphoreCreateMutex();
    xTaskCreatePinnedToCore(weather_task, "wx", 8192, NULL, 3, NULL, MUSE_UI_CORE);
}

void muse_weather_line(char *out, size_t cap)
{
    if (!out || cap == 0) {
        return;
    }
    if (s_mu && xSemaphoreTake(s_mu, pdMS_TO_TICKS(20)) == pdTRUE) {
        strlcpy(out, s_line, cap);
        xSemaphoreGive(s_mu);
        return;
    }
    strlcpy(out, "--", cap);
}
