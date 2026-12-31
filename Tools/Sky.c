// Render a single still with the same kernel used in the benchmark.
#include "Cloud.h"
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
int main(int argc, char **argv) {
    if (argc != 2 || !check_sky()) return 1;
    uint8_t *rgba = malloc(kRowBytes*kSide);
    for (unsigned y=0; y<kSide; y++) draw_scanline(rgba+y*kRowBytes, y);
    CGColorSpaceRef rgb = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGDataProviderRef p = CGDataProviderCreateWithData(NULL, rgba, kRowBytes*kSide, NULL);
    CGImageRef img = CGImageCreate(kSide,kSide,8,32,kRowBytes,rgb,kCGImageAlphaLast,p,NULL,false,kCGRenderingIntentDefault);
    CFURLRef path = CFURLCreateFromFileSystemRepresentation(NULL,(UInt8 *)argv[1],strlen(argv[1]),false);
    CGImageDestinationRef dst = CGImageDestinationCreateWithURL(path,CFSTR("public.png"),1,NULL);
    CGImageDestinationAddImage(dst,img,NULL);
    int ok = CGImageDestinationFinalize(dst);
    CFRelease(dst); CFRelease(path); CGImageRelease(img); CGDataProviderRelease(p); CGColorSpaceRelease(rgb); free(rgba);
    return ok ? 0 : 2;
}
