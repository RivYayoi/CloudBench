// CloudBench – an independent scalar implementation of the 17.01.64 workload.
// Mathematical description and numerical reference: github.com/lebowitz/cpuz-clouds
// Compile with FP contraction, fast math and automatic vectorization disabled.
#include "Cloud.h"
#include <math.h>
#include <pthread.h>
#include <string.h>
#if defined(__x86_64__)
#include <emmintrin.h>
#endif

typedef struct { float x, y; } Point;
static float wave[4097];
static pthread_once_t ready = PTHREAD_ONCE_INIT;

static void setup(void) {
    for (int i = 0; i < 4096; ++i) {
        float phase = i * (6.2831850f / 256.f);
        wave[i] = (float)sin((double)phase);
    }
    // Legacy sine rounding: the reference differs from Darwin by one ULP here.
    wave[3103] = 0x1.610af6p-1f;
    wave[4096] = wave[0];
}
void prepare_sky(void) { pthread_once(&ready, setup); }

// Clang may otherwise use packed conversions even when both vectorizers are
// disabled. Match the scalar x86 truncation used for this workload.
static inline int truncate_lane(float value) {
#if defined(__x86_64__)
    return _mm_cvttss_si32(_mm_set_ss(value));
#else
    return (int)value;
#endif
}
static inline float lattice(float a) {
    int whole = truncate_lane(a);
    return (float)(whole - (a < (float)whole));
}
static inline float lookup(float phase) {
    float t = (phase < 0 ? phase + 1.f : phase);
    return 43758.546875f * wave[truncate_lane(t * 1024.f * 4.f)];
}
static inline float component(float dot) {
    float cycles = dot * 0.15915495f;
    float delta = cycles - (float)truncate_lane(cycles);
    float scaled = lookup(delta);
    // The workload evaluates both lookup paths. Keep them independent, even at -O2.
    #if defined(__aarch64__)
    __asm__ volatile ("" : "+w"(delta));
    #else
    __asm__ volatile ("" : "+x"(delta));
    #endif
    return 2.f * (scaled - (float)truncate_lane(lookup(delta))) - 1.f;
}
static inline float vertex(Point cell, Point d) {
    float fall = 0.5f - (d.x*d.x + d.y*d.y);
    if (fall < 0) fall = 0;
    float gx = component(127.1f*cell.x + 311.7f*cell.y);
    float gy = component(269.5f*cell.x + 183.3f*cell.y);
    return (fall*fall*fall*fall) * (gx*d.x + gy*d.y);
}
static __attribute__((noinline)) float simplex(Point p) {
    const float g = 0.21132487f;
    float skew = 0.36602542f * (p.x + p.y);
    Point origin = {lattice(p.x+skew), lattice(p.y+skew)};
    float back = (origin.x + origin.y) * g;
    Point d = {p.x-origin.x+back, p.y-origin.y+back};
    Point step = d.x > d.y ? (Point){1,0} : (Point){0,1};
    float low = vertex(origin, d);
    float mid = vertex((Point){origin.x+step.x, origin.y+step.y},
                       (Point){d.x-step.x+g, d.y-step.y+g});
    float high = vertex((Point){origin.x+1, origin.y+1},
                        (Point){d.x-1+2*g, d.y-1+2*g});
    return low + mid + high;
}

typedef struct { float freq, amplitude, gain; int layers; bool ridged; } Field;
static const Field fields[4] = {
    {1.1f, .8f, .7f, 10, true}, {1.1f, .7f, .6f, 10, false},
    {2.2f, .4f, .6f, 7, false}, {0x1.a66668p+1f, .4f, .6f, 7, true}
};
static __attribute__((noinline)) float sample(Point uv, const Field *field) {
    Point v = {uv.x*field->freq, uv.y*field->freq};
    float weight = field->amplitude, sum = 0;
    for (int level = 0; level < field->layers; level++) {
        float value = simplex(v) * (40.f*weight);
        sum += field->ridged ? fabsf(value) : value;
        weight *= field->gain;
        v = (Point){1.6f*v.x - 1.2f*v.y, 1.2f*v.x + 1.6f*v.y};
    }
    return sum;
}
static inline float unit(float v) { return v < 0 ? 0 : (v > 1 ? 1 : v); }

static inline void shade(Point uv, uint8_t *out) {
    float shape = sample(uv, fields), contrast = sample(uv, fields+1);
    float cover = (shape+contrast) * contrast * 8.f * shape + .2f;
    float detail = sample(uv, fields+2) + sample(uv, fields+3);
    float light = unit(detail*.6f+.5f), opacity = unit(cover+detail);
    float sky = 1.f-opacity;
    out[0] = (uint8_t)(255.f*(unit(light+.1f)*opacity + .2f*sky));
    out[1] = (uint8_t)(255.f*(unit(light+.2f)*opacity + .4f*sky));
    out[2] = (uint8_t)(255.f*(unit(.9f*light+.3f)*opacity + .6f*sky));
    out[3] = 255;
}
void draw_scanline(uint8_t *dest, uint32_t lineNumber) {
    const uint32_t frame = lineNumber / kSide, y = (lineNumber % kSide) + frame;
    for (int x = 0; x < kSide; ++x)
        shade((Point){(float)(x + frame)/kSide, (float)y/kSide}, dest+4*x);
}

// Short, deterministic test of the port before accepting scores on this machine.
bool check_sky(void) {
    prepare_sky();
    uint8_t row[kRowBytes];
    draw_scanline(row, 0);
    return !memcmp(row, (uint8_t[]){71,117,160,255,77,121,163,255}, 8)
        && !memcmp(row+2048, (uint8_t[]){175,200,211,255}, 4)
        && !memcmp(row+4092, (uint8_t[]){62,111,159,255}, 4);
}
