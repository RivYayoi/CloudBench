#include "Cloud.h"
#include <stdio.h>
#include <stdlib.h>
int main(int argc, char **argv) {
    if (argc!=2 || !check_sky()) return 1;
    uint32_t base = kSide*(unsigned)atoi(argv[1]);
    uint8_t row[kRowBytes];
    for (uint32_t i=0; i<kSide; i++) {
        draw_scanline(row,base+i);
        if (fwrite(row,1,sizeof row,stdout)!=sizeof row) return 2;
    }
}
