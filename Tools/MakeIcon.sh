#!/bin/sh
# Rebuild from the project root with sh Tools/MakeIcon.sh
# Optional first argument retains all PNG sizes in an existing scratch directory.
set -eu
project=$(cd "$(dirname "$0")/.." && pwd)
if [ "$#" -ge 1 ]; then
  tmp=$1
else
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
fi
mkdir -p "$tmp/CloudBench.iconset" "$project/Resources"
xcrun clang -O2 -Wall -x c - -o "$tmp/draw" -framework CoreGraphics -framework CoreFoundation -framework ImageIO <<'DRAW'
#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <ImageIO/ImageIO.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static CGContextRef ctx;
static CGColorSpaceRef rgb;
static CGFloat scale;
#define P(x,y) CGPointMake(x,y)
#define MOVE(x,y) CGPathMoveToPoint(path, NULL, x, y)
#define C(x1,y1,x2,y2,x3,y3) CGPathAddCurveToPoint(path, NULL, x1,y1,x2,y2,x3,y3)
#define L(x,y) CGPathAddLineToPoint(path, NULL, x, y)
#define END CGPathCloseSubpath(path)
#define COLOR(hex, alpha) ((hex >> 16) & 255) / 255., ((hex >> 8) & 255) / 255., (hex & 255) / 255., alpha

static CGPathRef tile(void) {
    CGMutablePathRef path = CGPathCreateMutable();
    MOVE(390,100); L(634,100);
    C(737,100,791,100,845,139); C(875,161,895,190,909,224);
    C(924,266,924,304,924,390); L(924,634);
    C(924,737,924,791,885,845); C(863,875,834,895,800,909);
    C(758,924,720,924,634,924); L(390,924);
    C(287,924,233,924,179,885); C(149,863,129,834,115,800);
    C(100,758,100,720,100,634); L(100,390);
    C(100,287,100,233,139,179); C(161,149,190,129,224,115);
    C(266,100,304,100,390,100); END;
    return path;
}

static CGPathRef cloud(void) {
    CGMutablePathRef path = CGPathCreateMutable();
    MOVE(328,721);
    C(248,721,184,657,184,578);
    C(184,503,242,440,313,435);
    C(332,337,419,264,522,264);
    C(627,264,718,342,732,446);
    C(794,462,840,516,840,583);
    C(840,660,778,721,702,721);
    END; return path;
}

static CGPathRef bars(void) {
    CGMutablePathRef path = CGPathCreateMutable();
    CGFloat w = scale <= .032 ? 80 : 76;
    for (int i=0; i<3; ++i) {
        double x = 512 + 112*(i-1) - w/2, y = 512 - 69*i;
        CGPathAddRoundedRect(path, NULL, CGRectMake(x,y,w,642-y),w*.44,w*.44);
    }
    return path;
}

static void fill(CGPathRef shape, CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    CGContextSetRGBFillColor(ctx, r,g,b,a);
    CGContextAddPath(ctx,shape);
    CGContextFillPath(ctx);
}
static void cast(CGPathRef shape, CGFloat offset, CGFloat blur, CGFloat alpha) {
    CGFloat shadowTint[] = {COLOR(0x000E36,alpha)};
    CGColorRef shadow = CGColorCreate(rgb, shadowTint);
    CGContextSaveGState(ctx);
    CGContextSetShadowWithColor(ctx, CGSizeMake(0,-offset*scale),blur*scale,shadow);
    fill(shape,COLOR(0x10268C,1));
    CGColorRelease(shadow);
    CGContextRestoreGState(ctx);
}
static void clip(CGPathRef shape) {
    CGContextAddPath(ctx, shape);
    CGContextClip(ctx);
}
static void blend(CGPoint start, CGPoint end, int count, const CGFloat *values, CGFloat radius) {
    CGGradientRef ramp = CGGradientCreateWithColorComponents(rgb,values,NULL,count);
    if (radius)
        CGContextDrawRadialGradient(ctx,ramp,start,0,end,radius,0);
    else
        CGContextDrawLinearGradient(ctx,ramp,start,end,
            kCGGradientDrawsBeforeStartLocation | kCGGradientDrawsAfterEndLocation);
    CGGradientRelease(ramp);
}
#define GRAD(start,end,...) do { \
  const CGFloat colors[] = { __VA_ARGS__ }; \
  blend(start,end,sizeof(colors)/sizeof(colors[0])/4,colors,0); \
} while(0)
#define GLOW(x,y,r,...) do { \
  const CGFloat colors[] = { __VA_ARGS__ }; \
  blend(P(x,y),P(x,y),sizeof(colors)/sizeof(colors[0])/4,colors,r); \
} while(0)
static void shifted(CGPathRef shape, CGFloat y, CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
    CGContextSaveGState(ctx);
    CGContextTranslateCTM(ctx,0,y);
    fill(shape,r,g,b,a);
    CGContextRestoreGState(ctx);
}
static void draw(void) {
    CGPathRef face=tile(), symbol=cloud(), glyph=bars();
    cast(face,18,30,.30);
    cast(face,4,7,.18);
    CGContextSaveGState(ctx);
    clip(face);
    GRAD(P(365,90),P(642,928),
         COLOR(0x18AFFC,1),COLOR(0x007BF8,1),COLOR(0x1849E5,1),COLOR(0x142BB6,1));
    GLOW(230,40,713,COLOR(0x82F4FE,.83),COLOR(0x22BAFF,.23),COLOR(0x278AFF,0));
    GLOW(933,830,575,COLOR(0x5728EE,.82),COLOR(0x4A21EE,0));
    GLOW(180,980,610,COLOR(0x1183FF,.75),COLOR(0x0057FF,0));

    // A pair of gently curved, translucent highlights wrap around the glass.
    CGMutablePathRef path=CGPathCreateMutable();
    MOVE(0,0); L(1024,0); L(1024,149);
    C(825,584,260,379,0,843); END;
    CGContextSaveGState(ctx); clip(path);
    GRAD(P(100,470),P(845,227),COLOR(0xD0FFFF,.12),COLOR(0x89F7FF,0));
    CGContextRestoreGState(ctx); CGPathRelease(path);
    path=CGPathCreateMutable(); MOVE(0,1024); L(0,951);
    C(300,636,690,946,1024,384);
    L(1024,1024); END;
    CGContextSaveGState(ctx); clip(path);
    GRAD(P(812,622),P(903,857),COLOR(0x75DFFF,.18),COLOR(0x8275FF,0));
    CGContextRestoreGState(ctx); CGPathRelease(path);
    CGContextSaveGState(ctx);
    CGContextSetLineWidth(ctx,11);
    CGContextAddPath(ctx,face);
    CGContextReplacePathWithStrokedPath(ctx);
    CGContextClip(ctx);
    GRAD(P(512,96),P(512,930),
         COLOR(0xDCFFFF,.45),COLOR(0xA6E9FF,.04),COLOR(0x080D73,.25));
    CGContextRestoreGState(ctx);

    // Cloud with recessed performance bars.
    cast(symbol,28,51,.29);
    cast(symbol,12,14,.17);
    shifted(symbol,8,COLOR(0x9BBFFF,1));
    CGContextSaveGState(ctx);
    clip(symbol);
    GRAD(P(486,290),P(551,730),COLOR(0xFFFFFF,1),COLOR(0xFFFFFF,1),
         COLOR(0xF6FCFF,1),COLOR(0xD9EAFF,1));
    GLOW(290,476,320,COLOR(0xFFFFFF,.85),COLOR(0xFFFFFF,0));
    CGContextRestoreGState(ctx);
    shifted(glyph,5,COLOR(0xFFFFFF,.85));
    shifted(glyph,-4,COLOR(0x92B5FB,.75));
    CGContextSaveGState(ctx);
    clip(glyph);
    GRAD(P(535,373),P(590,636),COLOR(0x0269F6,1),COLOR(0x107DFF,1),COLOR(0x1A48E9,1));
    CGContextSetRGBStrokeColor(ctx,COLOR(0x0427A2,.27));
    CGContextSetLineWidth(ctx,10);
    CGContextTranslateCTM(ctx,0,3);
    CGContextAddPath(ctx,glyph);
    CGContextStrokePath(ctx);
    CGContextRestoreGState(ctx);
    CGContextRestoreGState(ctx);
    CGPathRelease(face); CGPathRelease(symbol); CGPathRelease(glyph);
}
int main(int argc, char *argv[]) {
    if(argc!=3) return 1;
    int size=atoi(argv[1]);
    rgb=CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    ctx=CGBitmapContextCreate(NULL,size,size,8,0,rgb,kCGImageAlphaPremultipliedLast);
    if(!ctx) return 2;
    scale=size/1024.;
    CGContextTranslateCTM(ctx,0,size);
    CGContextScaleCTM(ctx,scale,-scale);
    draw();
    CGImageRef image=CGBitmapContextCreateImage(ctx);
    CFURLRef url=CFURLCreateFromFileSystemRepresentation(NULL,(const UInt8*)argv[2],strlen(argv[2]),false);
    CGImageDestinationRef file=CGImageDestinationCreateWithURL(url,CFSTR("public.png"),1,NULL);
    CGImageDestinationAddImage(file,image,NULL);
    bool ok=CGImageDestinationFinalize(file);
    CFRelease(file); CFRelease(url); CGImageRelease(image); CGContextRelease(ctx); CGColorSpaceRelease(rgb);
    return ok?0:3;
}
DRAW
for n in 16 32 128 256 512; do
  "$tmp/draw" "$n" "$tmp/CloudBench.iconset/icon_${n}x${n}.png"
  "$tmp/draw" "$((n*2))" "$tmp/CloudBench.iconset/icon_${n}x${n}@2x.png"
done
iconutil -c icns "$tmp/CloudBench.iconset" -o "$project/Resources/CloudBench.icns"
