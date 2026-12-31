#pragma once
#include <stdint.h>
#include <stdbool.h>

enum { kSide = 1024, kRowBytes = 4 * kSide };
void prepare_sky(void);
void draw_scanline(uint8_t *dest, uint32_t lineNumber);
bool check_sky(void);
