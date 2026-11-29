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

#include <stddef.h>

/* Today's forecast from Open-Meteo (Tokyo if the gadget has no GPS). */
void muse_weather_init(void);
/* Japanese one-liner, e.g. "晴れ 14/22". "--" until a fetch lands. */
void muse_weather_line(char *out, size_t cap);
