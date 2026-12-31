#include "Cloud.h"
#include <stdio.h>
int main(void) {
    if (!check_sky()) return 1;
    unsigned passes[] = {0,1,20}, rows[] = {0,1,19,321,512,1023};
    unsigned char bytes[kRowBytes];
    for (int i=0;i<3;i++) for (int j=0;j<6;j++) {
        draw_scanline(bytes,passes[i]*kSide + rows[j]);
        fwrite(bytes,1,kRowBytes,stdout);
    }
    return 0;
}
