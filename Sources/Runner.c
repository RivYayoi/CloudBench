// One 10-second monotonic window for each phase. Workers claim one row at a
// time and record only whole rows with an end timestamp within that window.
#include "Runner.h"
#include "Cloud.h"
#include <pthread.h>
#include <sys/qos.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>
#include <stdatomic.h>
#include <unistd.h>

#define LIMIT ((uint64_t)CB_MS * 1000000)
#define SLICE (LIMIT / CB_BUCKETS)
typedef struct {
    _Atomic uint64_t begin;
    _Atomic uint32_t rows[CB_BUCKETS];
} Measurement;
struct CBTask {
    int count, mask;
    Measurement samples[2];
    _Atomic bool stop;
    _Atomic bool used;
};
typedef struct {
    pthread_mutex_t mutex;
    pthread_cond_t gate;
    int ready;
    bool launched;
    _Atomic uint32_t next;
    CBTask *task;
    Measurement *metric;
    uint8_t *image;
    _Atomic bool occupied[kSide];
} Group;

static inline uint64_t clock_ns(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }

CBTask *cb_create(int count, int mask) {
    if (mask < 1 || mask > 3 || count < 1 || count > 1024) return NULL;
    CBTask *t = calloc(1, sizeof(CBTask));
    if (!t) return NULL;
    t->count = count;
    t->mask = mask;
    return t;
}
void cb_cancel(CBTask *t) { atomic_store(&t->stop, true); }
void cb_release(CBTask *t) { free(t); }

uint64_t cb_read(CBTask *t, int phase, uint32_t *rows) {
    if (!t || !rows || (phase != 0 && phase != 1)) return 0;
    const Measurement *m = &t->samples[phase];
    uint64_t begin = atomic_load(&m->begin);
    for (int i=0; i<CB_BUCKETS; i++) rows[i] = atomic_load(&m->rows[i]);
    if (!begin) return 0;
    uint64_t elapsed = clock_ns() - begin;
    return elapsed > LIMIT ? LIMIT : elapsed;
}

static void *worker(void *opaque) {
    Group *g = opaque;
    pthread_set_qos_class_self_np(QOS_CLASS_USER_INITIATED, 0);
    pthread_mutex_lock(&g->mutex);
    ++g->ready;
    pthread_cond_broadcast(&g->gate);
    while (!g->launched) pthread_cond_wait(&g->gate, &g->mutex);
    pthread_mutex_unlock(&g->mutex);
    uint64_t start = atomic_load(&g->metric->begin);
    uint8_t alternate[kRowBytes];
    while (!atomic_load_explicit(&g->task->stop, memory_order_relaxed)) {
        if (clock_ns() - start >= LIMIT) break;
        uint32_t line = atomic_fetch_add_explicit(&g->next, 1, memory_order_relaxed);
        unsigned y = line % kSide;
        // A preempted worker may still own this row from a preceding frame.
        bool taken = atomic_exchange_explicit(&g->occupied[y], true, memory_order_acquire);
        draw_scanline(taken ? alternate : (g->image + y*kRowBytes), line);
        if (!taken) atomic_store_explicit(&g->occupied[y], false, memory_order_release);
        uint64_t elapsed = clock_ns() - start;
        if (elapsed >= LIMIT) break;
        atomic_fetch_add_explicit(&g->metric->rows[elapsed/SLICE], 1, memory_order_relaxed);
    }
    return NULL;
}
static int phase(CBTask *t, int index) {
    int count = index == 0 ? t->count : 1;
    pthread_t pool[count];
    Group g = { .mutex=PTHREAD_MUTEX_INITIALIZER, .gate=PTHREAD_COND_INITIALIZER,
                .task=t, .metric=&t->samples[index] };
    g.image = malloc(kRowBytes*kSide);
    if (!g.image) return -1;
    memset(g.image,0,kRowBytes*kSide);
    int made = 0;
    for (; made<count; ++made) {
        if (atomic_load(&t->stop) || pthread_create(&pool[made], NULL, worker, &g)) break;
    }
    int result = 0;
    if (made != count && !atomic_load(&t->stop)) {
        result = -1;
        cb_cancel(t);
    }
    pthread_mutex_lock(&g.mutex);
    while (g.ready < made) pthread_cond_wait(&g.gate,&g.mutex);
    atomic_store(&g.metric->begin, clock_ns());
    g.launched = true;
    pthread_cond_broadcast(&g.gate);
    pthread_mutex_unlock(&g.mutex);
    for (int i=0; i<made; i++) pthread_join(pool[i],NULL);
    pthread_cond_destroy(&g.gate);
    pthread_mutex_destroy(&g.mutex);
    free(g.image);
    if (result) return result;
    return atomic_load(&t->stop) ? 1 : 0;
}
int cb_run(CBTask *t) {
    if (!t || atomic_exchange(&t->used,true)) return -1;
    if (atomic_load(&t->stop)) return 1;
    if (!check_sky()) return -2;
    if (t->mask & 1) {
        int r = phase(t,0);
        if (r || t->mask==1) return r;
        usleep(10000);
    }
    if (atomic_load(&t->stop)) return 1;
    return phase(t,1);
}
