#include "Runner.h"
#include <assert.h>
#include <time.h>
#include <pthread.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
static void *cancel_later(void *t) { usleep(120000); cb_cancel(t); return NULL; }
static uint64_t stamp(void) { return clock_gettime_nsec_np(CLOCK_UPTIME_RAW); }
int main(int argc, char **argv) {
    int workers = sysconf(_SC_NPROCESSORS_ONLN);
    assert(!cb_create(0,1) && !cb_create(1,0) && !cb_create(1,4));
    CBTask *cancel = cb_create(workers,3);
    pthread_t stopper;
    assert(!pthread_create(&stopper,NULL,cancel_later,cancel));
    assert(cb_run(cancel)==1);
    pthread_join(stopper,NULL);
    cb_release(cancel);
    puts("Cancellation passed");
    int mask=argc>1?atoi(argv[1]):3;
    CBTask *t=cb_create(workers,mask);
    uint64_t start=stamp();
    assert(cb_run(t)==0);
    double wall = (stamp()-start)/1e9;
    assert(cb_run(t)==-1);
    printf("wall %.6f s\n",wall);
    assert(wall >= (mask==3?20:10));
    for (int p=0;p<2;p++) {
        uint32_t bins[CB_BUCKETS], n=0;
        uint64_t time = cb_read(t,p,bins);
        for(int i=0; i<CB_BUCKETS; i++) n+=bins[i];
        if (!(mask&(1<<p))) { assert(time==0 && n==0); continue; }
        assert(time==10000000000ull && n>0);
        printf("%d threads, %u rows in %llu ns, score %.3f\n",p==0?workers:1,n,time,n*1024.0/CB_MS);
    }
    cb_release(t);
}
