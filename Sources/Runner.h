#pragma once
#include <stdint.h>
#include <stdbool.h>
// phase 0: multi, phase 1: single. Mask 1, 2, or 3. Each task is single-use.
enum { CB_BUCKETS = 50, CB_MS = 10000 };
typedef struct CBTask CBTask;
CBTask *cb_create(int thread_count, int mask);
void cb_cancel(CBTask *task);
int cb_run(CBTask *task); // 0 done, 1 cancelled, -1 resources, -2 math check
uint64_t cb_read(CBTask *task, int phase, uint32_t *rows); // ns elapsed, 50 buckets
void cb_release(CBTask *task); // only after joining the runner
