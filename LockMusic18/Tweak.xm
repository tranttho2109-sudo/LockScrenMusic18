// LockMusic18 - Modern iOS 17/18 Frosted Glass Lock Screen Now Playing Card for iOS 6
// Target: iOS 6.0+ (armv7 / iPhone 4S) | SpringBoard only | ARC | Zero Obj-C literals

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Accelerate/Accelerate.h>
#import <MediaPlayer/MediaPlayer.h>
#import <dlfcn.h>
#import <math.h>

// ============================================================================
// Private SpringBoard & MediaRemote Declarations (guarded at runtime)
// ============================================================================
@interface SBApplication : NSObject
- (NSString *)displayIdentifier;
@end

@interface SBUIController : NSObject
+ (id)sharedInstance;
- (UIView *)wallpaperView;
- (UIView *)contentView;
@end

@interface SBMediaController : NSObject
+ (id)sharedInstance;
- (BOOL)isPlaying;
- (BOOL)hasTrack;
- (BOOL)togglePlayPause;
- (BOOL)play;
- (BOOL)pause;
- (BOOL)changeTrack:(int)direction;
- (NSString *)nowPlayingTitle;
- (NSString *)nowPlayingArtist;
- (NSString *)nowPlayingAlbum;
- (SBApplication *)nowPlayingApplication;
- (NSDictionary *)_nowPlayingInfo;
- (void)_nowPlayingInfoChanged;
- (void)_nowPlayingAppIsPlayingDidChange;
- (float)volume;
- (void)setVolume:(float)volume;
@end

@interface SBAwayView : UIView
- (UIView *)lockBar;
- (UIView *)controlsView;
- (void)setShowingMediaControls:(BOOL)showing;
- (BOOL)showingMediaControls;
- (void)showNowPlayingArt:(BOOL)show;
- (void)updateNowPlayingArt;
- (void)showMediaControls;
- (void)hideMediaControls;
- (BOOL)shouldShowChargingView;
- (void)showChargingView;
- (void)updateChargingView;
- (void)setShowingChargingView:(BOOL)showing;
- (void)lockBarUnlocked:(id)lockBar;
@end

@interface TPBottomLockBar : UIView
- (void)unlock;
@end

@interface SBAwayLockBar : TPBottomLockBar
- (void)unlock;
@end

@interface SBAwayDateView : UIView
- (void)setTitle:(NSString *)title;
@end

@interface SBNowPlayingArtView : UIView
- (void)setAlbumArtImage:(UIImage *)image maxSize:(CGSize)maxSize;
@end

@interface SBAwayChargingView : UIView
- (void)addChargingView;
@end

@interface SBBatteryChargingView : UIView
@end

@interface SBAwayBulletinListView : UIView
@end

@interface SBAwayBulletinListController : NSObject
- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed;
- (void)observer:(id)observer removeBulletin:(id)bulletin;
- (void)observer:(id)observer modifyBulletin:(id)bulletin;
@end

@interface SBAlertItemsController : NSObject
- (void)activateAlertItem:(id)item;
@end

@interface SBAwayController : NSObject
+ (id)sharedAwayController;
+ (id)sharedAwayControllerIfExists;
- (SBAwayView *)awayView;
- (BOOL)isLocked;
- (BOOL)isDimmed;
- (void)lock;
- (void)frontLocked:(BOOL)locked animate:(BOOL)animate automatically:(BOOL)automatically;
- (void)undimScreen;
- (void)dimScreen:(BOOL)dim;
- (void)restartDimTimer:(float)duration;
- (void)unlockWithSound:(BOOL)sound;
- (void)unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock;
- (void)unlockWithSound:(BOOL)sound alertDisplay:(id)alert;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockType:(int)type;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockSource:(int)source;
- (void)_finishedUnlockAttemptWithStatus:(BOOL)status;
- (void)enableLockScreenBundleWithName:(NSString *)name activationContext:(id)ctx;
- (void)activatePluginWithName:(NSString *)name;
@end

// Optional MediaRemote dynamic seek helper (for 3rd-party apps)
typedef void (*LM18MRSetElapsedTimeFn)(double elapsedTime);
static void LM18TryMediaRemoteSetElapsedTime(double seconds) {
    static BOOL resolved = NO;
    static LM18MRSetElapsedTimeFn fn = NULL;
    if (!resolved) {
        resolved = YES;
        void *handle = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_LAZY);
        if (handle) {
            fn = (LM18MRSetElapsedTimeFn)dlsym(handle, "MRMediaRemoteSetElapsedTime");
        }
    }
    if (fn) {
        fn(seconds);
    }
}

// ============================================================================
// Fluid Animation Curve & Helpers
// ============================================================================
static void LM18FluidAnimate(NSTimeInterval duration,
                             void (^animations)(void),
                             void (^completion)(BOOL finished)) {
    [CATransaction begin];
    [CATransaction setAnimationTimingFunction:
        [CAMediaTimingFunction functionWithControlPoints:0.20f :0.96f :0.30f :1.0f]];
    [UIView animateWithDuration:duration
                          delay:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:animations
                     completion:completion];
    [CATransaction commit];
}

static void LM18SmoothAnimate(NSTimeInterval duration,
                              void (^animations)(void),
                              void (^completion)(BOOL finished)) {
    [CATransaction begin];
    [CATransaction setAnimationTimingFunction:
        [CAMediaTimingFunction functionWithControlPoints:0.25f :0.90f :0.35f :1.0f]];
    [UIView animateWithDuration:duration
                          delay:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:animations
                     completion:completion];
    [CATransaction commit];
}

static void LM18RestartLockScreenDimTimer(void) {
    Class acCls = NSClassFromString(@"SBAwayController");
    if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
        SBAwayController *ac = [acCls sharedAwayControllerIfExists];
        if (ac && [ac respondsToSelector:@selector(restartDimTimer:)]) {
            [ac restartDimTimer:10.0f];
        }
    }
}

static NSString *LM18FormatTime(double seconds, BOOL negative) {
    if (!isfinite(seconds) || seconds < 0.0) seconds = 0.0;
    NSInteger total = (NSInteger)floor(seconds + 0.5);
    NSInteger mins = total / 60;
    NSInteger secs = total % 60;
    if (mins >= 60) {
        NSInteger hrs = mins / 60;
        mins = mins % 60;
        return [NSString stringWithFormat:@"%s%ld:%02ld:%02ld",
                negative ? "-" : "", (long)hrs, (long)mins, (long)secs];
    }
    return [NSString stringWithFormat:@"%s%ld:%02ld",
            negative ? "-" : "", (long)mins, (long)secs];
}

// ============================================================================
// Fast Opaque vImage Frosted Blur & Dominant Tint Helpers (iOS 6 SGX543)
// ============================================================================
static UIImage *LM18BlurBuffer(void *inBuf, void *outBuf, size_t width, size_t height, size_t bytesPerRow, uint32_t kernel) {
    vImage_Buffer src = { inBuf, height, width, bytesPerRow };
    vImage_Buffer dst = { outBuf, height, width, bytesPerRow };

    vImage_Error err = vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    if (err == kvImageNoError) {
        err = vImageBoxConvolve_ARGB8888(&dst, &src, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    }
    if (err == kvImageNoError) {
        err = vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    }

    UIImage *result = nil;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    if (cs) {
        void *finalBuf = (err == kvImageNoError) ? outBuf : inBuf;
        CGContextRef outCtx = CGBitmapContextCreate(finalBuf, width, height, 8, bytesPerRow, cs,
                                                    kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
        if (outCtx) {
            CGImageRef imgRef = CGBitmapContextCreateImage(outCtx);
            if (imgRef) {
                result = [UIImage imageWithCGImage:imgRef];
                CGImageRelease(imgRef);
            }
            CGContextRelease(outCtx);
        }
        CGColorSpaceRelease(cs);
    }
    return result;
}

static UIImage *LM18BlurredImageFromImage(UIImage *image, CGSize targetAspect) {
    if (!image) return nil;
    CGFloat aspect = (targetAspect.width > 1.0f) ? (targetAspect.height / targetAspect.width) : 1.5f;
    size_t width = 64;
    size_t height = (size_t)MAX(64.0f, floorf((float)(64.0f * aspect)));
    size_t bytesPerRow = width * 4;
    size_t bufSize = bytesPerRow * height;

    void *inBuf = calloc(1, bufSize);
    void *outBuf = malloc(bufSize);
    if (!inBuf || !outBuf) {
        if (inBuf) free(inBuf);
        if (outBuf) free(outBuf);
        return nil;
    }

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                             kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    if (!ctx) {
        if (cs) CGColorSpaceRelease(cs);
        free(inBuf);
        free(outBuf);
        return nil;
    }

    CGContextSetRGBFillColor(ctx, 0.08f, 0.08f, 0.11f, 1.0f);
    CGContextFillRect(ctx, CGRectMake(0.0f, 0.0f, (CGFloat)width, (CGFloat)height));
    CGContextSetInterpolationQuality(ctx, kCGInterpolationMedium);

    CGSize imgSz = image.size;
    CGFloat drawW = (CGFloat)width;
    CGFloat drawH = (CGFloat)height;
    CGFloat drawX = 0.0f;
    CGFloat drawY = 0.0f;
    if (imgSz.width > 0.0f && imgSz.height > 0.0f) {
        CGFloat scale = MAX((CGFloat)width / imgSz.width, (CGFloat)height / imgSz.height);
        drawW = imgSz.width * scale;
        drawH = imgSz.height * scale;
        drawX = ((CGFloat)width - drawW) * 0.5f;
        drawY = ((CGFloat)height - drawH) * 0.5f;
    }
    CGContextDrawImage(ctx, CGRectMake(drawX, drawY, drawW, drawH), image.CGImage);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);

    UIImage *res = LM18BlurBuffer(inBuf, outBuf, width, height, bytesPerRow, 15);
    free(inBuf);
    free(outBuf);
    return res;
}

static UIImage *LM18BlurredLockWallpaper(SBAwayView *awayView, UIView *hideA, UIView *hideB, UIView *hideC) {
    UIView *sourceView = nil;
    BOOL hidA = hideA ? hideA.hidden : YES;
    BOOL hidB = hideB ? hideB.hidden : YES;
    BOOL hidC = hideC ? hideC.hidden : YES;
    BOOL capturingAway = NO;

    // Prefer rendering the Lock Screen window itself (with our card & stock art hidden)
    // so the blur always matches the actual Lock Screen wallpaper (not Home wallpaper).
    if (awayView) {
        sourceView = awayView.window ? awayView.window : awayView;
        capturingAway = YES;
        if (hideA) hideA.hidden = YES;
        if (hideB) hideB.hidden = YES;
        if (hideC) hideC.hidden = YES;
    }
    if (!sourceView) {
        Class uiCls = NSClassFromString(@"SBUIController");
        if (uiCls && [uiCls respondsToSelector:@selector(sharedInstance)]) {
            SBUIController *uic = [uiCls sharedInstance];
            if (uic && [uic respondsToSelector:@selector(wallpaperView)]) {
                UIView *wv = [uic wallpaperView];
                if (wv && wv.bounds.size.width >= 100.0f && wv.bounds.size.height >= 100.0f) {
                    sourceView = wv;
                }
            }
        }
    }
    if (!sourceView) return nil;

    CGSize srcSize = sourceView.bounds.size;
    if (srcSize.width < 100.0f || srcSize.height < 100.0f) {
        if (capturingAway) {
            if (hideA) hideA.hidden = hidA;
            if (hideB) hideB.hidden = hidB;
            if (hideC) hideC.hidden = hidC;
        }
        return nil;
    }

    size_t width = 64;
    size_t height = (size_t)MAX(64.0f, floorf((float)(64.0f * (srcSize.height / srcSize.width))));
    size_t bytesPerRow = width * 4;
    size_t bufSize = bytesPerRow * height;

    void *inBuf = calloc(1, bufSize);
    void *outBuf = malloc(bufSize);
    if (!inBuf || !outBuf) {
        if (inBuf) free(inBuf);
        if (outBuf) free(outBuf);
        if (capturingAway) {
            if (hideA) hideA.hidden = hidA;
            if (hideB) hideB.hidden = hidB;
            if (hideC) hideC.hidden = hidC;
        }
        return nil;
    }

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                             kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
    if (!ctx) {
        if (cs) CGColorSpaceRelease(cs);
        free(inBuf);
        free(outBuf);
        if (capturingAway) {
            if (hideA) hideA.hidden = hidA;
            if (hideB) hideB.hidden = hidB;
            if (hideC) hideC.hidden = hidC;
        }
        return nil;
    }

    CGContextSetRGBFillColor(ctx, 0.08f, 0.09f, 0.12f, 1.0f);
    CGContextFillRect(ctx, CGRectMake(0.0f, 0.0f, (CGFloat)width, (CGFloat)height));
    CGContextTranslateCTM(ctx, 0.0f, (CGFloat)height);
    CGContextScaleCTM(ctx, (CGFloat)width / srcSize.width, -((CGFloat)height / srcSize.height));
    [sourceView.layer renderInContext:ctx];
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);

    if (capturingAway) {
        if (hideA) hideA.hidden = hidA;
        if (hideB) hideB.hidden = hidB;
        if (hideC) hideC.hidden = hidC;
    }

    UIImage *res = LM18BlurBuffer(inBuf, outBuf, width, height, bytesPerRow, 15);
    free(inBuf);
    free(outBuf);
    return res;
}

static UIColor *LM18AverageColorFromImage(UIImage *image) {
    if (!image || !image.CGImage) return [UIColor colorWithWhite:0.12f alpha:1.0f];
    unsigned char rgba[4] = { 24, 24, 30, 255 };
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    if (!cs) return [UIColor colorWithWhite:0.12f alpha:1.0f];
    CGContextRef ctx = CGBitmapContextCreate(rgba, 1, 1, 8, 4, cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    if (ctx) {
        CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
        CGContextDrawImage(ctx, CGRectMake(0.0f, 0.0f, 1.0f, 1.0f), image.CGImage);
        CGContextRelease(ctx);
    }
    CGColorSpaceRelease(cs);
    CGFloat r = (CGFloat)rgba[0] / 255.0f;
    CGFloat g = (CGFloat)rgba[1] / 255.0f;
    CGFloat b = (CGFloat)rgba[2] / 255.0f;
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0f];
}

// ============================================================================
// Crisp Retina @2x CoreGraphics Vector Icons (Cached Once)
// ============================================================================
static UIImage *LM18PlayIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(24.0f, 26.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetStrokeColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextSetLineWidth(ctx, 2.4f);

    CGMutablePathRef path = CGPathCreateMutable();
    CGPathMoveToPoint(path, NULL, 4.5f, 3.0f);
    CGPathAddLineToPoint(path, NULL, 21.0f, 13.0f);
    CGPathAddLineToPoint(path, NULL, 4.5f, 23.0f);
    CGPathCloseSubpath(path);
    CGContextAddPath(ctx, path);
    CGContextDrawPath(ctx, kCGPathFillStroke);
    CGPathRelease(path);

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18PauseIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(24.0f, 26.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    [[UIColor whiteColor] setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.5f, 2.5f, 6.2f, 21.0f) cornerRadius:2.2f] fill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(14.3f, 2.5f, 6.2f, 21.0f) cornerRadius:2.2f] fill];
    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18DoubleTriangleIcon(BOOL forward) {
    CGSize sz = CGSizeMake(30.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetStrokeColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextSetLineWidth(ctx, 2.0f);

    if (forward) {
        CGMutablePathRef p1 = CGPathCreateMutable();
        CGPathMoveToPoint(p1, NULL, 3.0f, 3.0f);
        CGPathAddLineToPoint(p1, NULL, 14.5f, 10.0f);
        CGPathAddLineToPoint(p1, NULL, 3.0f, 17.0f);
        CGPathCloseSubpath(p1);
        CGContextAddPath(ctx, p1);
        CGContextDrawPath(ctx, kCGPathFillStroke);
        CGPathRelease(p1);

        CGMutablePathRef p2 = CGPathCreateMutable();
        CGPathMoveToPoint(p2, NULL, 15.5f, 3.0f);
        CGPathAddLineToPoint(p2, NULL, 27.0f, 10.0f);
        CGPathAddLineToPoint(p2, NULL, 15.5f, 17.0f);
        CGPathCloseSubpath(p2);
        CGContextAddPath(ctx, p2);
        CGContextDrawPath(ctx, kCGPathFillStroke);
        CGPathRelease(p2);
    } else {
        CGMutablePathRef p1 = CGPathCreateMutable();
        CGPathMoveToPoint(p1, NULL, 14.5f, 3.0f);
        CGPathAddLineToPoint(p1, NULL, 3.0f, 10.0f);
        CGPathAddLineToPoint(p1, NULL, 14.5f, 17.0f);
        CGPathCloseSubpath(p1);
        CGContextAddPath(ctx, p1);
        CGContextDrawPath(ctx, kCGPathFillStroke);
        CGPathRelease(p1);

        CGMutablePathRef p2 = CGPathCreateMutable();
        CGPathMoveToPoint(p2, NULL, 27.0f, 3.0f);
        CGPathAddLineToPoint(p2, NULL, 15.5f, 10.0f);
        CGPathAddLineToPoint(p2, NULL, 27.0f, 17.0f);
        CGPathCloseSubpath(p2);
        CGContextAddPath(ctx, p2);
        CGContextDrawPath(ctx, kCGPathFillStroke);
        CGPathRelease(p2);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18PrevIconImage(void) {
    static UIImage *img = nil;
    if (!img) img = LM18DoubleTriangleIcon(NO);
    return img;
}

static UIImage *LM18NextIconImage(void) {
    static UIImage *img = nil;
    if (!img) img = LM18DoubleTriangleIcon(YES);
    return img;
}

static UIImage *LM18AirPlayIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(22.0f, 22.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetStrokeColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    CGPoint center = CGPointMake(11.0f, 11.2f);
    CGFloat startA = (CGFloat)(M_PI * 0.72);
    CGFloat endA   = (CGFloat)(M_PI * 2.28);

    CGFloat radii[3] = { 8.4f, 5.6f, 2.8f };
    for (int i = 0; i < 3; i++) {
        CGContextSetLineWidth(ctx, 1.45f);
        CGContextAddArc(ctx, center.x, center.y, radii[i], startA, endA, 0);
        CGContextStrokePath(ctx);
    }

    // Center dot
    CGContextFillEllipseInRect(ctx, CGRectMake(center.x - 1.1f, center.y - 1.1f, 2.2f, 2.2f));

    // Bottom triangle
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextSetLineWidth(ctx, 1.0f);
    CGMutablePathRef tri = CGPathCreateMutable();
    CGPathMoveToPoint(tri, NULL, 11.0f, 13.8f);
    CGPathAddLineToPoint(tri, NULL, 15.2f, 19.2f);
    CGPathAddLineToPoint(tri, NULL, 6.8f, 19.2f);
    CGPathCloseSubpath(tri);
    CGContextAddPath(ctx, tri);
    CGContextDrawPath(ctx, kCGPathFillStroke);
    CGPathRelease(tri);

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18SpeakerIconImage(BOOL loud) {
    CGSize sz = CGSizeMake(18.0f, 16.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetStrokeColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);
    CGContextSetLineCap(ctx, kCGLineCapRound);

    // Speaker body
    CGMutablePathRef spk = CGPathCreateMutable();
    CGPathMoveToPoint(spk, NULL, 2.0f, 6.0f);
    CGPathAddLineToPoint(spk, NULL, 5.2f, 6.0f);
    CGPathAddLineToPoint(spk, NULL, 9.0f, 2.8f);
    CGPathAddLineToPoint(spk, NULL, 9.0f, 13.2f);
    CGPathAddLineToPoint(spk, NULL, 5.2f, 10.0f);
    CGPathAddLineToPoint(spk, NULL, 2.0f, 10.0f);
    CGPathCloseSubpath(spk);
    CGContextAddPath(ctx, spk);
    CGContextFillPath(ctx);
    CGPathRelease(spk);

    if (loud) {
        CGContextSetLineWidth(ctx, 1.35f);
        CGContextAddArc(ctx, 9.5f, 8.0f, 3.2f, (CGFloat)(-M_PI * 0.32), (CGFloat)(M_PI * 0.32), 0);
        CGContextStrokePath(ctx);
        CGContextAddArc(ctx, 9.5f, 8.0f, 5.8f, (CGFloat)(-M_PI * 0.36), (CGFloat)(M_PI * 0.36), 0);
        CGContextStrokePath(ctx);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18PlaceholderArtworkImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(96.0f, 96.0f);
    UIGraphicsBeginImageContextWithOptions(sz, YES, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGFloat comps[8] = { 0.24f, 0.25f, 0.30f, 1.0f, 0.12f, 0.13f, 0.17f, 1.0f };
    CGGradientRef grad = CGGradientCreateWithColorComponents(cs, comps, NULL, 2);
    CGContextDrawLinearGradient(ctx, grad, CGPointMake(0.0f, 0.0f), CGPointMake(0.0f, sz.height), 0);
    CGGradientRelease(grad);
    CGColorSpaceRelease(cs);

    [[UIColor colorWithWhite:1.0f alpha:0.65f] setFill];
    // Simple modern double-eighth music note
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(25.0f, 59.0f, 16.0f, 12.0f)] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(51.0f, 54.0f, 16.0f, 12.0f)] fill];
    [[UIBezierPath bezierPathWithRect:CGRectMake(38.0f, 27.0f, 3.5f, 36.0f)] fill];
    [[UIBezierPath bezierPathWithRect:CGRectMake(64.0f, 22.0f, 3.5f, 36.0f)] fill];

    CGMutablePathRef beam = CGPathCreateMutable();
    CGPathMoveToPoint(beam, NULL, 38.0f, 27.0f);
    CGPathAddLineToPoint(beam, NULL, 67.5f, 21.5f);
    CGPathAddLineToPoint(beam, NULL, 67.5f, 29.0f);
    CGPathAddLineToPoint(beam, NULL, 38.0f, 34.5f);
    CGPathCloseSubpath(beam);
    CGContextAddPath(ctx, beam);
    CGContextFillPath(ctx);
    CGPathRelease(beam);

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// ============================================================================
// Interactive Modern iOS Pill Slider (Scrubber & Inline Volume)
// ============================================================================
@interface LM18PillSlider : UIControl
@property (nonatomic, assign) float value; // 0.0 .. 1.0
@property (nonatomic, assign) BOOL isDragging;
@property (nonatomic, strong) UIView *trackView;
@property (nonatomic, strong) UIView *fillView;
- (void)setValue:(float)value animated:(BOOL)animated;
@end

@implementation LM18PillSlider

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.exclusiveTouch = YES;
        self.clipsToBounds = NO;

        self.trackView = [[UIView alloc] initWithFrame:CGRectZero];
        self.trackView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.24f];
        self.trackView.clipsToBounds = YES;
        self.trackView.userInteractionEnabled = NO;
        [self addSubview:self.trackView];

        self.fillView = [[UIView alloc] initWithFrame:CGRectZero];
        self.fillView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.78f];
        self.fillView.userInteractionEnabled = NO;
        [self.trackView addSubview:self.fillView];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [self updateBarGeometry];
}

- (void)updateBarGeometry {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat barH = self.isDragging ? 8.5f : 5.5f;
    CGFloat barY = floorf((float)((h - barH) * 0.5f));
    self.trackView.frame = CGRectMake(0.0f, barY, w, barH);
    self.trackView.layer.cornerRadius = barH * 0.5f;

    CGFloat clamped = MAX(0.0f, MIN(1.0f, self.value));
    CGFloat fillW = w * clamped;
    self.fillView.frame = CGRectMake(0.0f, 0.0f, fillW, barH);
    self.fillView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:(self.isDragging ? 0.96f : 0.78f)];
}

- (void)setValue:(float)value {
    [self setValue:value animated:NO];
}

- (void)setValue:(float)value animated:(BOOL)animated {
    float clamped = MAX(0.0f, MIN(1.0f, value));
    _value = clamped;
    if (animated) {
        [UIView animateWithDuration:0.12 animations:^{
            [self updateBarGeometry];
        }];
    } else {
        [self updateBarGeometry];
    }
}

- (void)updateValueFromTouch:(UITouch *)touch {
    CGFloat w = MAX(1.0f, self.bounds.size.width);
    CGPoint pt = [touch locationInView:self];
    float nv = (float)(pt.x / w);
    _value = MAX(0.0f, MIN(1.0f, nv));
    [self updateBarGeometry];
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    LM18RestartLockScreenDimTimer();
    self.isDragging = YES;
    [UIView animateWithDuration:0.14 animations:^{
        [self updateBarGeometry];
    }];
    [self updateValueFromTouch:touch];
    return YES;
}

- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self updateValueFromTouch:touch];
    return YES;
}

- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    LM18RestartLockScreenDimTimer();
    if (touch) {
        [self updateValueFromTouch:touch];
    }
    self.isDragging = NO;
    [UIView animateWithDuration:0.18 animations:^{
        [self updateBarGeometry];
    }];
    [self sendActionsForControlEvents:UIControlEventTouchUpInside];
}

- (void)cancelTrackingWithEvent:(UIEvent *)event {
    self.isDragging = NO;
    [UIView animateWithDuration:0.18 animations:^{
        [self updateBarGeometry];
    }];
    [self sendActionsForControlEvents:UIControlEventTouchCancel];
}

@end

// ============================================================================
// 6-Bar Live Animated Audio Waveform (Top-Right of Card)
// ============================================================================
@interface LM18WaveformView : UIView
@property (nonatomic, strong) NSMutableArray *bars;
@property (nonatomic, strong) NSTimer *animTimer;
@property (nonatomic, assign) BOOL animating;
@property (nonatomic, assign) NSUInteger tick;
- (void)setAnimating:(BOOL)animating;
@end

@implementation LM18WaveformView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;
        self.bars = [NSMutableArray arrayWithCapacity:6];
        for (int i = 0; i < 6; i++) {
            UIView *bar = [[UIView alloc] initWithFrame:CGRectZero];
            bar.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.60f];
            bar.layer.cornerRadius = 1.0f;
            [self addSubview:bar];
            [self.bars addObject:bar];
        }
        [self applyStaticHeightsAnimated:NO];
    }
    return self;
}

- (void)dealloc {
    [self.animTimer invalidate];
    self.animTimer = nil;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (!self.animating) {
        [self applyStaticHeightsAnimated:NO];
    }
}

- (void)applyHeights:(const CGFloat *)fracs animated:(BOOL)animated {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat barW = 2.0f;
    CGFloat gap = 2.0f;
    CGFloat totalW = 6.0f * barW + 5.0f * gap;
    CGFloat startX = floorf((float)((w - totalW) * 0.5f));

    void (^apply)(void) = ^{
        for (NSUInteger i = 0; i < self.bars.count && i < 6; i++) {
            UIView *bar = [self.bars objectAtIndex:i];
            CGFloat bh = MAX(3.0f, floorf((float)(h * fracs[i])));
            CGFloat by = floorf((float)((h - bh) * 0.5f));
            bar.frame = CGRectMake(startX + (CGFloat)i * (barW + gap), by, barW, bh);
        }
    };
    if (animated) {
        [UIView animateWithDuration:0.18
                              delay:0.0
                            options:(UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionBeginFromCurrentState)
                         animations:apply
                         completion:nil];
    } else {
        apply();
    }
}

- (void)applyStaticHeightsAnimated:(BOOL)animated {
    static const CGFloat rest[6] = { 0.26f, 0.48f, 0.72f, 0.54f, 0.36f, 0.24f };
    [self applyHeights:rest animated:animated];
}

- (void)onTick {
    self.tick = self.tick + 1;
    static const CGFloat envelope[6] = { 0.55f, 0.85f, 1.00f, 0.92f, 0.78f, 0.50f };
    CGFloat h[6];
    for (int i = 0; i < 6; i++) {
        double phase = (double)self.tick * (0.95 + (double)i * 0.37) + (double)i * 1.4;
        CGFloat wave = 0.30f + 0.70f * (CGFloat)(0.5 + 0.5 * sin(phase));
        h[i] = MAX(0.22f, MIN(1.0f, wave * envelope[i]));
    }
    [self applyHeights:h animated:YES];
}

- (void)setAnimating:(BOOL)animating {
    if (_animating == animating) return;
    _animating = animating;
    if (animating) {
        [self.animTimer invalidate];
        self.animTimer = [NSTimer scheduledTimerWithTimeInterval:0.20
                                                          target:self
                                                        selector:@selector(onTick)
                                                        userInfo:nil
                                                         repeats:YES];
        [self onTick];
    } else {
        [self.animTimer invalidate];
        self.animTimer = nil;
        [self applyStaticHeightsAnimated:YES];
    }
}

@end

// ============================================================================
// Modern Frosted Glass Lock Screen Now Playing Card View
// ============================================================================
@class LM18NowPlayingCardView;

@protocol LM18NowPlayingCardDelegate <NSObject>
- (void)cardDidTapArtwork:(LM18NowPlayingCardView *)card;
- (void)cardDidTapPrev:(LM18NowPlayingCardView *)card;
- (void)cardDidTapPlayPause:(LM18NowPlayingCardView *)card;
- (void)cardDidTapNext:(LM18NowPlayingCardView *)card;
- (void)card:(LM18NowPlayingCardView *)card didSeekToFraction:(float)fraction;
- (void)card:(LM18NowPlayingCardView *)card didChangeVolume:(float)volume;
- (float)cardCurrentSystemVolume:(LM18NowPlayingCardView *)card;
@end

@interface LM18NowPlayingCardView : UIView
@property (nonatomic, weak) id<LM18NowPlayingCardDelegate> delegate;
@property (nonatomic, strong) UIView *glassView;
@property (nonatomic, strong) UIImageView *backdropImageView;
@property (nonatomic, strong) UIView *artTintView;
@property (nonatomic, strong) UIView *darkVeilView;
@property (nonatomic, strong) UIButton *artworkButton;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) LM18WaveformView *waveformView;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) LM18PillSlider *scrubber;
@property (nonatomic, strong) UIView *transportContainer;
@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIButton *airPlayButton;
@property (nonatomic, strong) UIView *volumeContainer;
@property (nonatomic, strong) UIImageView *volLowIcon;
@property (nonatomic, strong) UIImageView *volHighIcon;
@property (nonatomic, strong) LM18PillSlider *volumeSlider;
@property (nonatomic, strong) UIButton *volDoneButton;
@property (nonatomic, strong) MPVolumeView *hiddenRouteVolumeView;
@property (nonatomic, strong) NSTimer *volumeAutoHideTimer;
@property (nonatomic, assign) BOOL showingVolumeBar;
@property (nonatomic, assign) BOOL expandedMode;
@property (nonatomic, assign) double trackDuration;
@property (nonatomic, assign) BOOL isPlaying;
- (void)updateBackdropImage:(UIImage *)blurredWallpaper screenBounds:(CGRect)screenBounds;
- (void)updateTitle:(NSString *)title artist:(NSString *)artist artwork:(UIImage *)artwork;
- (void)updateIsPlaying:(BOOL)playing waveformAllowed:(BOOL)waveformAllowed;
- (void)updateElapsed:(double)elapsed duration:(double)duration;
- (void)setExpandedMode:(BOOL)expanded animated:(BOOL)animated;
- (void)hideVolumeBarAnimated:(BOOL)animated;
@end

@implementation LM18NowPlayingCardView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
        self.layer.shadowColor = [UIColor blackColor].CGColor;
        self.layer.shadowOpacity = 0.30f;
        self.layer.shadowRadius = 14.0f;
        self.layer.shadowOffset = CGSizeMake(0.0f, 6.0f);

        self.glassView = [[UIView alloc] initWithFrame:self.bounds];
        self.glassView.backgroundColor = [UIColor colorWithRed:0.10f green:0.10f blue:0.13f alpha:0.62f];
        self.glassView.clipsToBounds = YES;
        self.glassView.layer.cornerRadius = 22.0f;
        self.glassView.layer.borderWidth = 0.5f;
        self.glassView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.22f].CGColor;
        [self addSubview:self.glassView];

        // 1:1 aligned Lock Screen wallpaper blur backdrop
        self.backdropImageView = [[UIImageView alloc] initWithFrame:self.bounds];
        self.backdropImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.backdropImageView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.backdropImageView];

        // Subtle ambient artwork color bleed
        self.artTintView = [[UIView alloc] initWithFrame:self.bounds];
        self.artTintView.backgroundColor = [UIColor clearColor];
        self.artTintView.alpha = 0.16f;
        self.artTintView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.artTintView];

        // Dark frosted glass readability veil (matching iOS 17/18 Lock Screen card)
        self.darkVeilView = [[UIView alloc] initWithFrame:self.bounds];
        self.darkVeilView.backgroundColor = [UIColor colorWithRed:0.06f green:0.06f blue:0.08f alpha:0.48f];
        self.darkVeilView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.darkVeilView];

        // Top-left Album Artwork button
        self.artworkButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.artworkButton.clipsToBounds = YES;
        self.artworkButton.layer.cornerRadius = 9.0f;
        self.artworkButton.layer.borderWidth = 0.5f;
        self.artworkButton.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.18f].CGColor;
        self.artworkButton.imageView.contentMode = UIViewContentModeScaleAspectFill;
        [self.artworkButton setImage:LM18PlaceholderArtworkImage() forState:UIControlStateNormal];
        [self.artworkButton addTarget:self action:@selector(onButtonDown:) forControlEvents:UIControlEventTouchDown];
        [self.artworkButton addTarget:self action:@selector(onButtonUp:) forControlEvents:(UIControlEventTouchUpOutside | UIControlEventTouchCancel)];
        [self.artworkButton addTarget:self action:@selector(onArtworkTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.glassView addSubview:self.artworkButton];

        // Song Title & Artist
        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.5f];
        if (!self.titleLabel.font) self.titleLabel.font = [UIFont boldSystemFontOfSize:14.5f];
        self.titleLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        self.titleLabel.text = @"Not Playing";
        [self.glassView addSubview:self.titleLabel];

        self.artistLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.artistLabel.backgroundColor = [UIColor clearColor];
        self.artistLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.68f];
        self.artistLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:13.0f];
        if (!self.artistLabel.font) self.artistLabel.font = [UIFont systemFontOfSize:13.0f];
        self.artistLabel.lineBreakMode = NSLineBreakByTruncatingTail;
        self.artistLabel.text = @"";
        [self.glassView addSubview:self.artistLabel];

        // Top-right 6-bar waveform
        self.waveformView = [[LM18WaveformView alloc] initWithFrame:CGRectZero];
        [self.glassView addSubview:self.waveformView];

        // Scrubber Row (Elapsed - Pill Bar - Remaining)
        UIFont *timeFont = [UIFont fontWithName:@"HelveticaNeue-Medium" size:10.5f];
        if (!timeFont) timeFont = [UIFont boldSystemFontOfSize:10.5f];

        self.elapsedLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.elapsedLabel.backgroundColor = [UIColor clearColor];
        self.elapsedLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.62f];
        self.elapsedLabel.font = timeFont;
        self.elapsedLabel.textAlignment = NSTextAlignmentLeft;
        self.elapsedLabel.text = @"0:00";
        [self.glassView addSubview:self.elapsedLabel];

        self.remainingLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.remainingLabel.backgroundColor = [UIColor clearColor];
        self.remainingLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.62f];
        self.remainingLabel.font = timeFont;
        self.remainingLabel.textAlignment = NSTextAlignmentRight;
        self.remainingLabel.text = @"-0:00";
        [self.glassView addSubview:self.remainingLabel];

        self.scrubber = [[LM18PillSlider alloc] initWithFrame:CGRectZero];
        [self.scrubber addTarget:self action:@selector(onScrubberChanged:) forControlEvents:UIControlEventValueChanged];
        [self.scrubber addTarget:self action:@selector(onScrubberReleased:) forControlEvents:UIControlEventTouchUpInside];
        [self.glassView addSubview:self.scrubber];

        // Bottom Transport Controls Container
        self.transportContainer = [[UIView alloc] initWithFrame:CGRectZero];
        self.transportContainer.backgroundColor = [UIColor clearColor];
        [self.glassView addSubview:self.transportContainer];

        self.prevButton = [self makeControlButtonWithImage:LM18PrevIconImage() alpha:0.78f action:@selector(onPrevTapped:)];
        [self.transportContainer addSubview:self.prevButton];

        self.playPauseButton = [self makeControlButtonWithImage:LM18PlayIconImage() alpha:1.0f action:@selector(onPlayPauseTapped:)];
        [self.transportContainer addSubview:self.playPauseButton];

        self.nextButton = [self makeControlButtonWithImage:LM18NextIconImage() alpha:0.95f action:@selector(onNextTapped:)];
        [self.transportContainer addSubview:self.nextButton];

        self.airPlayButton = [self makeControlButtonWithImage:LM18AirPlayIconImage() alpha:0.72f action:@selector(onAirPlayTapped:)];
        [self.transportContainer addSubview:self.airPlayButton];

        // Hidden MPVolumeView solely for native AirPlay route picker if external route exists
        self.hiddenRouteVolumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-200.0f, -200.0f, 40.0f, 40.0f)];
        self.hiddenRouteVolumeView.showsVolumeSlider = NO;
        self.hiddenRouteVolumeView.showsRouteButton = YES;
        self.hiddenRouteVolumeView.alpha = 0.01f;
        [self.glassView addSubview:self.hiddenRouteVolumeView];

        // Inline Volume Bar (toggled when AirPlay icon tapped & no external AirPlay device)
        self.volumeContainer = [[UIView alloc] initWithFrame:CGRectZero];
        self.volumeContainer.backgroundColor = [UIColor clearColor];
        self.volumeContainer.alpha = 0.0f;
        self.volumeContainer.hidden = YES;
        [self.glassView addSubview:self.volumeContainer];

        self.volLowIcon = [[UIImageView alloc] initWithImage:LM18SpeakerIconImage(NO)];
        self.volLowIcon.contentMode = UIViewContentModeCenter;
        self.volLowIcon.alpha = 0.65f;
        [self.volumeContainer addSubview:self.volLowIcon];

        self.volHighIcon = [[UIImageView alloc] initWithImage:LM18SpeakerIconImage(YES)];
        self.volHighIcon.contentMode = UIViewContentModeCenter;
        self.volHighIcon.alpha = 0.85f;
        [self.volumeContainer addSubview:self.volHighIcon];

        self.volumeSlider = [[LM18PillSlider alloc] initWithFrame:CGRectZero];
        [self.volumeSlider addTarget:self action:@selector(onVolumeSliderChanged:) forControlEvents:UIControlEventValueChanged];
        [self.volumeSlider addTarget:self action:@selector(onVolumeSliderReleased:) forControlEvents:UIControlEventTouchUpInside];
        [self.volumeContainer addSubview:self.volumeSlider];

        self.volDoneButton = [self makeControlButtonWithImage:LM18AirPlayIconImage() alpha:1.0f action:@selector(onAirPlayTapped:)];
        [self.volumeContainer addSubview:self.volDoneButton];
    }
    return self;
}

- (void)dealloc {
    [self.volumeAutoHideTimer invalidate];
    self.volumeAutoHideTimer = nil;
}

- (UIButton *)makeControlButtonWithImage:(UIImage *)image alpha:(CGFloat)alpha action:(SEL)action {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.backgroundColor = [UIColor clearColor];
    btn.alpha = alpha;
    btn.showsTouchWhenHighlighted = NO;
    btn.adjustsImageWhenHighlighted = NO;
    [btn setImage:image forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(onButtonDown:) forControlEvents:UIControlEventTouchDown];
    [btn addTarget:self action:@selector(onButtonUp:) forControlEvents:(UIControlEventTouchUpOutside | UIControlEventTouchCancel)];
    [btn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return btn;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;

    self.glassView.frame = self.bounds;
    self.artTintView.frame = self.bounds;
    self.darkVeilView.frame = self.bounds;
    self.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.bounds cornerRadius:22.0f].CGPath;

    // Row 1: Artwork + Title/Artist + Waveform
    CGFloat waveW = 24.0f;
    self.waveformView.frame = CGRectMake(w - 14.0f - waveW, self.expandedMode ? 24.0f : 27.0f, waveW, 18.0f);

    if (CGAffineTransformIsIdentity(self.artworkButton.transform)) {
        self.artworkButton.frame = CGRectMake(14.0f, 14.0f, 46.0f, 46.0f);
    }

    if (self.expandedMode) {
        CGFloat sidePad = 44.0f;
        CGFloat textW = MAX(60.0f, w - sidePad * 2.0f);
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.artistLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.frame = CGRectMake(sidePad, 16.0f, textW, 20.0f);
        self.artistLabel.frame = CGRectMake(sidePad, 36.0f, textW, 18.0f);
    } else {
        CGFloat textX = 70.0f;
        CGFloat textW = MAX(40.0f, (w - 14.0f - waveW - 8.0f) - textX);
        self.titleLabel.textAlignment = NSTextAlignmentLeft;
        self.artistLabel.textAlignment = NSTextAlignmentLeft;
        self.titleLabel.frame = CGRectMake(textX, 17.0f, textW, 20.0f);
        self.artistLabel.frame = CGRectMake(textX, 37.0f, textW, 18.0f);
    }

    // Row 2: Scrubber
    CGFloat scrubY = 69.0f;
    self.elapsedLabel.frame = CGRectMake(14.0f, scrubY + 6.0f, 36.0f, 14.0f);
    self.remainingLabel.frame = CGRectMake(w - 14.0f - 40.0f, scrubY + 6.0f, 40.0f, 14.0f);
    self.scrubber.frame = CGRectMake(54.0f, scrubY, MAX(60.0f, w - 112.0f), 26.0f);

    // Row 3: Transport Controls & Volume Container
    CGFloat ctrlY = 98.0f;
    CGFloat ctrlH = MAX(38.0f, h - ctrlY - 6.0f);
    self.transportContainer.frame = CGRectMake(0.0f, ctrlY, w, ctrlH);
    self.volumeContainer.frame = CGRectMake(0.0f, ctrlY, w, ctrlH);

    CGFloat midX = w * 0.5f;
    self.prevButton.frame      = CGRectMake(midX - 64.0f - 24.0f, 0.0f, 48.0f, ctrlH);
    self.playPauseButton.frame = CGRectMake(midX - 24.0f,         0.0f, 48.0f, ctrlH);
    self.nextButton.frame      = CGRectMake(midX + 64.0f - 24.0f, 0.0f, 48.0f, ctrlH);
    self.airPlayButton.frame   = CGRectMake(w - 10.0f - 36.0f,    0.0f, 36.0f, ctrlH);

    // Inline Volume layout
    self.volLowIcon.frame    = CGRectMake(14.0f, (ctrlH - 18.0f) * 0.5f, 18.0f, 18.0f);
    self.volDoneButton.frame = CGRectMake(w - 10.0f - 36.0f, 0.0f, 36.0f, ctrlH);
    self.volHighIcon.frame   = CGRectMake(w - 10.0f - 36.0f - 24.0f, (ctrlH - 18.0f) * 0.5f, 18.0f, 18.0f);
    CGFloat volSliderX = 38.0f;
    CGFloat volSliderW = MAX(60.0f, (self.volHighIcon.frame.origin.x - 8.0f) - volSliderX);
    self.volumeSlider.frame = CGRectMake(volSliderX, (ctrlH - 26.0f) * 0.5f, volSliderW, 26.0f);
}

- (void)setExpandedMode:(BOOL)expanded animated:(BOOL)animated {
    self.expandedMode = expanded;
    self.artworkButton.userInteractionEnabled = !expanded;
    void (^apply)(void) = ^{
        self.artworkButton.alpha = expanded ? 0.0f : 1.0f;
        self.artworkButton.transform = expanded ? CGAffineTransformMakeScale(0.55f, 0.55f) : CGAffineTransformIdentity;
        [self setNeedsLayout];
        [self layoutIfNeeded];
    };
    if (!animated) {
        apply();
        return;
    }
    LM18SmoothAnimate(expanded ? 0.46 : 0.42, apply, nil);
}

- (void)updateBackdropImage:(UIImage *)blurredWallpaper screenBounds:(CGRect)screenBounds {
    self.backdropImageView.image = blurredWallpaper;
    self.backdropImageView.frame = CGRectMake(-self.frame.origin.x,
                                              -self.frame.origin.y,
                                              screenBounds.size.width,
                                              screenBounds.size.height);
}

- (void)updateTitle:(NSString *)title artist:(NSString *)artist artwork:(UIImage *)artwork {
    self.titleLabel.text = (title.length > 0) ? title : @"Not Playing";
    self.artistLabel.text = (artist.length > 0) ? artist : @"";
    UIImage *finalArt = artwork ? artwork : LM18PlaceholderArtworkImage();
    [self.artworkButton setImage:finalArt forState:UIControlStateNormal];
    if (artwork) {
        self.artTintView.backgroundColor = LM18AverageColorFromImage(artwork);
        self.artTintView.alpha = 0.18f;
    } else {
        self.artTintView.backgroundColor = [UIColor clearColor];
        self.artTintView.alpha = 0.0f;
    }
}

- (void)updateIsPlaying:(BOOL)playing waveformAllowed:(BOOL)waveformAllowed {
    self.isPlaying = playing;
    [self.playPauseButton setImage:(playing ? LM18PauseIconImage() : LM18PlayIconImage())
                          forState:UIControlStateNormal];
    [self.waveformView setAnimating:(playing && waveformAllowed)];
}

- (void)updateElapsed:(double)elapsed duration:(double)duration {
    if (!isfinite(duration) || duration < 0.0) duration = 0.0;
    if (!isfinite(elapsed) || elapsed < 0.0) elapsed = 0.0;
    if (duration > 0.0 && elapsed > duration) elapsed = duration;
    self.trackDuration = duration;

    if (!self.scrubber.isDragging) {
        float frac = (duration > 0.5) ? (float)(elapsed / duration) : 0.0f;
        [self.scrubber setValue:frac animated:NO];
        self.elapsedLabel.text = LM18FormatTime(elapsed, NO);
        double rem = (duration > 0.0) ? MAX(0.0, duration - elapsed) : 0.0;
        self.remainingLabel.text = LM18FormatTime(rem, YES);
    }
}

#pragma mark - Button & Slider Actions

- (void)onButtonDown:(UIButton *)btn {
    LM18RestartLockScreenDimTimer();
    [UIView animateWithDuration:0.08 animations:^{
        btn.transform = CGAffineTransformMakeScale(0.86f, 0.86f);
    }];
}

- (void)onButtonUp:(UIButton *)btn {
    LM18FluidAnimate(0.22, ^{
        btn.transform = CGAffineTransformIdentity;
    }, nil);
}

- (void)onArtworkTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (self.delegate) [self.delegate cardDidTapArtwork:self];
}

- (void)onPrevTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (self.delegate) [self.delegate cardDidTapPrev:self];
}

- (void)onPlayPauseTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (self.delegate) [self.delegate cardDidTapPlayPause:self];
}

- (void)onNextTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (self.delegate) [self.delegate cardDidTapNext:self];
}

- (void)onScrubberChanged:(LM18PillSlider *)slider {
    if (self.trackDuration > 0.5) {
        double target = (double)slider.value * self.trackDuration;
        self.elapsedLabel.text = LM18FormatTime(target, NO);
        self.remainingLabel.text = LM18FormatTime(MAX(0.0, self.trackDuration - target), YES);
    }
}

- (void)onScrubberReleased:(LM18PillSlider *)slider {
    if (self.delegate) {
        [self.delegate card:self didSeekToFraction:slider.value];
    }
}

- (BOOL)tryOpenNativeAirPlaySheet {
    for (UIView *sub in self.hiddenRouteVolumeView.subviews) {
        if ([sub isKindOfClass:[UIButton class]] && !sub.hidden && sub.alpha > 0.01f) {
            UIButton *routeBtn = (UIButton *)sub;
            [routeBtn sendActionsForControlEvents:UIControlEventTouchUpInside];
            return YES;
        }
    }
    return NO;
}

- (void)scheduleVolumeAutoHide {
    [self.volumeAutoHideTimer invalidate];
    self.volumeAutoHideTimer = [NSTimer scheduledTimerWithTimeInterval:3.5
                                                                target:self
                                                              selector:@selector(onVolumeAutoHideFired)
                                                              userInfo:nil
                                                               repeats:NO];
}

- (void)onVolumeAutoHideFired {
    if (!self.volumeSlider.isDragging) {
        [self hideVolumeBarAnimated:YES];
    } else {
        [self scheduleVolumeAutoHide];
    }
}

- (void)hideVolumeBarAnimated:(BOOL)animated {
    [self.volumeAutoHideTimer invalidate];
    self.volumeAutoHideTimer = nil;
    if (!self.showingVolumeBar) return;
    self.showingVolumeBar = NO;
    self.transportContainer.hidden = NO;
    if (!animated) {
        self.transportContainer.alpha = 1.0f;
        self.volumeContainer.alpha = 0.0f;
        self.volumeContainer.hidden = YES;
        return;
    }
    LM18FluidAnimate(0.24, ^{
        self.transportContainer.alpha = 1.0f;
        self.volumeContainer.alpha = 0.0f;
    }, ^(BOOL finished) {
        if (!self.showingVolumeBar) {
            self.volumeContainer.hidden = YES;
        }
    });
}

- (void)onAirPlayTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (!self.showingVolumeBar && [self tryOpenNativeAirPlaySheet]) {
        return;
    }
    if (self.showingVolumeBar) {
        [self hideVolumeBarAnimated:YES];
    } else {
        self.showingVolumeBar = YES;
        float curVol = self.delegate ? [self.delegate cardCurrentSystemVolume:self] : 0.5f;
        [self.volumeSlider setValue:curVol animated:NO];
        self.volumeContainer.hidden = NO;
        self.volumeContainer.alpha = 0.0f;
        LM18FluidAnimate(0.24, ^{
            self.transportContainer.alpha = 0.0f;
            self.volumeContainer.alpha = 1.0f;
        }, ^(BOOL finished) {
            if (self.showingVolumeBar) {
                self.transportContainer.hidden = YES;
            }
        });
        [self scheduleVolumeAutoHide];
    }
}

- (void)onVolumeSliderChanged:(LM18PillSlider *)slider {
    [self scheduleVolumeAutoHide];
    if (self.delegate) {
        [self.delegate card:self didChangeVolume:slider.value];
    }
}

- (void)onVolumeSliderReleased:(LM18PillSlider *)slider {
    [self scheduleVolumeAutoHide];
    if (self.delegate) {
        [self.delegate card:self didChangeVolume:slider.value];
    }
}

@end

// ============================================================================
// LockMusic18 Lock Screen Coordinator (Singleton in SpringBoard)
// ============================================================================
@interface LM18LockController : NSObject <LM18NowPlayingCardDelegate>
@property (nonatomic, weak) SBAwayView *awayView;
@property (nonatomic, strong) LM18NowPlayingCardView *cardView;
@property (nonatomic, strong) UIView *expandedOverlay;
@property (nonatomic, strong) UIImageView *expandedBackdropView;
@property (nonatomic, strong) UIView *expandedDimView;
@property (nonatomic, strong) UIView *expandedArtShadow;
@property (nonatomic, strong) UIImageView *expandedArtView;
@property (nonatomic, assign) BOOL isExpanded;
@property (nonatomic, assign) BOOL isScreenAwake;
@property (nonatomic, assign) CFAbsoluteTime unlockSuppressUntil;
@property (nonatomic, assign) BOOL cardVisible;
@property (nonatomic, assign) BOOL forceShowCard;
@property (nonatomic, assign) BOOL notificationsActive;
@property (nonatomic, assign) CGFloat currentCardTopY;
@property (nonatomic, assign) CGFloat currentLockBarTopY;
@property (nonatomic, assign) CGFloat detectedTopBarBottom;
@property (nonatomic, strong) NSTimer *progressTimer;
@property (nonatomic, strong) NSTimer *pendingHideTimer;
@property (nonatomic, assign) CFAbsoluteTime trackChangeGraceUntil;
@property (nonatomic, strong) UIImage *cachedWallpaperBlur;
@property (nonatomic, copy) NSString *lastTrackKey;
@property (nonatomic, copy) NSString *currentTrackTitle;
@property (nonatomic, strong) UIImage *cachedArtwork;
@property (nonatomic, strong) UIImage *cachedArtBlur;
@property (nonatomic, assign) BOOL observersRegistered;
+ (LM18LockController *)sharedController;
- (BOOL)isUnlockSuppressed;
- (void)attachToAwayView:(SBAwayView *)awayView;
- (void)layoutForAwayView:(SBAwayView *)awayView;
- (void)handleScreenWake;
- (void)handleScreenDim;
- (void)handleUnlockStarting;
- (void)handleUnlockCancelled;
- (void)handleUnlocked;
- (void)handleDoubleTapHomeOnLockScreen;
- (void)handleBulletinLayoutChanged;
- (void)handleNewNotificationOrAlert;
- (void)refreshNowPlayingAnimated:(BOOL)animated;
- (void)hideStockNowPlayingArtInAwayView:(SBAwayView *)awayView;
- (BOOL)isStockNowPlayingArtView:(UIView *)view;
- (BOOL)isStockChargingView:(UIView *)view;
- (BOOL)shouldSuppressAwayDateTitle:(NSString *)title;
- (CGRect)adjustedFrameForBulletinListView:(UIView *)bulletinView proposedFrame:(CGRect)frame;
- (void)adjustBulletinListInAwayView:(SBAwayView *)awayView;
@end

@implementation LM18LockController

+ (LM18LockController *)sharedController {
    static LM18LockController *shared = nil;
    if (!shared) {
        shared = [[LM18LockController alloc] init];
    }
    return shared;
}

- (id)init {
    self = [super init];
    if (self) {
        self.isScreenAwake = YES;
        self.currentCardTopY = 230.0f;
        self.currentLockBarTopY = 384.0f;
        self.detectedTopBarBottom = 116.0f;
        [self registerObserversIfNeeded];
    }
    return self;
}

- (void)registerObserversIfNeeded {
    if (self.observersRegistered) return;
    self.observersRegistered = YES;
    NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
    [nc addObserver:self selector:@selector(onMediaNotification:) name:@"SBMediaNowPlayingChangedNotification" object:nil];
    [nc addObserver:self selector:@selector(onMediaNotification:) name:@"SBMediaNowPlayingAppChangedNotification" object:nil];
    [nc addObserver:self selector:@selector(onMediaNotification:) name:@"SBMediaNowPlayingPlaybackStateChangedNotification" object:nil];
    [nc addObserver:self selector:@selector(onMediaNotification:) name:MPMusicPlayerControllerNowPlayingItemDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onMediaNotification:) name:MPMusicPlayerControllerPlaybackStateDidChangeNotification object:nil];

    @try {
        MPMusicPlayerController *ipod = [MPMusicPlayerController iPodMusicPlayer];
        [ipod beginGeneratingPlaybackNotifications];
    } @catch (NSException *e) {
    }
}

- (void)onMediaNotification:(NSNotification *)note {
    [self refreshNowPlayingAnimated:YES];
}

- (BOOL)isStockNowPlayingArtView:(UIView *)view {
    if (!view) return NO;
    NSString *clsName = NSStringFromClass([view class]);
    if (!clsName || [clsName hasPrefix:@"LM18"]) return NO;
    if ([clsName rangeOfString:@"NowPlayingArt" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([clsName rangeOfString:@"AlbumArt" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    return NO;
}

- (BOOL)isStockChargingView:(UIView *)view {
    if (!view) return NO;
    NSString *clsName = NSStringFromClass([view class]);
    if (!clsName || [clsName hasPrefix:@"LM18"]) return NO;
    if ([clsName rangeOfString:@"ChargingView" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([clsName rangeOfString:@"BatteryCharging" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    return NO;
}

- (UIView *)stockNowPlayingArtViewInAwayView:(SBAwayView *)awayView {
    if (!awayView) return nil;
    NSArray *keys = [NSArray arrayWithObjects:@"_nowPlayingArtView", @"_albumArtView", @"_artView", nil];
    for (NSString *k in keys) {
        @try {
            id v = [awayView valueForKey:k];
            if ([v isKindOfClass:[UIView class]]) {
                return (UIView *)v;
            }
        } @catch (NSException *e) {
        }
    }
    for (UIView *sub in awayView.subviews) {
        if ([self isStockNowPlayingArtView:sub]) return sub;
    }
    return nil;
}

- (UIView *)lockBarInAwayView:(SBAwayView *)awayView {
    if (!awayView) return nil;
    if ([awayView respondsToSelector:@selector(lockBar)]) {
        UIView *lb = [awayView lockBar];
        if (lb) return lb;
    }
    @try {
        id v = [awayView valueForKey:@"_lockBar"];
        if ([v isKindOfClass:[UIView class]]) {
            return (UIView *)v;
        }
    } @catch (NSException *e) {
    }
    return nil;
}

- (void)hideStockArtRecursivelyInView:(UIView *)root depth:(int)depth {
    if (!root || depth > 2) return;
    for (UIView *sub in root.subviews) {
        if (sub == self.cardView || sub == self.expandedOverlay) continue;
        if ([self isStockNowPlayingArtView:sub] || [self isStockChargingView:sub]) {
            sub.hidden = YES;
            sub.alpha = 0.0f;
        } else if (depth < 2) {
            [self hideStockArtRecursivelyInView:sub depth:(depth + 1)];
        }
    }
}

- (void)hideStockNowPlayingArtInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    UIView *artView = [self stockNowPlayingArtViewInAwayView:awayView];
    if (artView) {
        artView.hidden = YES;
        artView.alpha = 0.0f;
    }
    @try {
        id ch = [awayView valueForKey:@"_chargingView"];
        if ([ch isKindOfClass:[UIView class]]) {
            UIView *cv = (UIView *)ch;
            cv.hidden = YES;
            cv.alpha = 0.0f;
        }
    } @catch (NSException *e) {
    }
    [self hideStockArtRecursivelyInView:awayView depth:0];
}

- (CGFloat)topBarBottomInAwayView:(SBAwayView *)awayView {
    if (awayView) {
        UIView *dv = nil;
        @try {
            id v = [awayView valueForKey:@"_dateView"];
            if ([v isKindOfClass:[UIView class]]) dv = (UIView *)v;
        } @catch (NSException *e) {
        }
        if (dv && !dv.hidden && dv.frame.size.height >= 40.0f) {
            CGFloat b = dv.frame.origin.y + dv.frame.size.height;
            if (b >= 70.0f && b <= 170.0f) {
                self.detectedTopBarBottom = b;
                return b;
            }
        }
    }
    return (self.detectedTopBarBottom >= 70.0f && self.detectedTopBarBottom <= 170.0f) ? self.detectedTopBarBottom : 116.0f;
}

- (UITableView *)findTableViewInView:(UIView *)root depth:(int)depth {
    if (!root || depth > 3) return nil;
    if ([root isKindOfClass:[UITableView class]]) return (UITableView *)root;
    for (UIView *sub in root.subviews) {
        UITableView *tv = [self findTableViewInView:sub depth:(depth + 1)];
        if (tv) return tv;
    }
    return nil;
}

- (UIView *)bulletinListViewInAwayView:(SBAwayView *)awayView {
    if (!awayView) return nil;
    for (UIView *sub in awayView.subviews) {
        NSString *clsName = NSStringFromClass([sub class]);
        if (clsName && [clsName rangeOfString:@"BulletinList" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return sub;
        }
    }
    return nil;
}

- (BOOL)hasVisibleNotificationsInAwayView:(SBAwayView *)awayView {
    UIView *bv = [self bulletinListViewInAwayView:awayView];
    if (!bv || bv.hidden || bv.alpha <= 0.05f || bv.superview == nil) return NO;
    UITableView *tv = [self findTableViewInView:bv depth:0];
    if (tv) {
        NSInteger totalRows = 0;
        NSInteger sections = [tv numberOfSections];
        for (NSInteger s = 0; s < sections; s++) {
            totalRows += [tv numberOfRowsInSection:s];
        }
        return (totalRows > 0);
    }
    return (bv.bounds.size.height > 10.0f);
}

- (BOOL)isUnlockSuppressed {
    return (CFAbsoluteTimeGetCurrent() < self.unlockSuppressUntil);
}

- (CGRect)adjustedFrameForBulletinListView:(UIView *)bulletinView proposedFrame:(CGRect)frame {
    // Capture SpringBoard's native top origin (just below clock/weather bar) before shifting down
    if (frame.origin.y >= 70.0f && frame.origin.y <= 170.0f) {
        self.detectedTopBarBottom = frame.origin.y;
    }
    if (!self.cardVisible || [self isUnlockSuppressed]) return frame;

    CGFloat topY = [self topBarBottomInAwayView:self.awayView];
    CGFloat cardH = 144.0f;
    CGFloat cardBottom = floorf((float)(topY + 6.0f + cardH));
    CGFloat desiredY = cardBottom + 6.0f;

    CGFloat lockBottom = (self.currentLockBarTopY > desiredY + 44.0f) ? self.currentLockBarTopY : (frame.origin.y + frame.size.height);
    if (lockBottom > desiredY + 44.0f) {
        frame.origin.y = desiredY;
        frame.size.height = lockBottom - desiredY;
    }
    return frame;
}

- (void)adjustBulletinListInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    UIView *bv = [self bulletinListViewInAwayView:awayView];
    if (!bv) return;
    if (self.cardVisible && ![self isUnlockSuppressed] && [self hasVisibleNotificationsInAwayView:awayView]) {
        CGRect f = bv.frame;
        CGRect adj = [self adjustedFrameForBulletinListView:bv proposedFrame:f];
        if (fabsf((float)(adj.origin.y - f.origin.y)) > 0.5f || fabsf((float)(adj.size.height - f.size.height)) > 0.5f) {
            bv.frame = adj;
        }
        bv.clipsToBounds = YES;
    }
}

- (void)handleBulletinLayoutChanged {
    if (!self.awayView || [self isUnlockSuppressed]) return;
    [self layoutForAwayView:self.awayView];
    __weak LM18LockController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        LM18LockController *ss = weakSelf;
        if (ss && ss.awayView && ![ss isUnlockSuppressed]) {
            [ss layoutForAwayView:ss.awayView];
        }
    });
}

- (void)handleNewNotificationOrAlert {
    if (self.isExpanded) {
        [self setExpanded:NO animated:YES];
    }
    [self handleBulletinLayoutChanged];
}

- (BOOL)shouldSuppressAwayDateTitle:(NSString *)title {
    if (title.length == 0) return NO;
    if (self.currentTrackTitle.length > 0 && [title isEqualToString:self.currentTrackTitle]) {
        return YES;
    }
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(nowPlayingTitle)]) {
        NSString *npTitle = [mc nowPlayingTitle];
        if (npTitle.length > 0 && [title isEqualToString:npTitle]) {
            return YES;
        }
    }
    return NO;
}

- (void)ensureViewsInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    if (self.awayView != awayView) {
        [self.cardView removeFromSuperview];
        [self.expandedOverlay removeFromSuperview];
        self.awayView = awayView;
        self.isExpanded = NO;
    }

    if (!self.expandedOverlay) {
        CGRect sb = awayView.bounds;
        if (sb.size.width < 100.0f) sb = [UIScreen mainScreen].bounds;

        self.expandedOverlay = [[UIView alloc] initWithFrame:sb];
        self.expandedOverlay.backgroundColor = [UIColor clearColor];
        self.expandedOverlay.alpha = 0.0f;
        self.expandedOverlay.hidden = YES;

        self.expandedBackdropView = [[UIImageView alloc] initWithFrame:sb];
        self.expandedBackdropView.contentMode = UIViewContentModeScaleAspectFill;
        self.expandedBackdropView.userInteractionEnabled = NO;
        [self.expandedOverlay addSubview:self.expandedBackdropView];

        self.expandedDimView = [[UIView alloc] initWithFrame:sb];
        self.expandedDimView.backgroundColor = [UIColor colorWithWhite:0.0f alpha:0.32f];
        self.expandedDimView.userInteractionEnabled = NO;
        [self.expandedOverlay addSubview:self.expandedDimView];

        self.expandedArtShadow = [[UIView alloc] initWithFrame:CGRectZero];
        self.expandedArtShadow.backgroundColor = [UIColor clearColor];
        self.expandedArtShadow.layer.shadowColor = [UIColor blackColor].CGColor;
        self.expandedArtShadow.layer.shadowOpacity = 0.45f;
        self.expandedArtShadow.layer.shadowRadius = 18.0f;
        self.expandedArtShadow.layer.shadowOffset = CGSizeMake(0.0f, 10.0f);
        [self.expandedOverlay addSubview:self.expandedArtShadow];

        self.expandedArtView = [[UIImageView alloc] initWithFrame:CGRectZero];
        self.expandedArtView.contentMode = UIViewContentModeScaleAspectFill;
        self.expandedArtView.clipsToBounds = YES;
        self.expandedArtView.layer.cornerRadius = 16.0f;
        self.expandedArtView.layer.borderWidth = 0.5f;
        self.expandedArtView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.20f].CGColor;
        [self.expandedArtShadow addSubview:self.expandedArtView];

        UITapGestureRecognizer *collapseTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onExpandedOverlayTapped)];
        [self.expandedOverlay addGestureRecognizer:collapseTap];
    }

    if (!self.cardView) {
        self.cardView = [[LM18NowPlayingCardView alloc] initWithFrame:CGRectMake(10.0f, 230.0f, 300.0f, 144.0f)];
        self.cardView.delegate = self;
        self.cardView.alpha = 0.0f;
        self.cardView.hidden = YES;
    }

    UIView *lockBar = [self lockBarInAwayView:awayView];
    if (self.expandedOverlay.superview != awayView) {
        if (lockBar && lockBar.superview == awayView) {
            [awayView insertSubview:self.expandedOverlay belowSubview:lockBar];
        } else {
            [awayView addSubview:self.expandedOverlay];
        }
    }
    if (self.cardView.superview != awayView) {
        if (lockBar && lockBar.superview == awayView) {
            [awayView insertSubview:self.cardView belowSubview:lockBar];
        } else {
            [awayView addSubview:self.cardView];
        }
    }
}

- (void)attachToAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    self.unlockSuppressUntil = 0.0;
    [self ensureViewsInAwayView:awayView];
    self.cardView.transform = CGAffineTransformIdentity;
    [self hideStockNowPlayingArtInAwayView:awayView];
    [self layoutForAwayView:awayView];
    [self captureWallpaperBackdropIfNeeded:YES];
    [self refreshNowPlayingAnimated:NO];
}

- (void)layoutForAwayView:(SBAwayView *)awayView {
    if (!awayView || !self.cardView) return;
    CGRect bounds = awayView.bounds;
    if (bounds.size.width < 100.0f || bounds.size.height < 100.0f) {
        bounds = [UIScreen mainScreen].bounds;
    }
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;

    UIView *lockBar = [self lockBarInAwayView:awayView];
    CGFloat lockBarTop = h - 96.0f;
    if (lockBar && lockBar.frame.origin.y >= 240.0f && lockBar.frame.origin.y <= h - 40.0f) {
        lockBarTop = lockBar.frame.origin.y;
    }
    self.currentLockBarTopY = lockBarTop;

    BOOL hasNotifs = [self hasVisibleNotificationsInAwayView:awayView];
    BOOL notifStateChanged = (hasNotifs != self.notificationsActive);
    self.notificationsActive = hasNotifs;

    CGFloat cardH = 144.0f;
    CGFloat cardW = w - 20.0f;
    CGFloat cardX = 10.0f;
    CGFloat cardY = floorf((float)(lockBarTop - 10.0f - cardH));
    if (hasNotifs && !self.isExpanded) {
        CGFloat topY = [self topBarBottomInAwayView:awayView];
        cardY = floorf((float)(topY + 6.0f));
    }
    self.currentCardTopY = cardY;

    // Only set frame when not transformed
    CGRect targetCardFrame = CGRectMake(cardX, cardY, cardW, cardH);
    UIImage *cardBg = (self.isExpanded && self.cachedArtBlur) ? self.cachedArtBlur : self.cachedWallpaperBlur;
    if (CGAffineTransformIsIdentity(self.cardView.transform)) {
        if (notifStateChanged && self.cardVisible && !self.cardView.hidden) {
            LM18FluidAnimate(0.30, ^{
                self.cardView.frame = targetCardFrame;
                if (cardBg) {
                    [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
                }
            }, nil);
        } else {
            self.cardView.frame = targetCardFrame;
            if (cardBg) {
                [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
            }
        }
    } else if (cardBg) {
        [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
    }

    if (self.expandedOverlay) {
        self.expandedOverlay.frame = bounds;
        self.expandedBackdropView.frame = bounds;
        self.expandedDimView.frame = bounds;

        CGFloat lowCardY = floorf((float)(lockBarTop - 10.0f - cardH));
        CGFloat availH = MAX(140.0f, lowCardY - 28.0f);
        CGFloat artSide = floorf((float)MIN(w - 64.0f, availH - 16.0f));
        artSide = MAX(130.0f, MIN(220.0f, artSide));
        CGFloat artX = floorf((float)((w - artSide) * 0.5f));
        CGFloat artY = floorf((float)(24.0f + (availH - artSide) * 0.5f));
        if (CGAffineTransformIsIdentity(self.expandedArtShadow.transform)) {
            self.expandedArtShadow.frame = CGRectMake(artX, artY, artSide, artSide);
            self.expandedArtView.frame = self.expandedArtShadow.bounds;
            self.expandedArtShadow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.expandedArtShadow.bounds cornerRadius:16.0f].CGPath;
        }
    }

    // Ensure card stays directly above expandedOverlay and below lockBar
    if (lockBar && lockBar.superview == awayView) {
        if (self.expandedOverlay.superview == awayView) {
            [awayView insertSubview:self.expandedOverlay belowSubview:lockBar];
        }
        if (self.cardView.superview == awayView) {
            [awayView insertSubview:self.cardView belowSubview:lockBar];
        }
    }
    [self adjustBulletinListInAwayView:awayView];
}

- (void)captureWallpaperBackdropIfNeeded:(BOOL)force {
    if (!self.awayView) return;
    if (!force && self.cachedWallpaperBlur) return;

    [self hideStockNowPlayingArtInAwayView:self.awayView];
    UIView *stockArt = [self stockNowPlayingArtViewInAwayView:self.awayView];
    UIImage *blur = LM18BlurredLockWallpaper(self.awayView, self.cardView, self.expandedOverlay, stockArt);
    if (blur) {
        self.cachedWallpaperBlur = blur;
        CGRect sb = self.awayView.bounds;
        if (sb.size.width < 100.0f) sb = [UIScreen mainScreen].bounds;
        [self.cardView updateBackdropImage:blur screenBounds:sb];
    }
}

#pragma mark - Now Playing Extraction (SBMediaController + MPMusicPlayerController)

- (SBMediaController *)mediaController {
    Class mcCls = NSClassFromString(@"SBMediaController");
    if (mcCls && [mcCls respondsToSelector:@selector(sharedInstance)]) {
        return [mcCls sharedInstance];
    }
    return nil;
}

- (NSDictionary *)nowPlayingInfoFromMediaController:(SBMediaController *)mc {
    if (!mc) return nil;
    if ([mc respondsToSelector:@selector(_nowPlayingInfo)]) {
        NSDictionary *d = [mc _nowPlayingInfo];
        if ([d isKindOfClass:[NSDictionary class]]) return d;
    }
    @try {
        id d = [mc valueForKey:@"_nowPlayingInfo"];
        if ([d isKindOfClass:[NSDictionary class]]) return (NSDictionary *)d;
    } @catch (NSException *e) {
    }
    return nil;
}

- (BOOL)isUsingIPodMusicPlayer:(SBMediaController *)mc {
    NSString *appID = nil;
    if (mc && [mc respondsToSelector:@selector(nowPlayingApplication)]) {
        SBApplication *app = [mc nowPlayingApplication];
        if (app && [app respondsToSelector:@selector(displayIdentifier)]) {
            appID = [app displayIdentifier];
        }
    }
    if (appID.length > 0) {
        return [appID isEqualToString:@"com.apple.mobileipod"];
    }
    MPMusicPlayerController *ipod = [MPMusicPlayerController iPodMusicPlayer];
    return (ipod && ipod.nowPlayingItem != nil);
}

- (void)refreshNowPlayingAnimated:(BOOL)animated {
    if (!self.awayView || !self.cardView || [self isUnlockSuppressed]) return;

    SBMediaController *mc = [self mediaController];
    NSDictionary *info = [self nowPlayingInfoFromMediaController:mc];
    BOOL useIPod = [self isUsingIPodMusicPlayer:mc];
    MPMusicPlayerController *ipod = useIPod ? [MPMusicPlayerController iPodMusicPlayer] : nil;
    MPMediaItem *ipodItem = ipod ? ipod.nowPlayingItem : nil;

    BOOL isPlaying = NO;
    if (mc && [mc respondsToSelector:@selector(isPlaying)]) {
        isPlaying = [mc isPlaying];
    } else if (ipod) {
        isPlaying = (ipod.playbackState == MPMusicPlaybackStatePlaying);
    }

    BOOL hasTrack = NO;
    if (mc && [mc respondsToSelector:@selector(hasTrack)]) {
        hasTrack = [mc hasTrack];
    }
    if (!hasTrack && ipodItem != nil) {
        hasTrack = YES;
    }

    NSString *title = nil;
    NSString *artist = nil;
    double duration = 0.0;
    double elapsed = 0.0;

    if (ipodItem) {
        id t = [ipodItem valueForProperty:MPMediaItemPropertyTitle];
        if ([t isKindOfClass:[NSString class]]) title = (NSString *)t;
        id a = [ipodItem valueForProperty:MPMediaItemPropertyArtist];
        if ([a isKindOfClass:[NSString class]]) artist = (NSString *)a;
        id d = [ipodItem valueForProperty:MPMediaItemPropertyPlaybackDuration];
        if ([d isKindOfClass:[NSNumber class]]) duration = [(NSNumber *)d doubleValue];
        NSTimeInterval cur = ipod.currentPlaybackTime;
        if (isfinite(cur) && cur >= 0.0) elapsed = cur;
    }

    if (title.length == 0 && info) {
        id t = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoTitle"];
        if ([t isKindOfClass:[NSString class]]) title = (NSString *)t;
    }
    if (title.length == 0 && mc && [mc respondsToSelector:@selector(nowPlayingTitle)]) {
        title = [mc nowPlayingTitle];
    }

    if (artist.length == 0 && info) {
        id a = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoArtist"];
        if ([a isKindOfClass:[NSString class]]) artist = (NSString *)a;
    }
    if (artist.length == 0 && mc && [mc respondsToSelector:@selector(nowPlayingArtist)]) {
        artist = [mc nowPlayingArtist];
    }

    if (duration <= 0.0 && info) {
        id d = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoDuration"];
        if ([d isKindOfClass:[NSNumber class]]) duration = [(NSNumber *)d doubleValue];
    }

    if (!ipodItem && info) {
        id e = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoElapsedTime"];
        if ([e isKindOfClass:[NSNumber class]]) elapsed = [(NSNumber *)e doubleValue];
        if (isPlaying) {
            id ts = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoTimestamp"];
            id rateObj = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoPlaybackRate"];
            double rate = ([rateObj isKindOfClass:[NSNumber class]]) ? [(NSNumber *)rateObj doubleValue] : 1.0;
            if (rate <= 0.0) rate = 1.0;
            if ([ts isKindOfClass:[NSDate class]]) {
                NSTimeInterval delta = [[NSDate date] timeIntervalSinceDate:(NSDate *)ts];
                if (delta > 0.0 && delta < 86400.0) {
                    elapsed += delta * rate;
                }
            }
        }
    }

    if (title.length > 0) hasTrack = YES;
    self.currentTrackTitle = title;
    if (hasTrack) self.forceShowCard = NO;

    BOOL shouldShow = (hasTrack || isPlaying || self.forceShowCard);

    if (shouldShow) {
        [self.pendingHideTimer invalidate];
        self.pendingHideTimer = nil;
        [self hideStockNowPlayingArtInAwayView:self.awayView];
        [self captureWallpaperBackdropIfNeeded:NO];

        // Cache artwork by track key so 0.5s progress ticks cost 0ms!
        NSData *mrArtData = nil;
        if (info) {
            id ad = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoArtworkData"];
            if ([ad isKindOfClass:[NSData class]]) mrArtData = (NSData *)ad;
        }
        NSString *trackKey = [NSString stringWithFormat:@"%@|%@|%lu",
                              title ? title : @"",
                              artist ? artist : @"",
                              (unsigned long)(mrArtData ? mrArtData.length : 0)];

        if (![trackKey isEqualToString:self.lastTrackKey]) {
            self.lastTrackKey = trackKey;
            UIImage *artImg = nil;
            if (ipodItem) {
                MPMediaItemArtwork *art = [ipodItem valueForProperty:MPMediaItemPropertyArtwork];
                if (art) {
                    artImg = [art imageWithSize:CGSizeMake(220.0f, 220.0f)];
                }
            }
            if (!artImg && mrArtData && mrArtData.length > 0) {
                artImg = [UIImage imageWithData:mrArtData];
            }
            self.cachedArtwork = artImg;
            self.cachedArtBlur = artImg ? LM18BlurredImageFromImage(artImg, [UIScreen mainScreen].bounds.size) : nil;
            [self.cardView updateTitle:title artist:artist artwork:artImg];

            UIImage *newBigArt = artImg ? artImg : LM18PlaceholderArtworkImage();
            UIImage *newBigBg = self.cachedArtBlur ? self.cachedArtBlur : self.cachedWallpaperBlur;
            if (self.isExpanded && self.expandedArtView) {
                [UIView transitionWithView:self.expandedArtView
                                  duration:0.28
                                   options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction)
                                animations:^{
                    self.expandedArtView.image = newBigArt;
                } completion:nil];
                if (self.expandedBackdropView) {
                    [UIView transitionWithView:self.expandedBackdropView
                                      duration:0.32
                                       options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction)
                                    animations:^{
                        self.expandedBackdropView.image = newBigBg;
                    } completion:nil];
                }
            } else {
                if (self.expandedArtView) self.expandedArtView.image = newBigArt;
                if (self.expandedBackdropView) self.expandedBackdropView.image = newBigBg;
            }
            if (self.isExpanded && self.cachedArtBlur && self.awayView) {
                CGRect sb = self.awayView.bounds;
                if (sb.size.width < 100.0f) sb = [UIScreen mainScreen].bounds;
                [self.cardView updateBackdropImage:self.cachedArtBlur screenBounds:sb];
            }
        }

        [self.cardView updateIsPlaying:isPlaying waveformAllowed:self.isScreenAwake];
        [self.cardView updateElapsed:elapsed duration:duration];
        [self setCardVisible:YES animated:animated];
        [self updateProgressTimerRunning:(isPlaying && self.isScreenAwake)];
    } else {
        // When skipping tracks (or auto-advancing), iOS 6 briefly clears nowPlayingInfo!
        // Debounce hiding & collapsing Expanded Mode so track switches stay smoothly expanded.
        NSTimeInterval now = CFAbsoluteTimeGetCurrent();
        if (self.cardVisible || self.isExpanded) {
            NSTimeInterval delay = (now < self.trackChangeGraceUntil) ? 1.25 : 0.85;
            if (!self.pendingHideTimer) {
                self.pendingHideTimer = [NSTimer scheduledTimerWithTimeInterval:delay
                                                                         target:self
                                                                       selector:@selector(onPendingHideTimerFired)
                                                                       userInfo:nil
                                                                        repeats:NO];
            }
            return;
        }
        [self performActualHideAnimated:animated];
    }
}

- (void)onPendingHideTimerFired {
    [self.pendingHideTimer invalidate];
    self.pendingHideTimer = nil;
    if ([self isUnlockSuppressed]) return;

    SBMediaController *mc = [self mediaController];
    BOOL isPlaying = (mc && [mc respondsToSelector:@selector(isPlaying)]) ? [mc isPlaying] : NO;
    BOOL hasTrack = (mc && [mc respondsToSelector:@selector(hasTrack)]) ? [mc hasTrack] : NO;
    MPMusicPlayerController *ipod = [MPMusicPlayerController iPodMusicPlayer];
    if (!hasTrack && ipod && ipod.nowPlayingItem != nil) hasTrack = YES;

    if (hasTrack || isPlaying || self.forceShowCard) {
        [self refreshNowPlayingAnimated:NO];
    } else {
        [self performActualHideAnimated:YES];
    }
}

- (void)performActualHideAnimated:(BOOL)animated {
    if (self.isExpanded) {
        [self setExpanded:NO animated:animated];
    }
    [self.cardView updateIsPlaying:NO waveformAllowed:NO];
    [self setCardVisible:NO animated:animated];
    [self updateProgressTimerRunning:NO];
}

- (void)setCardVisible:(BOOL)visible animated:(BOOL)animated {
    if (self.cardVisible == visible && self.cardView.hidden == !visible) return;
    self.cardVisible = visible;
    if (self.awayView) {
        [self.awayView setNeedsLayout];
    }
    if (visible) {
        [self layoutForAwayView:self.awayView];
        self.cardView.hidden = NO;
        if (!animated) {
            self.cardView.alpha = 1.0f;
            self.cardView.transform = CGAffineTransformIdentity;
            return;
        }
        self.cardView.alpha = 0.0f;
        self.cardView.transform = CGAffineTransformMakeScale(0.95f, 0.95f);
        LM18FluidAnimate(0.28, ^{
            self.cardView.alpha = 1.0f;
            self.cardView.transform = CGAffineTransformIdentity;
        }, nil);
    } else {
        [self.cardView hideVolumeBarAnimated:NO];
        if (!animated) {
            self.cardView.alpha = 0.0f;
            self.cardView.hidden = YES;
            return;
        }
        LM18FluidAnimate(0.22, ^{
            self.cardView.alpha = 0.0f;
            self.cardView.transform = CGAffineTransformMakeScale(0.95f, 0.95f);
        }, ^(BOOL finished) {
            if (!self.cardVisible) {
                self.cardView.hidden = YES;
                self.cardView.transform = CGAffineTransformIdentity;
            }
        });
    }
}

- (void)updateProgressTimerRunning:(BOOL)running {
    if (running) {
        if (!self.progressTimer) {
            self.progressTimer = [NSTimer scheduledTimerWithTimeInterval:0.5
                                                                  target:self
                                                                selector:@selector(onProgressTick)
                                                                userInfo:nil
                                                                 repeats:YES];
        }
    } else {
        [self.progressTimer invalidate];
        self.progressTimer = nil;
    }
}

- (void)onProgressTick {
    if (!self.isScreenAwake || !self.cardVisible) {
        [self updateProgressTimerRunning:NO];
        return;
    }
    [self refreshNowPlayingAnimated:NO];
}

#pragma mark - Expand / Collapse Album Art Mode

- (void)setExpanded:(BOOL)expanded animated:(BOOL)animated {
    if (!self.expandedOverlay || !self.cardView) return;
    if (self.isExpanded == expanded) return;
    self.isExpanded = expanded;
    LM18RestartLockScreenDimTimer();

    CGRect sb = (self.awayView && self.awayView.bounds.size.width >= 100.0f) ? self.awayView.bounds : [UIScreen mainScreen].bounds;
    if (expanded) {
        [self layoutForAwayView:self.awayView];
        self.expandedArtView.image = self.cachedArtwork ? self.cachedArtwork : LM18PlaceholderArtworkImage();
        self.expandedBackdropView.image = self.cachedArtBlur ? self.cachedArtBlur : self.cachedWallpaperBlur;
        [self.cardView updateBackdropImage:(self.cachedArtBlur ? self.cachedArtBlur : self.cachedWallpaperBlur) screenBounds:sb];
        [self.cardView setExpandedMode:YES animated:animated];
        self.expandedOverlay.hidden = NO;
        if (!animated) {
            self.expandedOverlay.alpha = 1.0f;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
            return;
        }
        self.expandedOverlay.alpha = 0.0f;
        self.expandedArtShadow.transform = CGAffineTransformConcat(
            CGAffineTransformMakeScale(0.76f, 0.76f),
            CGAffineTransformMakeTranslation(0.0f, 28.0f));
        LM18SmoothAnimate(0.48, ^{
            self.expandedOverlay.alpha = 1.0f;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
        }, nil);
    } else {
        [self.cardView setExpandedMode:NO animated:animated];
        if (self.cachedWallpaperBlur) {
            [self.cardView updateBackdropImage:self.cachedWallpaperBlur screenBounds:sb];
        }
        if (!animated) {
            self.expandedOverlay.alpha = 0.0f;
            self.expandedOverlay.hidden = YES;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
            return;
        }
        LM18SmoothAnimate(0.44, ^{
            self.expandedOverlay.alpha = 0.0f;
            self.expandedArtShadow.transform = CGAffineTransformConcat(
                CGAffineTransformMakeScale(0.78f, 0.78f),
                CGAffineTransformMakeTranslation(0.0f, 26.0f));
        }, ^(BOOL finished) {
            if (!self.isExpanded) {
                self.expandedOverlay.hidden = YES;
                self.expandedArtShadow.transform = CGAffineTransformIdentity;
            }
        });
    }
}

- (void)onExpandedOverlayTapped {
    [self setExpanded:NO animated:YES];
}

#pragma mark - Lock Screen Lifecycle

- (void)handleScreenWake {
    self.unlockSuppressUntil = 0.0;
    self.isScreenAwake = YES;
    self.cachedWallpaperBlur = nil;
    if (self.awayView) {
        [self attachToAwayView:self.awayView];
    }
}

- (void)handleScreenDim {
    self.isScreenAwake = NO;
    [self updateProgressTimerRunning:NO];
    [self.cardView.waveformView setAnimating:NO];
    [self.cardView hideVolumeBarAnimated:NO];
}

- (void)handleUnlockStarting {
    self.unlockSuppressUntil = CFAbsoluteTimeGetCurrent() + 0.75;
    self.isScreenAwake = NO;
    self.forceShowCard = NO;
    [self.pendingHideTimer invalidate];
    self.pendingHideTimer = nil;
    [self updateProgressTimerRunning:NO];
    [self.cardView.waveformView setAnimating:NO];
    [self.cardView hideVolumeBarAnimated:NO];

    // Disappear IMMEDIATELY on unlock so the card never lingers over the unlocking animation
    [self.cardView.layer removeAllAnimations];
    self.cardView.alpha = 0.0f;
    self.cardView.hidden = YES;
    self.cardVisible = NO;
    self.cardView.transform = CGAffineTransformIdentity;
    [self.cardView setExpandedMode:NO animated:NO];
    if (self.expandedOverlay) {
        [self.expandedOverlay.layer removeAllAnimations];
        self.expandedOverlay.alpha = 0.0f;
        self.expandedOverlay.hidden = YES;
        self.isExpanded = NO;
    }
}

- (void)handleUnlockCancelled {
    self.unlockSuppressUntil = 0.0;
    self.isScreenAwake = YES;
    self.cardView.transform = CGAffineTransformIdentity;
    [self refreshNowPlayingAnimated:YES];
}

- (void)handleUnlocked {
    self.unlockSuppressUntil = CFAbsoluteTimeGetCurrent() + 0.75;
    self.isScreenAwake = NO;
    self.forceShowCard = NO;
    [self.pendingHideTimer invalidate];
    self.pendingHideTimer = nil;
    [self updateProgressTimerRunning:NO];
    [self.cardView.waveformView setAnimating:NO];
    self.cardView.alpha = 0.0f;
    self.cardView.hidden = YES;
    self.cardVisible = NO;
    self.cardView.transform = CGAffineTransformIdentity;
    [self.cardView setExpandedMode:NO animated:NO];
    if (self.expandedOverlay) {
        self.expandedOverlay.alpha = 0.0f;
        self.expandedOverlay.hidden = YES;
        self.isExpanded = NO;
    }
}

- (void)handleDoubleTapHomeOnLockScreen {
    if (!self.awayView || !self.cardView) return;
    if (self.cardVisible) {
        // Gentle tactile pulse confirming card is already active
        [UIView animateWithDuration:0.10 animations:^{
            self.cardView.transform = CGAffineTransformMakeScale(1.025f, 1.025f);
        } completion:^(BOOL finished) {
            LM18FluidAnimate(0.24, ^{
                self.cardView.transform = CGAffineTransformIdentity;
            }, nil);
        }];
    } else {
        self.forceShowCard = YES;
        [self refreshNowPlayingAnimated:YES];
    }
}

#pragma mark - LM18NowPlayingCardDelegate

- (void)cardDidTapArtwork:(LM18NowPlayingCardView *)card {
    [self setExpanded:!self.isExpanded animated:YES];
}

- (void)cardDidTapPrev:(LM18NowPlayingCardView *)card {
    self.trackChangeGraceUntil = CFAbsoluteTimeGetCurrent() + 1.5;
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(changeTrack:)]) {
        [mc changeTrack:-1];
    } else {
        [[MPMusicPlayerController iPodMusicPlayer] skipToPreviousItem];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.16 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self refreshNowPlayingAnimated:NO];
    });
}

- (void)cardDidTapPlayPause:(LM18NowPlayingCardView *)card {
    self.trackChangeGraceUntil = CFAbsoluteTimeGetCurrent() + 1.0;
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(togglePlayPause)]) {
        [mc togglePlayPause];
    } else {
        MPMusicPlayerController *ipod = [MPMusicPlayerController iPodMusicPlayer];
        if (ipod.playbackState == MPMusicPlaybackStatePlaying) {
            [ipod pause];
        } else {
            [ipod play];
        }
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.12 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self refreshNowPlayingAnimated:NO];
    });
}

- (void)cardDidTapNext:(LM18NowPlayingCardView *)card {
    self.trackChangeGraceUntil = CFAbsoluteTimeGetCurrent() + 1.5;
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(changeTrack:)]) {
        [mc changeTrack:1];
    } else {
        [[MPMusicPlayerController iPodMusicPlayer] skipToNextItem];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.16 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self refreshNowPlayingAnimated:NO];
    });
}

- (void)card:(LM18NowPlayingCardView *)card didSeekToFraction:(float)fraction {
    double dur = card.trackDuration;
    if (dur <= 0.5) return;
    double target = MAX(0.0, MIN(dur - 0.25, (double)fraction * dur));

    SBMediaController *mc = [self mediaController];
    if ([self isUsingIPodMusicPlayer:mc]) {
        MPMusicPlayerController *ipod = [MPMusicPlayerController iPodMusicPlayer];
        if (ipod) {
            ipod.currentPlaybackTime = target;
        }
    } else {
        LM18TryMediaRemoteSetElapsedTime(target);
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self refreshNowPlayingAnimated:NO];
    });
}

- (float)cardCurrentSystemVolume:(LM18NowPlayingCardView *)card {
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(volume)]) {
        return [mc volume];
    }
    return [MPMusicPlayerController iPodMusicPlayer].volume;
}

- (void)card:(LM18NowPlayingCardView *)card didChangeVolume:(float)volume {
    float v = MAX(0.0f, MIN(1.0f, volume));
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(setVolume:)]) {
        [mc setVolume:v];
    } else {
        [MPMusicPlayerController iPodMusicPlayer].volume = v;
    }
}

@end

// ============================================================================
// SpringBoard Hooks
// ============================================================================
%hook SBNowPlayingArtView

- (void)setAlbumArtImage:(UIImage *)image maxSize:(CGSize)maxSize {
    self.hidden = YES;
    self.alpha = 0.0f;
}

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

- (void)layoutSubviews {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

%end

%hook SBAwayDateView

- (void)setTitle:(NSString *)title {
    if ([[LM18LockController sharedController] shouldSuppressAwayDateTitle:title]) {
        %orig(nil);
        return;
    }
    %orig;
}

%end

%hook TPBottomLockBar

- (void)unlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

%end

%hook SBAwayLockBar

- (void)unlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

%end

%hook SBAwayChargingView

- (void)addChargingView {
    self.hidden = YES;
    self.alpha = 0.0f;
}

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

- (void)layoutSubviews {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

%end

%hook SBBatteryChargingView

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

- (void)layoutSubviews {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
}

%end

%hook SBAwayBulletinListView

- (void)setFrame:(CGRect)frame {
    CGRect adj = [[LM18LockController sharedController] adjustedFrameForBulletinListView:self proposedFrame:frame];
    %orig(adj);
    if (adj.origin.y > frame.origin.y + 0.5f || adj.size.height < frame.size.height - 0.5f) {
        self.clipsToBounds = YES;
    }
}

- (void)layoutSubviews {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.cardVisible && ![ctrl isUnlockSuppressed]) {
        self.clipsToBounds = YES;
        CGFloat maxH = self.bounds.size.height;
        for (UIView *sub in self.subviews) {
            CGRect sf = sub.frame;
            if (sf.origin.y + sf.size.height > maxH && maxH > sf.origin.y + 32.0f) {
                sf.size.height = maxH - sf.origin.y;
                sub.frame = sf;
            }
            for (UIView *sub2 in sub.subviews) {
                if ([sub2 isKindOfClass:[UITableView class]] || [sub2 isKindOfClass:[UIScrollView class]]) {
                    CGRect sf2 = sub2.frame;
                    CGFloat maxH2 = sub.bounds.size.height;
                    if (sf2.origin.y + sf2.size.height > maxH2 && maxH2 > sf2.origin.y + 32.0f) {
                        sf2.size.height = maxH2 - sf2.origin.y;
                        sub2.frame = sf2;
                    }
                }
            }
        }
    }
}

- (void)didMoveToSuperview {
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

- (void)setHidden:(BOOL)hidden {
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

%end

%hook SBAwayBulletinListController

- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed {
    %orig;
    [[LM18LockController sharedController] handleNewNotificationOrAlert];
}

- (void)observer:(id)observer removeBulletin:(id)bulletin {
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

- (void)observer:(id)observer modifyBulletin:(id)bulletin {
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

%end

%hook SBAlertItemsController

- (void)activateAlertItem:(id)item {
    [[LM18LockController sharedController] handleNewNotificationOrAlert];
    %orig;
}

%end

%hook SBAwayView

- (void)lockBarUnlocked:(id)lockBar {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (BOOL)shouldShowChargingView {
    return NO;
}

- (void)showChargingView {
    [[LM18LockController sharedController] hideStockNowPlayingArtInAwayView:self];
}

- (void)setShowingChargingView:(BOOL)showing {
    %orig(NO);
    [[LM18LockController sharedController] hideStockNowPlayingArtInAwayView:self];
}

- (void)updateChargingView {
    [[LM18LockController sharedController] hideStockNowPlayingArtInAwayView:self];
}

- (void)addSubview:(UIView *)view {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if ([ctrl isStockNowPlayingArtView:view] || [ctrl isStockChargingView:view]) {
        view.hidden = YES;
        view.alpha = 0.0f;
    } else if (view) {
        NSString *clsName = NSStringFromClass([view class]);
        if (clsName && [clsName rangeOfString:@"BulletinList" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [ctrl handleBulletinLayoutChanged];
        }
    }
}

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        [[LM18LockController sharedController] attachToAwayView:self];
    }
}

- (void)layoutSubviews {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.awayView == nil && self.window && ![ctrl isUnlockSuppressed]) {
        [ctrl attachToAwayView:self];
    }
    if (ctrl.awayView == self) {
        [ctrl hideStockNowPlayingArtInAwayView:self];
        if (![ctrl isUnlockSuppressed]) {
            [ctrl layoutForAwayView:self];
        }
    }
}

- (void)showNowPlayingArt:(BOOL)show {
    %orig(NO);
    [[LM18LockController sharedController] hideStockNowPlayingArtInAwayView:self];
}

- (void)updateNowPlayingArt {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    [ctrl hideStockNowPlayingArtInAwayView:self];
    [ctrl refreshNowPlayingAnimated:NO];
}

- (void)setShowingMediaControls:(BOOL)showing {
    if (showing) {
        %orig(NO);
        [[LM18LockController sharedController] handleDoubleTapHomeOnLockScreen];
        return;
    }
    %orig(showing);
}

%end

%hook SBAwayController

- (void)enableLockScreenBundleWithName:(NSString *)name activationContext:(id)ctx {
    if (name && [name rangeOfString:@"NowPlayingArt" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return;
    }
    %orig;
}

- (void)activatePluginWithName:(NSString *)name {
    if (name && [name rangeOfString:@"NowPlayingArt" options:NSCaseInsensitiveSearch].location != NSNotFound) {
        return;
    }
    %orig;
}

- (void)lock {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
        if (av) {
            [[LM18LockController sharedController] attachToAwayView:av];
        }
        [[LM18LockController sharedController] handleScreenWake];
    });
}

- (void)frontLocked:(BOOL)locked animate:(BOOL)animate automatically:(BOOL)automatically {
    %orig;
    if (locked) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
            if (av) {
                [[LM18LockController sharedController] attachToAwayView:av];
            }
            [[LM18LockController sharedController] handleScreenWake];
        });
    }
}

- (void)undimScreen {
    %orig;
    SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
    if (av) {
        [[LM18LockController sharedController] attachToAwayView:av];
    }
    [[LM18LockController sharedController] handleScreenWake];
}

- (void)dimScreen:(BOOL)dim {
    %orig;
    if (dim) {
        [[LM18LockController sharedController] handleScreenDim];
    } else {
        [[LM18LockController sharedController] handleScreenWake];
    }
}

- (void)unlockWithSound:(BOOL)sound {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)unlockWithSound:(BOOL)sound alertDisplay:(id)alert {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockType:(int)type {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockSource:(int)source {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (void)_finishedUnlockAttemptWithStatus:(BOOL)status {
    %orig;
    if (status) {
        [[LM18LockController sharedController] handleUnlocked];
    } else {
        [[LM18LockController sharedController] handleUnlockCancelled];
    }
}

%end

%hook SBMediaController

- (void)_nowPlayingInfoChanged {
    %orig;
    [[LM18LockController sharedController] refreshNowPlayingAnimated:YES];
}

- (void)_nowPlayingAppIsPlayingDidChange {
    %orig;
    [[LM18LockController sharedController] refreshNowPlayingAnimated:YES];
}

%end
