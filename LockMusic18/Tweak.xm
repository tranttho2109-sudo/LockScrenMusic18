// LockMusic18 v2.0.1 - High-Performance Full iOS 18 Lock Screen for iOS 6
// Target: iOS 6.0+ (armv7 / iPhone 4S & 5) | SpringBoard only | ARC | Zero Obj-C literals
// Fixes in v2.0.1:
// - Completely hides stock iOS 6 SBAwayDateView dark box & duplicate clock
// - 60fps SGX543 optimization (zero layer shadowRadius on text, lazy wallpaper blur only when music plays,
//   single lockContentContainer GPU transform, removed global UIScrollView hook)
// - Silent iPhone X-18 curtain slide-up unlock animation (no old iOS 6 click sound!)
// - Working Camera button via native launchApplicationWithIdentifier:@"com.apple.camera"
// - Authentic iOS 18 layout matching reference (floating borderless Battery widget + well-spaced Weather circles)

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <CoreText/CoreText.h>
#import <Accelerate/Accelerate.h>
#import <MediaPlayer/MediaPlayer.h>
#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <objc/runtime.h>
#import <dlfcn.h>
#import <math.h>

// ============================================================================
// Private SpringBoard, Weather.framework & MediaRemote Declarations
// ============================================================================
@interface SBApplication : NSObject
- (NSString *)displayIdentifier;
@end

@interface SBApplicationController : NSObject
+ (id)sharedInstance;
- (SBApplication *)applicationWithDisplayIdentifier:(NSString *)bundleID;
@end

@interface SBUIController : NSObject
+ (id)sharedInstance;
- (UIView *)wallpaperView;
- (UIView *)contentView;
- (void)activateApplicationAnimated:(id)app;
- (int)curvedBatteryCapacityAsPercentage;
- (int)batteryCapacityAsPercentage;
- (BOOL)isBatteryCharging;
- (BOOL)isOnAC;
@end

@interface SpringBoard : UIApplication
- (BOOL)launchApplicationWithIdentifier:(NSString *)identifier suspended:(BOOL)suspended;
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
- (BOOL)shouldShowChargingView;
- (void)showChargingView;
- (void)updateChargingView;
- (void)setShowingChargingView:(BOOL)showing;
- (void)lockBarUnlocked:(id)lockBar;
- (id)bulletinView;
- (id)bulletinController;
- (void)showBulletinView;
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
- (int)viewStyle;
- (void)setViewStyle:(int)style;
- (void)setViewStyle:(int)style withFloatingAlert:(BOOL)floating;
@end

@interface SBAwayListItemCell : UITableViewCell
@end

@interface SBAwayBulletinCell : SBAwayListItemCell
@end

@interface SBAwayBulletinFloatingCell : SBAwayBulletinCell
@end

@interface UIStatusBarBackgroundView : UIView
@end

@interface UIStatusBarItemView : UIView
- (id)contentsImageForStyle:(int)style;
- (CGFloat)updateContentsAndWidth;
- (CGFloat)extraLeftPadding;
- (CGFloat)extraRightPadding;
- (BOOL)updateForNewData:(id)data actions:(int)actions;
@end

@interface UIStatusBarBatteryItemView : UIStatusBarItemView
- (BOOL)_needsAccessoryImage;
@end

@interface SBAwayBulletinListController : NSObject
- (SBAwayBulletinListView *)view;
- (int)viewStyle;
- (void)setViewStyle:(int)style;
- (void)_setViewStyle:(int)style;
- (void)_killFloatingAlert;
- (void)clearFloatingAlert;
- (id)unlockActionContext;
- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed;
- (void)observer:(id)observer removeBulletin:(id)bulletin;
- (void)observer:(id)observer modifyBulletin:(id)bulletin;
- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath;
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath;
@end

@interface LM18BulletinItemStub : NSObject
- (id)activeBulletin;
- (NSArray *)bulletins;
- (id)actionContext;
@end

@interface LM18BulletinStub : NSObject
- (NSString *)sectionID;
- (NSString *)section;
- (NSString *)bulletinID;
- (NSString *)recordID;
- (NSString *)publisherBulletinID;
- (NSString *)title;
- (NSString *)message;
@end

@interface SBBulletinListController : NSObject
- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed;
- (void)observer:(id)observer removeBulletin:(id)bulletin;
- (void)observer:(id)observer modifyBulletin:(id)bulletin;
@end

@interface LM18BBObserverStub : NSObject
- (void)clearBulletins:(NSSet *)bulletins inSection:(NSString *)sectionID;
@end

@interface SBBulletinSoundController : NSObject
- (BOOL)_shouldHonorPlaySoundRequestForBulletin:(id)bulletin;
- (BOOL)playSoundForBulletin:(id)bulletin;
@end

@interface SBAlertItemsController : NSObject
- (void)activateAlertItem:(id)item;
@end

@interface SBBacklightController : NSObject
+ (id)sharedInstance;
+ (id)sharedInstanceIfExists;
- (BOOL)screenIsOn;
- (float)backlightFactor;
- (void)turnOnScreenFullyWithBacklightSource:(int)source;
- (void)_animateBacklightToFactor:(float)factor duration:(double)duration source:(int)source silently:(BOOL)silently completion:(id)completion;
@end

@interface SBAwayController : NSObject
+ (id)sharedAwayController;
+ (id)sharedAwayControllerIfExists;
- (SBAwayView *)awayView;
- (BOOL)isLocked;
- (BOOL)isDimmed;
- (id)unlockActionContext;
- (void)lock;
- (void)frontLocked:(BOOL)locked animate:(BOOL)animate automatically:(BOOL)automatically;
- (void)undimScreen;
- (void)undimScreenWithDuration:(float)duration;
- (void)dimScreen:(BOOL)dim;
- (void)restartDimTimer:(float)duration;
- (void)unlockWithSound:(BOOL)sound;
- (void)unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock;
- (void)unlockWithSound:(BOOL)sound alertDisplay:(id)alert;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockType:(int)type;
- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockSource:(int)source;
- (void)attemptUnlock;
- (void)setUnlockActionContext:(id)ctx;
- (void)_finishedUnlockAttemptWithStatus:(BOOL)status;
- (void)enableLockScreenBundleWithName:(NSString *)name activationContext:(id)ctx;
- (void)activatePluginWithName:(NSString *)name;
- (void)activateCamera;
- (void)_activateCamera;
- (BOOL)isDeviceLockedOrBlocked;
- (BOOL)isPasswordProtected;
@end

// Dynamic Weather.framework interfaces
@interface LM18WeatherDayForecast : NSObject
- (NSString *)high;
- (NSString *)low;
@end

@interface LM18WeatherCity : NSObject
- (NSString *)name;
- (NSString *)temperature;
- (int)conditionCode;
- (NSArray *)dayForecasts;
- (void)setAutoUpdate:(BOOL)autoUpdate;
- (void)update;
@end

@interface LM18WeatherPreferences : NSObject
+ (id)sharedPreferences;
- (LM18WeatherCity *)localWeatherCity;
- (NSArray *)loadSavedCities;
- (LM18WeatherCity *)loadSavedCityAtIndex:(int)index;
@end

static BOOL gLM18SuppressUnlockSound = NO;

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
    if (fn) fn(seconds);
}

// ============================================================================
// Fluid Animation Curves & Helpers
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

static void LM18GentleUnlockAnimate(NSTimeInterval duration,
                                    void (^animations)(void),
                                    void (^completion)(BOOL finished)) {
    [CATransaction begin];
    [CATransaction setAnimationTimingFunction:
        [CAMediaTimingFunction functionWithControlPoints:0.25f :0.46f :0.45f :0.96f]];
    [UIView animateWithDuration:duration
                          delay:0.0
                        options:(UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:animations
                     completion:completion];
    [CATransaction commit];
}

static BOOL LM18IsVietnamese(void) {
    static int cached = -1;
    if (cached == -1) {
        NSArray *langs = [NSLocale preferredLanguages];
        NSString *first = (langs.count > 0) ? [langs objectAtIndex:0] : @"en";
        cached = [first hasPrefix:@"vi"] ? 1 : 0;
    }
    return (cached == 1);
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
// Weather.framework + com.apple.weather.plist Live Reader (WeatherX compatible)
// ============================================================================
static LM18WeatherCity *gLM18TrackedCity = nil;
static CFAbsoluteTime gLM18LastWeatherUpdateReq = 0.0;

static NSInteger LM18NormalizeCelsius(NSInteger raw) {
    if (raw > 55) {
        return (NSInteger)lround(((double)raw - 32.0) * 5.0 / 9.0);
    }
    return raw;
}

static BOOL LM18ExtractFromCityDict(NSDictionary *dict, NSString **outTemp, NSString **outHigh, NSString **outLow, int *outCondCode) {
    if (![dict isKindOfClass:[NSDictionary class]]) return NO;
    id rawTempObj = [dict objectForKey:@"Temperature"];
    if (!rawTempObj) rawTempObj = [dict objectForKey:@"temperature"];
    if (!rawTempObj) rawTempObj = [dict objectForKey:@"temp"];

    NSString *rawTemp = nil;
    if ([rawTempObj isKindOfClass:[NSString class]]) {
        rawTemp = (NSString *)rawTempObj;
    } else if ([rawTempObj isKindOfClass:[NSNumber class]]) {
        rawTemp = [(NSNumber *)rawTempObj stringValue];
    }
    if (rawTemp.length == 0) return NO;

    NSInteger tInt = [rawTemp integerValue];
    if (tInt == 0 && ![rawTemp hasPrefix:@"0"]) return NO;
    tInt = LM18NormalizeCelsius(tInt);
    if (outTemp) *outTemp = [NSString stringWithFormat:@"%ld\u00b0", (long)tInt];

    int code = 26;
    id codeObj = [dict objectForKey:@"ConditionCode"];
    if (!codeObj) codeObj = [dict objectForKey:@"conditionCode"];
    if (!codeObj) codeObj = [dict objectForKey:@"BigIcon"];
    if (!codeObj) codeObj = [dict objectForKey:@"Icon"];
    if ([codeObj respondsToSelector:@selector(intValue)]) {
        code = [codeObj intValue];
    }
    if (outCondCode) *outCondCode = code;

    NSString *hiStr = nil;
    NSString *loStr = nil;
    id daysObj = [dict objectForKey:@"DayForecasts"];
    if (!daysObj) daysObj = [dict objectForKey:@"dayForecasts"];
    if ([daysObj isKindOfClass:[NSArray class]] && [(NSArray *)daysObj count] > 0) {
        id first = [(NSArray *)daysObj objectAtIndex:0];
        if ([first isKindOfClass:[NSDictionary class]]) {
            NSDictionary *fd = (NSDictionary *)first;
            id hObj = [fd objectForKey:@"High"];
            if (!hObj) hObj = [fd objectForKey:@"high"];
            id lObj = [fd objectForKey:@"Low"];
            if (!lObj) lObj = [fd objectForKey:@"low"];
            if (hObj && [hObj respondsToSelector:@selector(integerValue)]) {
                hiStr = [NSString stringWithFormat:@"%ld\u00b0", (long)LM18NormalizeCelsius([hObj integerValue])];
            }
            if (lObj && [lObj respondsToSelector:@selector(integerValue)]) {
                loStr = [NSString stringWithFormat:@"%ld\u00b0", (long)LM18NormalizeCelsius([lObj integerValue])];
            }
        }
    }
    if (outHigh) *outHigh = hiStr;
    if (outLow) *outLow = loStr;
    return YES;
}

static BOOL LM18ExtractFromCityObj(LM18WeatherCity *city, NSString **outTemp, NSString **outHigh, NSString **outLow, int *outCondCode) {
    if (!city) return NO;
    NSString *rawTemp = nil;
    @try {
        if ([city respondsToSelector:@selector(temperature)]) {
            id t = [city temperature];
            if ([t isKindOfClass:[NSString class]]) rawTemp = (NSString *)t;
            else if ([t isKindOfClass:[NSNumber class]]) rawTemp = [(NSNumber *)t stringValue];
        }
        if (rawTemp.length == 0) {
            id t = [city valueForKey:@"_temperature"];
            if ([t isKindOfClass:[NSString class]]) rawTemp = (NSString *)t;
            else if ([t isKindOfClass:[NSNumber class]]) rawTemp = [(NSNumber *)t stringValue];
        }
    } @catch (NSException *e) {
    }
    if (rawTemp.length == 0) return NO;

    NSInteger tempInt = [rawTemp integerValue];
    if (tempInt == 0 && ![rawTemp hasPrefix:@"0"]) return NO;
    tempInt = LM18NormalizeCelsius(tempInt);
    if (outTemp) *outTemp = [NSString stringWithFormat:@"%ld\u00b0", (long)tempInt];

    int code = 26;
    @try {
        if ([city respondsToSelector:@selector(conditionCode)]) {
            code = [city conditionCode];
        }
    } @catch (NSException *e) {
    }
    if (outCondCode) *outCondCode = code;

    NSString *hiStr = nil;
    NSString *loStr = nil;
    @try {
        if ([city respondsToSelector:@selector(dayForecasts)]) {
            NSArray *days = [city dayForecasts];
            if (days && days.count > 0) {
                LM18WeatherDayForecast *today = [days objectAtIndex:0];
                if ([today respondsToSelector:@selector(high)]) {
                    NSString *h = [today high];
                    if (h.length > 0) hiStr = [NSString stringWithFormat:@"%ld\u00b0", (long)LM18NormalizeCelsius([h integerValue])];
                }
                if ([today respondsToSelector:@selector(low)]) {
                    NSString *l = [today low];
                    if (l.length > 0) loStr = [NSString stringWithFormat:@"%ld\u00b0", (long)LM18NormalizeCelsius([l integerValue])];
                }
            }
        }
    } @catch (NSException *e) {
    }
    if (outHigh) *outHigh = hiStr;
    if (outLow) *outLow = loStr;
    return YES;
}

static BOOL LM18ReadWeatherData(NSString **outTemp, NSString **outHigh, NSString **outLow, int *outCondCode) {
    static BOOL triedDlopen = NO;
    if (!triedDlopen) {
        triedDlopen = YES;
        dlopen("/System/Library/PrivateFrameworks/Weather.framework/Weather", RTLD_LAZY);
    }

    // 1. Ensure tracked Weather.framework City exists & refresh periodically (triggers WeatherX!)
    Class prefsCls = NSClassFromString(@"WeatherPreferences");
    if (prefsCls && [prefsCls respondsToSelector:@selector(sharedPreferences)]) {
        @try {
            LM18WeatherPreferences *prefs = [prefsCls sharedPreferences];
            if (prefs && !gLM18TrackedCity) {
                LM18WeatherCity *c = nil;
                if ([prefs respondsToSelector:@selector(localWeatherCity)]) {
                    c = [prefs localWeatherCity];
                }
                if (!c && [prefs respondsToSelector:@selector(loadSavedCities)]) {
                    NSArray *cities = [prefs loadSavedCities];
                    if (cities && cities.count > 0) c = [cities objectAtIndex:0];
                }
                if (!c && [prefs respondsToSelector:@selector(loadSavedCityAtIndex:)]) {
                    c = [prefs loadSavedCityAtIndex:0];
                }
                gLM18TrackedCity = c;
            }
            CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
            if (gLM18TrackedCity && (now - gLM18LastWeatherUpdateReq > 900.0)) {
                gLM18LastWeatherUpdateReq = now;
                if ([gLM18TrackedCity respondsToSelector:@selector(setAutoUpdate:)]) {
                    [gLM18TrackedCity setAutoUpdate:YES];
                }
                if ([gLM18TrackedCity respondsToSelector:@selector(update)]) {
                    [gLM18TrackedCity update];
                }
            }
            if (gLM18TrackedCity && LM18ExtractFromCityObj(gLM18TrackedCity, outTemp, outHigh, outLow, outCondCode)) {
                return YES;
            }
            if (prefs && [prefs respondsToSelector:@selector(loadSavedCities)]) {
                NSArray *cities = [prefs loadSavedCities];
                for (id c in cities) {
                    if (LM18ExtractFromCityObj((LM18WeatherCity *)c, outTemp, outHigh, outLow, outCondCode)) {
                        gLM18TrackedCity = (LM18WeatherCity *)c;
                        return YES;
                    }
                }
            }
        } @catch (NSException *e) {
        }
    }

    // 2. Fallback: direct disk read from com.apple.weather.plist (instant right after Respring!)
    @try {
        NSDictionary *plist = [NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/Library/Preferences/com.apple.weather.plist"];
        if (plist) {
            id localW = [plist objectForKey:@"LocalWeather"];
            if ([localW isKindOfClass:[NSDictionary class]]) {
                if (LM18ExtractFromCityDict((NSDictionary *)localW, outTemp, outHigh, outLow, outCondCode)) {
                    return YES;
                }
            }
            id cities = [plist objectForKey:@"Cities"];
            if ([cities isKindOfClass:[NSArray class]]) {
                for (id item in (NSArray *)cities) {
                    if ([item isKindOfClass:[NSDictionary class]]) {
                        if (LM18ExtractFromCityDict((NSDictionary *)item, outTemp, outHigh, outLow, outCondCode)) {
                            return YES;
                        }
                    }
                }
            }
        }
    } @catch (NSException *e) {
    }

    return NO;
}

// ============================================================================
// Ultra-Fast 2-Pass Opaque vImage Frosted Blur (2.5ms on iPhone 4S)
// ============================================================================
static UIImage *LM18BlurBuffer(void *inBuf, void *outBuf, size_t width, size_t height, size_t bytesPerRow, uint32_t kernel) {
    vImage_Buffer src = { inBuf, height, width, bytesPerRow };
    vImage_Buffer dst = { outBuf, height, width, bytesPerRow };

    vImage_Error err = vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    if (err == kvImageNoError) {
        err = vImageBoxConvolve_ARGB8888(&dst, &src, NULL, 0, 0, kernel, kernel, NULL, kvImageEdgeExtend);
    }

    UIImage *result = nil;
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    if (cs) {
        CGContextRef outCtx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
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
    size_t width = 56;
    size_t height = (size_t)MAX(56.0f, floorf((float)(56.0f * aspect)));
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
    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);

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

    UIImage *res = LM18BlurBuffer(inBuf, outBuf, width, height, bytesPerRow, 13);
    free(inBuf);
    free(outBuf);
    return res;
}

static UIImage *LM18BlurredLockWallpaper(SBAwayView *awayView, UIView *hideContainer, UIView *hideExpanded, UIView *hideBulletin) {
    UIView *sourceView = awayView ? (awayView.window ? awayView.window : awayView) : nil;
    if (!sourceView) return nil;
    CGSize srcSize = sourceView.bounds.size;
    if (srcSize.width < 100.0f || srcSize.height < 100.0f) return nil;

    BOOL prevC = hideContainer ? hideContainer.hidden : YES;
    BOOL prevE = hideExpanded ? hideExpanded.hidden : YES;
    BOOL prevB = hideBulletin ? hideBulletin.hidden : YES;
    if (hideContainer) hideContainer.hidden = YES;
    if (hideExpanded) hideExpanded.hidden = YES;
    if (hideBulletin) hideBulletin.hidden = YES;

    size_t width = 56;
    size_t height = (size_t)MAX(56.0f, floorf((float)(56.0f * (srcSize.height / srcSize.width))));
    size_t bytesPerRow = width * 4;
    size_t bufSize = bytesPerRow * height;

    void *inBuf = calloc(1, bufSize);
    void *outBuf = malloc(bufSize);
    UIImage *res = nil;

    if (inBuf && outBuf) {
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        if (cs) {
            CGContextRef ctx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                                     kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
            if (ctx) {
                CGContextSetRGBFillColor(ctx, 0.08f, 0.09f, 0.12f, 1.0f);
                CGContextFillRect(ctx, CGRectMake(0.0f, 0.0f, (CGFloat)width, (CGFloat)height));
                CGContextTranslateCTM(ctx, 0.0f, (CGFloat)height);
                CGContextScaleCTM(ctx, (CGFloat)width / srcSize.width, -((CGFloat)height / srcSize.height));
                [sourceView.layer renderInContext:ctx];
                CGContextRelease(ctx);
                res = LM18BlurBuffer(inBuf, outBuf, width, height, bytesPerRow, 13);
            }
            CGColorSpaceRelease(cs);
        }
    }

    if (inBuf) free(inBuf);
    if (outBuf) free(outBuf);

    if (hideContainer) hideContainer.hidden = prevC;
    if (hideExpanded) hideExpanded.hidden = prevE;
    if (hideBulletin) hideBulletin.hidden = prevB;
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
    return [UIColor colorWithRed:((CGFloat)rgba[0] / 255.0f)
                           green:((CGFloat)rgba[1] / 255.0f)
                            blue:((CGFloat)rgba[2] / 255.0f)
                           alpha:1.0f];
}

// ============================================================================
// Live User Theme Preferences (/var/mobile/Library/Preferences/com.solidglass.lockmusic18.plist)
// ============================================================================
static UIColor *gLM18ClockColor = nil;
static UIColor *gLM18WidgetColor = nil;
static CGFloat gLM18ClockAlpha = 0.97f;
static CGFloat gLM18ClockPlumpness = 0.0f;

static UIColor *LM18ColorFromHexString(NSString *hex) {
    if (!hex || ![hex isKindOfClass:[NSString class]]) return nil;
    NSString *s = [[hex stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] uppercaseString];
    if ([s hasPrefix:@"#"]) s = [s substringFromIndex:1];
    if (s.length == 3) {
        NSString *r = [s substringWithRange:NSMakeRange(0, 1)];
        NSString *g = [s substringWithRange:NSMakeRange(1, 1)];
        NSString *b = [s substringWithRange:NSMakeRange(2, 1)];
        s = [NSString stringWithFormat:@"%@%@%@%@%@%@", r, r, g, g, b, b];
    }
    if (s.length != 6) return nil;
    unsigned int rgb = 0;
    NSScanner *sc = [NSScanner scannerWithString:s];
    if (![sc scanHexInt:&rgb]) return nil;
    CGFloat r = (CGFloat)((rgb >> 16) & 0xFF) / 255.0f;
    CGFloat g = (CGFloat)((rgb >> 8) & 0xFF) / 255.0f;
    CGFloat b = (CGFloat)(rgb & 0xFF) / 255.0f;
    return [UIColor colorWithRed:r green:g blue:b alpha:1.0f];
}

static void LM18ReloadUserPreferences(void) {
    NSString *plistPath = @"/var/mobile/Library/Preferences/com.solidglass.lockmusic18.plist";
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:plistPath];

    NSString *clockPreset = [prefs objectForKey:@"clockColorPreset"];
    NSString *clockHex = [prefs objectForKey:@"clockCustomHex"];
    UIColor *clkColor = nil;
    if ([clockPreset isKindOfClass:[NSString class]] && [clockPreset isEqualToString:@"custom"]) {
        clkColor = LM18ColorFromHexString(clockHex);
    } else if ([clockPreset isKindOfClass:[NSString class]] && clockPreset.length > 0) {
        clkColor = LM18ColorFromHexString(clockPreset);
    }
    gLM18ClockColor = clkColor ? clkColor : [UIColor whiteColor];

    id alphaObj = [prefs objectForKey:@"clockAlpha"];
    if ([alphaObj isKindOfClass:[NSNumber class]]) {
        gLM18ClockAlpha = MAX(0.50f, MIN(1.0f, [(NSNumber *)alphaObj floatValue]));
    } else {
        gLM18ClockAlpha = 0.97f;
    }

    id plumpObj = [prefs objectForKey:@"clockPlumpness"];
    if ([plumpObj isKindOfClass:[NSNumber class]]) {
        gLM18ClockPlumpness = MAX(0.0f, MIN(1.0f, [(NSNumber *)plumpObj floatValue]));
    } else {
        gLM18ClockPlumpness = 0.0f;
    }

    NSString *widPreset = [prefs objectForKey:@"widgetColorPreset"];
    NSString *widHex = [prefs objectForKey:@"widgetCustomHex"];
    UIColor *widColor = nil;
    if (![widPreset isKindOfClass:[NSString class]] || widPreset.length == 0 || [widPreset isEqualToString:@"sync"]) {
        widColor = gLM18ClockColor;
    } else if ([widPreset isEqualToString:@"custom"]) {
        widColor = LM18ColorFromHexString(widHex);
    } else {
        widColor = LM18ColorFromHexString(widPreset);
    }
    gLM18WidgetColor = widColor ? widColor : gLM18ClockColor;
}

static UIColor *LM18CurrentClockColor(CGFloat alphaMult) {
    if (!gLM18ClockColor) LM18ReloadUserPreferences();
    return [gLM18ClockColor colorWithAlphaComponent:MAX(0.15f, MIN(1.0f, gLM18ClockAlpha * alphaMult))];
}

static UIColor *LM18CurrentWidgetColor(CGFloat alphaMult) {
    if (!gLM18WidgetColor) LM18ReloadUserPreferences();
    return [gLM18WidgetColor colorWithAlphaComponent:MAX(0.15f, MIN(1.0f, alphaMult))];
}

// ============================================================================
// Crisp Retina @2x CoreGraphics Vector Icons
// ============================================================================
static UIImage *LM18PadlockIconImageWithColor(UIColor *tint) {
    UIColor *c = tint ? tint : [UIColor whiteColor];
    CGSize sz = CGSizeMake(14.0f, 17.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [c setFill];
    [c setStroke];

    CGContextSetLineWidth(ctx, 1.85f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGMutablePathRef sh = CGPathCreateMutable();
    CGPathMoveToPoint(sh, NULL, 4.0f, 8.2f);
    CGPathAddLineToPoint(sh, NULL, 4.0f, 5.2f);
    CGPathAddArc(sh, NULL, 7.0f, 5.2f, 3.0f, (CGFloat)M_PI, 0.0f, false);
    CGPathAddLineToPoint(sh, NULL, 10.0f, 8.2f);
    CGContextAddPath(ctx, sh);
    CGContextStrokePath(ctx);
    CGPathRelease(sh);

    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.0f, 7.6f, 10.0f, 8.0f) cornerRadius:2.0f] fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18PadlockIconImage(void) {
    static UIImage *img = nil;
    if (!img) {
        img = LM18PadlockIconImageWithColor([UIColor whiteColor]);
    }
    return img;
}

static UIImage *LM18FlashlightIconImage(UIColor *tint) {
    CGSize sz = CGSizeMake(22.0f, 24.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [tint setFill];

    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(6.5f, 3.0f, 9.0f, 3.2f) cornerRadius:1.0f] fill];
    CGMutablePathRef neck = CGPathCreateMutable();
    CGPathMoveToPoint(neck, NULL, 6.8f, 6.8f);
    CGPathAddLineToPoint(neck, NULL, 15.2f, 6.8f);
    CGPathAddLineToPoint(neck, NULL, 13.6f, 9.8f);
    CGPathAddLineToPoint(neck, NULL, 8.4f, 9.8f);
    CGPathCloseSubpath(neck);
    CGContextAddPath(ctx, neck);
    CGContextFillPath(ctx);
    CGPathRelease(neck);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(8.4f, 9.4f, 5.2f, 11.4f) cornerRadius:1.5f] fill];
    CGContextSetBlendMode(ctx, kCGBlendModeClear);
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(10.1f, 12.2f, 1.8f, 3.6f) cornerRadius:0.9f] fill];

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18CameraIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(24.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];

    CGMutablePathRef top = CGPathCreateMutable();
    CGPathMoveToPoint(top, NULL, 8.0f, 5.2f);
    CGPathAddLineToPoint(top, NULL, 9.6f, 2.8f);
    CGPathAddLineToPoint(top, NULL, 14.4f, 2.8f);
    CGPathAddLineToPoint(top, NULL, 16.0f, 5.2f);
    CGPathCloseSubpath(top);
    CGContextAddPath(ctx, top);
    CGContextFillPath(ctx);
    CGPathRelease(top);

    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.5f, 5.0f, 19.0f, 12.5f) cornerRadius:2.6f] fill];
    CGContextSetBlendMode(ctx, kCGBlendModeClear);
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8.2f, 7.4f, 7.6f, 7.6f)] fill];
    CGContextSetBlendMode(ctx, kCGBlendModeNormal);
    [[UIColor whiteColor] setFill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(9.7f, 8.9f, 4.6f, 4.6f)] fill];

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18BatteryBoltIconImage(BOOL charging) {
    UIColor *tint = LM18CurrentWidgetColor(1.0f);
    CGSize sz = CGSizeMake(16.0f, 12.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [tint setStroke];
    [tint setFill];

    UIBezierPath *body = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(1.0f, 2.0f, 11.5f, 8.0f) cornerRadius:2.0f];
    body.lineWidth = 1.2f;
    [body stroke];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(13.2f, 4.3f, 1.6f, 3.4f) cornerRadius:0.7f] fill];

    if (charging) {
        [[UIColor colorWithRed:0.25f green:0.86f blue:0.44f alpha:1.0f] setFill];
        CGMutablePathRef bolt = CGPathCreateMutable();
        CGPathMoveToPoint(bolt, NULL, 7.6f, 3.0f);
        CGPathAddLineToPoint(bolt, NULL, 4.8f, 6.2f);
        CGPathAddLineToPoint(bolt, NULL, 6.8f, 6.2f);
        CGPathAddLineToPoint(bolt, NULL, 6.0f, 9.2f);
        CGPathAddLineToPoint(bolt, NULL, 9.0f, 5.7f);
        CGPathAddLineToPoint(bolt, NULL, 7.0f, 5.7f);
        CGPathCloseSubpath(bolt);
        CGContextAddPath(ctx, bolt);
        CGContextFillPath(ctx);
        CGPathRelease(bolt);
    } else {
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.6f, 3.5f, 7.2f, 5.0f) cornerRadius:1.0f] fill];
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *LM18WeatherIconForCode(int code) {
    UIColor *tint = LM18CurrentWidgetColor(1.0f);
    CGSize sz = CGSizeMake(18.0f, 15.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [tint setFill];
    [tint setStroke];

    BOOL isRain = ((code >= 5 && code <= 18) || code == 35 || (code >= 37 && code <= 47));
    BOOL isSunny = (code == 32 || code == 34 || code == 36);
    BOOL isNight = (code == 31 || code == 33 || code == 29);

    if (isSunny) {
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5.0f, 3.5f, 8.0f, 8.0f)] fill];
        CGContextSetLineWidth(ctx, 1.3f);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        for (int i = 0; i < 8; i++) {
            double a = (double)i * (M_PI / 4.0);
            CGContextMoveToPoint(ctx, 9.0f + (CGFloat)(5.3 * cos(a)), 7.5f + (CGFloat)(5.3 * sin(a)));
            CGContextAddLineToPoint(ctx, 9.0f + (CGFloat)(6.8 * cos(a)), 7.5f + (CGFloat)(6.8 * sin(a)));
        }
        CGContextStrokePath(ctx);
    } else if (isNight) {
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(4.0f, 2.0f, 10.0f, 10.0f)] fill];
        CGContextSetBlendMode(ctx, kCGBlendModeClear);
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(7.2f, 1.0f, 9.0f, 9.0f)] fill];
    } else {
        CGFloat cy = isRain ? 0.0f : 1.8f;
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(5.5f, 2.0f + cy, 6.5f, 6.5f)] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(2.8f, 4.4f + cy, 5.2f, 5.2f)] fill];
        [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(9.5f, 4.6f + cy, 5.2f, 5.0f)] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(4.2f, 5.6f + cy, 9.2f, 4.0f) cornerRadius:2.0f] fill];
        if (isRain) {
            CGContextSetLineWidth(ctx, 1.25f);
            CGContextSetLineCap(ctx, kCGLineCapRound);
            CGFloat xs[3] = { 5.8f, 9.0f, 12.2f };
            for (int i = 0; i < 3; i++) {
                CGContextMoveToPoint(ctx, xs[i], 11.2f);
                CGContextAddLineToPoint(ctx, xs[i] - 0.8f, 13.8f);
            }
            CGContextStrokePath(ctx);
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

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
    CGContextFillEllipseInRect(ctx, CGRectMake(center.x - 1.1f, center.y - 1.1f, 2.2f, 2.2f));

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
// Interactive Modern iOS Pill Slider
// ============================================================================
@interface LM18PillSlider : UIControl
@property (nonatomic, assign) float value;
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
    self.fillView.frame = CGRectMake(0.0f, 0.0f, w * clamped, barH);
    self.fillView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:(self.isDragging ? 0.96f : 0.78f)];
}

- (void)setValue:(float)value {
    [self setValue:value animated:NO];
}

- (void)setValue:(float)value animated:(BOOL)animated {
    _value = MAX(0.0f, MIN(1.0f, value));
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
    _value = MAX(0.0f, MIN(1.0f, (float)(pt.x / w)));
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
    if (touch) [self updateValueFromTouch:touch];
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
// 6-Bar Live Animated Audio Waveform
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
    if (!self.animating) [self applyStaticHeightsAnimated:NO];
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
// Fast 60fps iOS 18 Lock Screen Header (Zero Offscreen Layer Shadows!)
// ============================================================================
@interface LM18ClockHeaderView : UIView
@property (nonatomic, strong) UIImageView *padlockView;
@property (nonatomic, strong) UILabel *dateLabel;
@property (nonatomic, strong) UIImageView *h0View;
@property (nonatomic, strong) UIImageView *h1View;
@property (nonatomic, strong) UIImageView *m0View;
@property (nonatomic, strong) UIImageView *m1View;
@property (nonatomic, copy) NSString *h0Text;
@property (nonatomic, copy) NSString *h1Text;
@property (nonatomic, copy) NSString *m0Text;
@property (nonatomic, copy) NSString *m1Text;
@property (nonatomic, strong) UIView *colonTopDot;
@property (nonatomic, strong) UIView *colonBotDot;
- (void)updateClockAndDate;
- (void)applyThemeColors;
@end

static NSString *LM18LoadCustomClockFontName(void) {
    static BOOL triedLoad = NO;
    static NSString *cachedPSName = nil;
    if (triedLoad) return cachedPSName;
    triedLoad = YES;

    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *appSupDir = @"/Library/Application Support/LockMusic18";
    NSString *chosenPath = nil;

    // 1. Check /Library/Application Support/LockMusic18/ (preferred & .deb layout path)
    NSArray *preferredNames = [NSArray arrayWithObjects:
        @"LockClock.otf", @"LockClock.ttf",
        @"SFSoftTime.otf", @"SFSoftTime.ttf",
        @"SF-Pro-Rounded-Semibold.otf", @"SF-Pro-Rounded-Bold.otf",
        @"SF-Pro-Display-Bold.otf", @"SF-Pro-Display-Semibold.otf", nil];
    for (NSString *name in preferredNames) {
        NSString *p = [appSupDir stringByAppendingPathComponent:name];
        if ([fm fileExistsAtPath:p]) {
            chosenPath = p;
            break;
        }
    }
    if (!chosenPath) {
        NSArray *items = [fm contentsOfDirectoryAtPath:appSupDir error:nil];
        for (NSString *name in items) {
            NSString *low = [name lowercaseString];
            if ([low hasSuffix:@".otf"] || [low hasSuffix:@".ttf"]) {
                chosenPath = [appSupDir stringByAppendingPathComponent:name];
                break;
            }
        }
    }

    // 2. Also check /var/mobile/Documents/LockClock.(otf|ttf) for quick iFile/3uTools drop-in!
    if (!chosenPath) {
        NSArray *docPaths = [NSArray arrayWithObjects:
            @"/var/mobile/Documents/LockClock.otf",
            @"/var/mobile/Documents/LockClock.ttf", nil];
        for (NSString *p in docPaths) {
            if ([fm fileExistsAtPath:p]) {
                chosenPath = p;
                break;
            }
        }
    }

    if (!chosenPath) return nil;

    NSData *fontData = [NSData dataWithContentsOfFile:chosenPath options:NSDataReadingMappedIfSafe error:nil];
    if (!fontData || fontData.length < 128) return nil;

    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)fontData);
    if (!provider) return nil;
    CGFontRef cgFont = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    if (!cgFont) return nil;

    CFErrorRef err = NULL;
    CTFontManagerRegisterGraphicsFont(cgFont, &err);
    if (err) CFRelease(err);

    CFStringRef psRef = CGFontCopyPostScriptName(cgFont);
    CGFontRelease(cgFont);
    if (psRef) {
        cachedPSName = [(__bridge_transfer NSString *)psRef copy];
    }
    return cachedPSName;
}

@implementation LM18ClockHeaderView

- (UIFont *)clockDigitFontForSize:(CGFloat)size {
    // 1. Prefer user-supplied SF Pro Soft / SF Pro Rounded / SF Pro Display static font!
    NSString *customName = LM18LoadCustomClockFontName();
    if (customName.length > 0) {
        UIFont *cf = [UIFont fontWithName:customName size:size];
        if (cf) return cf;
    }
    // 2. Fallback: AvenirNext-DemiBold (built into iOS 6)
    UIFont *f = [UIFont fontWithName:@"AvenirNext-DemiBold" size:size];
    if (!f) f = [UIFont fontWithName:@"HelveticaNeue-Medium" size:size];
    if (!f) f = [UIFont boldSystemFontOfSize:size];
    return f;
}

- (UIImageView *)makeDigitImageView {
    UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectZero];
    iv.backgroundColor = [UIColor clearColor];
    iv.contentMode = UIViewContentModeCenter;
    iv.userInteractionEnabled = NO;
    return iv;
}

- (UIImage *)renderFlatSolidDigit:(NSString *)digit font:(UIFont *)font solidColor:(UIColor *)solidColor plumpness:(CGFloat)plumpness boxHeight:(CGFloat)boxH {
    NSString *s = (digit.length > 0) ? digit : @"0";
    CGSize tSz = [s sizeWithFont:font];
    CGFloat imgW = ceilf((float)tSz.width) + 20.0f;
    CGFloat imgH = MAX(boxH, ceilf((float)tSz.height) + 12.0f);
    CGSize sz = CGSizeMake(imgW, imgH);

    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGPoint drawPt = CGPointMake((imgW - tSz.width) * 0.5f, (imgH - tSz.height) * 0.5f);

    // Flatten stroke + fill inside a single opaque transparency layer -> 100% solid flat color, ZERO inner outline!
    CGContextSetShadowWithColor(ctx, CGSizeMake(0.0f, 1.0f), 1.5f, [UIColor colorWithWhite:0.0f alpha:0.24f].CGColor);
    CGContextBeginTransparencyLayer(ctx, NULL);
    UIColor *opaqueColor = [solidColor colorWithAlphaComponent:1.0f];
    [opaqueColor setFill];
    [opaqueColor setStroke];
    if (plumpness > 0.01f) {
        CGContextSetLineWidth(ctx, plumpness * 5.2f);
        CGContextSetLineJoin(ctx, kCGLineJoinRound);
        CGContextSetLineCap(ctx, kCGLineCapRound);
        CGContextSetTextDrawingMode(ctx, kCGTextFillStroke);
        [s drawAtPoint:drawPt withFont:font];
    } else {
        CGContextSetTextDrawingMode(ctx, kCGTextFill);
        [s drawAtPoint:drawPt withFont:font];
    }
    CGContextEndTransparencyLayer(ctx);

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;

        self.padlockView = [[UIImageView alloc] initWithImage:LM18PadlockIconImage()];
        self.padlockView.contentMode = UIViewContentModeCenter;
        [self addSubview:self.padlockView];

        UIColor *textShadow = [UIColor colorWithWhite:0.0f alpha:0.24f];

        self.dateLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.dateLabel.backgroundColor = [UIColor clearColor];
        self.dateLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.96f];
        self.dateLabel.shadowColor = textShadow;
        self.dateLabel.shadowOffset = CGSizeMake(0.0f, 1.0f);
        self.dateLabel.textAlignment = NSTextAlignmentCenter;
        self.dateLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:15.5f];
        if (!self.dateLabel.font) self.dateLabel.font = [UIFont boldSystemFontOfSize:15.5f];
        [self addSubview:self.dateLabel];

        self.h0View = [self makeDigitImageView];
        self.h1View = [self makeDigitImageView];
        self.m0View = [self makeDigitImageView];
        self.m1View = [self makeDigitImageView];
        [self addSubview:self.h0View];
        [self addSubview:self.h1View];
        [self addSubview:self.m0View];
        [self addSubview:self.m1View];

        // Crisp circular iOS 18 colon dots (tightly centered like real iOS 18)
        self.colonTopDot = [[UIView alloc] initWithFrame:CGRectZero];
        self.colonTopDot.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.96f];
        [self addSubview:self.colonTopDot];

        self.colonBotDot = [[UIView alloc] initWithFrame:CGRectZero];
        self.colonBotDot.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.96f];
        [self addSubview:self.colonBotDot];

        [self applyThemeColors];
        [self updateClockAndDate];
    }
    return self;
}

- (CGFloat)opticalWidthForDigit:(NSString *)d font:(UIFont *)font {
    if (d.length == 0) return 0.0f;
    CGFloat rawW = [d sizeWithFont:font].width;
    BOOL hasCustomFont = (LM18LoadCustomClockFontName().length > 0);
    CGFloat trim = hasCustomFont
        ? ([d isEqualToString:@"1"] ? 7.0f : 3.0f)
        : ([d isEqualToString:@"1"] ? 11.0f : 5.5f);
    CGFloat plumpExtra = gLM18ClockPlumpness * 6.5f;
    return MAX(20.0f, rawW - trim + plumpExtra);
}

- (void)layoutClockDigits {
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 60.0f) return;
    BOOL tall = (h >= 136.0f);

    CGFloat fontSize = tall ? 86.0f : 78.0f;
    UIFont *tf = [self clockDigitFontForSize:fontSize];
    if (!gLM18ClockColor) LM18ReloadUserPreferences();
    UIColor *solidColor = gLM18ClockColor ? gLM18ClockColor : [UIColor whiteColor];

    CGFloat clockY = tall ? 63.0f : 57.0f;
    CGFloat clockH = tall ? 88.0f : 78.0f;

    NSString *d0 = (self.h0Text.length > 0) ? self.h0Text : @"0";
    NSString *d1 = (self.h1Text.length > 0) ? self.h1Text : @"0";
    NSString *d2 = (self.m0Text.length > 0) ? self.m0Text : @"0";
    NSString *d3 = (self.m1Text.length > 0) ? self.m1Text : @"0";

    UIImage *img0 = [self renderFlatSolidDigit:d0 font:tf solidColor:solidColor plumpness:gLM18ClockPlumpness boxHeight:clockH];
    UIImage *img1 = [self renderFlatSolidDigit:d1 font:tf solidColor:solidColor plumpness:gLM18ClockPlumpness boxHeight:clockH];
    UIImage *img2 = [self renderFlatSolidDigit:d2 font:tf solidColor:solidColor plumpness:gLM18ClockPlumpness boxHeight:clockH];
    UIImage *img3 = [self renderFlatSolidDigit:d3 font:tf solidColor:solidColor plumpness:gLM18ClockPlumpness boxHeight:clockH];

    self.h0View.image = img0;
    self.h1View.image = img1;
    self.m0View.image = img2;
    self.m1View.image = img3;
    self.h0View.alpha = gLM18ClockAlpha;
    self.h1View.alpha = gLM18ClockAlpha;
    self.m0View.alpha = gLM18ClockAlpha;
    self.m1View.alpha = gLM18ClockAlpha;

    CGFloat w0 = [self opticalWidthForDigit:d0 font:tf];
    CGFloat w1 = [self opticalWidthForDigit:d1 font:tf];
    CGFloat w2 = [self opticalWidthForDigit:d2 font:tf];
    CGFloat w3 = [self opticalWidthForDigit:d3 font:tf];

    CGFloat colonGap = (tall ? 15.0f : 13.5f) + gLM18ClockPlumpness * 3.5f;
    CGFloat totalW = w0 + w1 + colonGap + w2 + w3;
    CGFloat curX = floorf((float)((w - totalW) * 0.5f));

    CGFloat scaleX = 1.0f + gLM18ClockPlumpness * 0.07f;
    CGAffineTransform plumpTf = (gLM18ClockPlumpness > 0.01f) ? CGAffineTransformMakeScale(scaleX, 1.0f) : CGAffineTransformIdentity;

    CGFloat midClockY = clockY + clockH * 0.5f;

    self.h0View.transform = CGAffineTransformIdentity;
    self.h0View.frame = CGRectMake(curX + (w0 - img0.size.width) * 0.5f, midClockY - img0.size.height * 0.5f, img0.size.width, img0.size.height);
    self.h0View.transform = plumpTf;
    curX += w0;

    self.h1View.transform = CGAffineTransformIdentity;
    self.h1View.frame = CGRectMake(curX + (w1 - img1.size.width) * 0.5f, midClockY - img1.size.height * 0.5f, img1.size.width, img1.size.height);
    self.h1View.transform = plumpTf;
    curX += w1;

    CGFloat colonCenterX = curX + colonGap * 0.5f;
    curX += colonGap;

    self.m0View.transform = CGAffineTransformIdentity;
    self.m0View.frame = CGRectMake(curX + (w2 - img2.size.width) * 0.5f, midClockY - img2.size.height * 0.5f, img2.size.width, img2.size.height);
    self.m0View.transform = plumpTf;
    curX += w2;

    self.m1View.transform = CGAffineTransformIdentity;
    self.m1View.frame = CGRectMake(curX + (w3 - img3.size.width) * 0.5f, midClockY - img3.size.height * 0.5f, img3.size.width, img3.size.height);
    self.m1View.transform = plumpTf;

    CGFloat dotD = (tall ? 8.2f : 7.6f) + gLM18ClockPlumpness * 2.2f;
    CGFloat midY = clockY + clockH * 0.5f - 2.0f;
    CGFloat dotOffset = tall ? 12.0f : 11.0f;
    self.colonTopDot.frame = CGRectMake(colonCenterX - dotD * 0.5f, midY - dotOffset - dotD * 0.5f, dotD, dotD);
    self.colonTopDot.layer.cornerRadius = dotD * 0.5f;
    self.colonBotDot.frame = CGRectMake(colonCenterX - dotD * 0.5f, midY + dotOffset - dotD * 0.5f, dotD, dotD);
    self.colonBotDot.layer.cornerRadius = dotD * 0.5f;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    BOOL tall = (h >= 136.0f);
    self.padlockView.frame = CGRectMake((w - 18.0f) * 0.5f, 0.0f, 18.0f, 17.0f);
    self.dateLabel.frame = CGRectMake(12.0f, tall ? 37.0f : 34.0f, w - 24.0f, 19.0f);
    [self layoutClockDigits];
}

- (void)applyThemeColors {
    UIColor *clkColor = LM18CurrentClockColor(1.0f);
    UIColor *dateColor = LM18CurrentClockColor(0.96f);
    // Keep padlock icon crisp default white per user preference
    self.dateLabel.textColor = dateColor;
    self.colonTopDot.backgroundColor = clkColor;
    self.colonBotDot.backgroundColor = clkColor;
    [self layoutClockDigits];
}

- (void)updateClockAndDate {
    NSDate *now = [NSDate date];
    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:(NSHourCalendarUnit | NSMinuteCalendarUnit | NSWeekdayCalendarUnit | NSDayCalendarUnit | NSMonthCalendarUnit) fromDate:now];

    NSInteger hr = c.hour;
    NSInteger mn = c.minute;
    NSString *sH0 = [NSString stringWithFormat:@"%ld", (long)(hr / 10)];
    NSString *sH1 = [NSString stringWithFormat:@"%ld", (long)(hr % 10)];
    NSString *sM0 = [NSString stringWithFormat:@"%ld", (long)(mn / 10)];
    NSString *sM1 = [NSString stringWithFormat:@"%ld", (long)(mn % 10)];

    BOOL digitsChanged = (![sH0 isEqualToString:self.h0Text] ||
                          ![sH1 isEqualToString:self.h1Text] ||
                          ![sM0 isEqualToString:self.m0Text] ||
                          ![sM1 isEqualToString:self.m1Text]);
    if (digitsChanged) {
        self.h0Text = sH0;
        self.h1Text = sH1;
        self.m0Text = sM0;
        self.m1Text = sM1;
        [self layoutClockDigits];
    }

    if (LM18IsVietnamese()) {
        NSArray *days = [NSArray arrayWithObjects:@"Ch\u1ee7 Nh\u1eadt", @"Th\u1ee9 Hai", @"Th\u1ee9 Ba", @"Th\u1ee9 T\u01b0", @"Th\u1ee9 N\u0103m", @"Th\u1ee9 S\u00e1u", @"Th\u1ee9 B\u1ea3y", nil];
        NSInteger wd = c.weekday - 1;
        NSString *wdStr = (wd >= 0 && wd < (NSInteger)days.count) ? [days objectAtIndex:(NSUInteger)wd] : @"";
        NSString *dateStr = [NSString stringWithFormat:@"%@, %ld th\u00e1ng %ld", wdStr, (long)c.day, (long)c.month];
        if (![dateStr isEqualToString:self.dateLabel.text]) {
            self.dateLabel.text = dateStr;
        }
    } else {
        static NSDateFormatter *enDF = nil;
        if (!enDF) {
            enDF = [[NSDateFormatter alloc] init];
            [enDF setDateFormat:@"EEEE, d MMMM"];
        }
        NSString *dateStr = [enDF stringFromDate:now];
        if (![dateStr isEqualToString:self.dateLabel.text]) {
            self.dateLabel.text = dateStr;
        }
    }
}

@end

// ============================================================================
// Authentic iOS 18 Widgets Row (Borderless Battery + Spaced Circular Badges)
// ============================================================================
@interface LM18WidgetsRowView : UIView
@property (nonatomic, strong) UIView *batteryBlock;
@property (nonatomic, strong) UIImageView *batteryIcon;
@property (nonatomic, strong) UILabel *batteryPctLabel;
@property (nonatomic, strong) UILabel *batterySubLabel;
@property (nonatomic, strong) UIView *batteryTrack;
@property (nonatomic, strong) UIView *batteryFill;
@property (nonatomic, strong) UIView *weatherCircle;
@property (nonatomic, strong) UIImageView *weatherIcon;
@property (nonatomic, strong) UILabel *weatherTempLabel;
@property (nonatomic, strong) UIView *hiLoCircle;
@property (nonatomic, strong) UILabel *hiLoTopLabel;
@property (nonatomic, strong) UILabel *hiLoBotLabel;
- (void)refreshWidgets;
- (void)applyThemeColors;
@end

@implementation LM18WidgetsRowView

- (id)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.userInteractionEnabled = NO;

        UIColor *textShadow = [UIColor colorWithWhite:0.0f alpha:0.25f];
        UIColor *circFill = [UIColor colorWithRed:0.08f green:0.08f blue:0.11f alpha:0.36f];

        // Widget 1: Borderless floating Battery widget (exact match to iOS 18 Messi screenshot!)
        self.batteryBlock = [[UIView alloc] initWithFrame:CGRectZero];
        self.batteryBlock.backgroundColor = [UIColor clearColor];
        [self addSubview:self.batteryBlock];

        self.batteryIcon = [[UIImageView alloc] initWithImage:LM18BatteryBoltIconImage(NO)];
        self.batteryIcon.contentMode = UIViewContentModeCenter;
        [self.batteryBlock addSubview:self.batteryIcon];

        self.batteryPctLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.batteryPctLabel.backgroundColor = [UIColor clearColor];
        self.batteryPctLabel.textColor = [UIColor whiteColor];
        self.batteryPctLabel.shadowColor = textShadow;
        self.batteryPctLabel.shadowOffset = CGSizeMake(0.0f, 1.0f);
        self.batteryPctLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:14.0f];
        if (!self.batteryPctLabel.font) self.batteryPctLabel.font = [UIFont boldSystemFontOfSize:14.0f];
        [self.batteryBlock addSubview:self.batteryPctLabel];

        self.batterySubLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.batterySubLabel.backgroundColor = [UIColor clearColor];
        self.batterySubLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.92f];
        self.batterySubLabel.shadowColor = textShadow;
        self.batterySubLabel.shadowOffset = CGSizeMake(0.0f, 1.0f);
        self.batterySubLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:12.0f];
        if (!self.batterySubLabel.font) self.batterySubLabel.font = [UIFont systemFontOfSize:12.0f];
        [self.batteryBlock addSubview:self.batterySubLabel];

        self.batteryTrack = [[UIView alloc] initWithFrame:CGRectZero];
        self.batteryTrack.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.28f];
        self.batteryTrack.layer.cornerRadius = 2.25f;
        self.batteryTrack.clipsToBounds = YES;
        [self.batteryBlock addSubview:self.batteryTrack];

        self.batteryFill = [[UIView alloc] initWithFrame:CGRectZero];
        self.batteryFill.backgroundColor = [UIColor whiteColor];
        [self.batteryTrack addSubview:self.batteryFill];

        // Widget 2: Larger circular translucent Weather / Day badge (52x52pt)
        self.weatherCircle = [[UIView alloc] initWithFrame:CGRectZero];
        self.weatherCircle.backgroundColor = circFill;
        self.weatherCircle.layer.cornerRadius = 26.0f;
        [self addSubview:self.weatherCircle];

        self.weatherIcon = [[UIImageView alloc] initWithImage:LM18WeatherIconForCode(26)];
        self.weatherIcon.contentMode = UIViewContentModeScaleAspectFit;
        [self.weatherCircle addSubview:self.weatherIcon];

        self.weatherTempLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.weatherTempLabel.backgroundColor = [UIColor clearColor];
        self.weatherTempLabel.textColor = [UIColor whiteColor];
        self.weatherTempLabel.textAlignment = NSTextAlignmentCenter;
        self.weatherTempLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:12.5f];
        if (!self.weatherTempLabel.font) self.weatherTempLabel.font = [UIFont boldSystemFontOfSize:12.5f];
        [self.weatherCircle addSubview:self.weatherTempLabel];

        // Widget 3: Larger circular translucent Temperature + High/Low badge (52x52pt)
        self.hiLoCircle = [[UIView alloc] initWithFrame:CGRectZero];
        self.hiLoCircle.backgroundColor = circFill;
        self.hiLoCircle.layer.cornerRadius = 26.0f;
        [self addSubview:self.hiLoCircle];

        self.hiLoTopLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.hiLoTopLabel.backgroundColor = [UIColor clearColor];
        self.hiLoTopLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.98f];
        self.hiLoTopLabel.textAlignment = NSTextAlignmentCenter;
        self.hiLoTopLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:16.5f];
        if (!self.hiLoTopLabel.font) self.hiLoTopLabel.font = [UIFont boldSystemFontOfSize:16.5f];
        [self.hiLoCircle addSubview:self.hiLoTopLabel];

        self.hiLoBotLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.hiLoBotLabel.backgroundColor = [UIColor clearColor];
        self.hiLoBotLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.80f];
        self.hiLoBotLabel.textAlignment = NSTextAlignmentCenter;
        self.hiLoBotLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:9.5f];
        if (!self.hiLoBotLabel.font) self.hiLoBotLabel.font = [UIFont systemFontOfSize:9.5f];
        [self.hiLoCircle addSubview:self.hiLoBotLabel];

        [self refreshWidgets];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat sidePad = 16.0f;
    CGFloat batW = 124.0f;
    CGFloat circD = 52.0f;
    CGFloat circGap = 20.0f;

    self.batteryBlock.frame = CGRectMake(sidePad, 3.0f, batW, 46.0f);
    self.batteryIcon.frame = CGRectMake(0.0f, 3.0f, 16.0f, 12.0f);
    self.batteryPctLabel.frame = CGRectMake(21.0f, 0.5f, batW - 21.0f, 17.0f);
    self.batterySubLabel.frame = CGRectMake(0.0f, 19.0f, batW, 15.0f);
    self.batteryTrack.frame = CGRectMake(0.0f, 39.0f, batW, 4.5f);

    CGFloat rightCircX = w - sidePad - circD;
    CGFloat leftCircX = rightCircX - circGap - circD;

    self.weatherCircle.frame = CGRectMake(leftCircX, 0.0f, circD, circD);
    self.weatherCircle.layer.cornerRadius = circD * 0.5f;
    self.weatherIcon.frame = CGRectMake((circD - 22.0f) * 0.5f, 8.0f, 22.0f, 17.0f);
    self.weatherTempLabel.frame = CGRectMake(2.0f, 28.0f, circD - 4.0f, 16.0f);

    self.hiLoCircle.frame = CGRectMake(rightCircX, 0.0f, circD, circD);
    self.hiLoCircle.layer.cornerRadius = circD * 0.5f;
    self.hiLoTopLabel.frame = CGRectMake(2.0f, 9.0f, circD - 4.0f, 20.0f);
    self.hiLoBotLabel.frame = CGRectMake(2.0f, 30.0f, circD - 4.0f, 13.0f);

    [self updateBatteryBarFill];
}

- (int)exactBatteryPercentageCharging:(BOOL *)outCharging {
    int pct = -1;
    BOOL charging = NO;
    Class uiCls = NSClassFromString(@"SBUIController");
    if (uiCls && [uiCls respondsToSelector:@selector(sharedInstance)]) {
        SBUIController *uic = [uiCls sharedInstance];
        if (uic) {
            // Prefer raw hardware battery capacity percentage (true mAh remaining)
            if ([uic respondsToSelector:@selector(batteryCapacityAsPercentage)]) {
                int p = [uic batteryCapacityAsPercentage];
                if (p >= 0 && p <= 100) pct = p;
            }
            if (pct < 0 && [uic respondsToSelector:@selector(curvedBatteryCapacityAsPercentage)]) {
                int p = [uic curvedBatteryCapacityAsPercentage];
                if (p >= 0 && p <= 100) pct = p;
            }
            if ([uic respondsToSelector:@selector(isBatteryCharging)]) {
                charging = [uic isBatteryCharging];
            } else if ([uic respondsToSelector:@selector(isOnAC)]) {
                charging = [uic isOnAC];
            }
        }
    }
    UIDevice *dev = [UIDevice currentDevice];
    dev.batteryMonitoringEnabled = YES;
    if (pct < 0) {
        float lvl = dev.batteryLevel;
        pct = (lvl >= 0.0f) ? (int)lroundf(lvl * 100.0f) : 100;
    }
    if (!charging) {
        charging = (dev.batteryState == UIDeviceBatteryStateCharging || dev.batteryState == UIDeviceBatteryStateFull);
    }
    if (outCharging) *outCharging = charging;
    return MAX(0, MIN(100, pct));
}

- (void)applyThemeColors {
    self.batteryPctLabel.textColor = LM18CurrentWidgetColor(1.0f);
    self.batterySubLabel.textColor = LM18CurrentWidgetColor(0.92f);
    self.weatherTempLabel.textColor = LM18CurrentWidgetColor(1.0f);
    self.hiLoTopLabel.textColor = LM18CurrentWidgetColor(0.98f);
    self.hiLoBotLabel.textColor = LM18CurrentWidgetColor(0.80f);
}

- (void)updateBatteryBarFill {
    BOOL charging = NO;
    int pct = [self exactBatteryPercentageCharging:&charging];
    float lvl = MAX(0.05f, MIN(1.0f, (float)pct / 100.0f));
    self.batteryFill.frame = CGRectMake(0.0f, 0.0f, self.batteryTrack.bounds.size.width * lvl, self.batteryTrack.bounds.size.height);
    self.batteryFill.backgroundColor = charging ? [UIColor colorWithRed:0.25f green:0.86f blue:0.44f alpha:1.0f] : LM18CurrentWidgetColor(1.0f);
}

- (void)refreshWidgets {
    [self applyThemeColors];
    BOOL charging = NO;
    int pct = [self exactBatteryPercentageCharging:&charging];

    self.batteryIcon.image = LM18BatteryBoltIconImage(charging);
    self.batteryPctLabel.text = [NSString stringWithFormat:@"%d%%", pct];
    if (charging) {
        self.batterySubLabel.text = LM18IsVietnamese() ? @"\u0110ang s\u1ea1c" : @"Charging";
    } else {
        NSString *devName = [UIDevice currentDevice].name;
        self.batterySubLabel.text = (devName.length > 0) ? devName : @"iPhone";
    }
    [self updateBatteryBarFill];

    NSCalendar *cal = [NSCalendar currentCalendar];
    NSDateComponents *c = [cal components:(NSWeekdayCalendarUnit | NSDayCalendarUnit | NSMonthCalendarUnit) fromDate:[NSDate date]];
    NSArray *shortDays = LM18IsVietnamese()
        ? [NSArray arrayWithObjects:@"CN", @"T2", @"T3", @"T4", @"T5", @"T6", @"T7", nil]
        : [NSArray arrayWithObjects:@"SUN", @"MON", @"TUE", @"WED", @"THU", @"FRI", @"SAT", nil];
    NSInteger wd = c.weekday - 1;
    NSString *wdShort = (wd >= 0 && wd < (NSInteger)shortDays.count) ? [shortDays objectAtIndex:(NSUInteger)wd] : @"";

    NSString *tempStr = nil;
    NSString *hiStr = nil;
    NSString *loStr = nil;
    int condCode = 26;
    BOOL gotWeather = LM18ReadWeatherData(&tempStr, &hiStr, &loStr, &condCode);

    // Circle 1: Live Weather Icon + Day of Week (matches reference "TH 4" + cloud/rain icon!)
    self.weatherIcon.hidden = NO;
    self.weatherIcon.image = LM18WeatherIconForCode(condCode);
    self.weatherTempLabel.text = wdShort;

    // Circle 2: Live Temperature (prominent) + High/Low underneath!
    if (gotWeather && tempStr.length > 0) {
        self.hiLoTopLabel.text = tempStr;
        if (hiStr.length > 0 && loStr.length > 0) {
            self.hiLoBotLabel.text = [NSString stringWithFormat:@"%@/%@", hiStr, loStr];
        } else {
            self.hiLoBotLabel.text = @"\u00b0C";
        }
    } else {
        self.hiLoTopLabel.text = @"--\u00b0";
        self.hiLoBotLabel.text = @"\u00b0C";
        // Retry briefly in case Weather.framework just triggered an async WeatherX update
        __weak LM18WidgetsRowView *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            LM18WidgetsRowView *ss = weakSelf;
            if (!ss) return;
            NSString *t2 = nil;
            NSString *h2 = nil;
            NSString *l2 = nil;
            int cc2 = 26;
            if (LM18ReadWeatherData(&t2, &h2, &l2, &cc2) && t2.length > 0) {
                ss.weatherIcon.image = LM18WeatherIconForCode(cc2);
                ss.hiLoTopLabel.text = t2;
                ss.hiLoBotLabel.text = (h2.length > 0 && l2.length > 0)
                    ? [NSString stringWithFormat:@"%@/%@", h2, l2]
                    : @"\u00b0C";
            }
        });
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
        self.layer.shadowOpacity = 0.28f;
        self.layer.shadowRadius = 12.0f;
        self.layer.shadowOffset = CGSizeMake(0.0f, 5.0f);

        self.glassView = [[UIView alloc] initWithFrame:self.bounds];
        self.glassView.backgroundColor = [UIColor colorWithRed:0.10f green:0.10f blue:0.13f alpha:0.62f];
        self.glassView.clipsToBounds = YES;
        self.glassView.layer.cornerRadius = 22.0f;
        self.glassView.layer.borderWidth = 0.5f;
        self.glassView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.20f].CGColor;
        [self addSubview:self.glassView];

        self.backdropImageView = [[UIImageView alloc] initWithFrame:self.bounds];
        self.backdropImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.backdropImageView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.backdropImageView];

        self.artTintView = [[UIView alloc] initWithFrame:self.bounds];
        self.artTintView.backgroundColor = [UIColor clearColor];
        self.artTintView.alpha = 0.16f;
        self.artTintView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.artTintView];

        self.darkVeilView = [[UIView alloc] initWithFrame:self.bounds];
        self.darkVeilView.backgroundColor = [UIColor colorWithRed:0.06f green:0.06f blue:0.08f alpha:0.48f];
        self.darkVeilView.userInteractionEnabled = NO;
        [self.glassView addSubview:self.darkVeilView];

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

        self.waveformView = [[LM18WaveformView alloc] initWithFrame:CGRectZero];
        [self.glassView addSubview:self.waveformView];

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

        self.hiddenRouteVolumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(-200.0f, -200.0f, 40.0f, 40.0f)];
        self.hiddenRouteVolumeView.showsVolumeSlider = NO;
        self.hiddenRouteVolumeView.showsRouteButton = YES;
        self.hiddenRouteVolumeView.alpha = 0.01f;
        [self.glassView addSubview:self.hiddenRouteVolumeView];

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

    CGFloat scrubY = 68.0f;
    self.elapsedLabel.frame = CGRectMake(14.0f, scrubY + 6.0f, 36.0f, 14.0f);
    self.remainingLabel.frame = CGRectMake(w - 14.0f - 40.0f, scrubY + 6.0f, 40.0f, 14.0f);
    self.scrubber.frame = CGRectMake(54.0f, scrubY, MAX(60.0f, w - 112.0f), 26.0f);

    CGFloat ctrlY = 96.0f;
    CGFloat ctrlH = MAX(38.0f, h - ctrlY - 6.0f);
    self.transportContainer.frame = CGRectMake(0.0f, ctrlY, w, ctrlH);
    self.volumeContainer.frame = CGRectMake(0.0f, ctrlY, w, ctrlH);

    CGFloat midX = w * 0.5f;
    self.prevButton.frame      = CGRectMake(midX - 64.0f - 24.0f, 0.0f, 48.0f, ctrlH);
    self.playPauseButton.frame = CGRectMake(midX - 24.0f,         0.0f, 48.0f, ctrlH);
    self.nextButton.frame      = CGRectMake(midX + 64.0f - 24.0f, 0.0f, 48.0f, ctrlH);
    self.airPlayButton.frame   = CGRectMake(w - 10.0f - 36.0f,    0.0f, 36.0f, ctrlH);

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
    if (self.delegate) [self.delegate card:self didSeekToFraction:slider.value];
}

- (BOOL)tryOpenNativeAirPlaySheet {
    for (UIView *sub in self.hiddenRouteVolumeView.subviews) {
        if ([sub isKindOfClass:[UIButton class]] && !sub.hidden && sub.alpha > 0.01f) {
            [(UIButton *)sub sendActionsForControlEvents:UIControlEventTouchUpInside];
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
        if (!self.showingVolumeBar) self.volumeContainer.hidden = YES;
    });
}

- (void)onAirPlayTapped:(UIButton *)btn {
    [self onButtonUp:btn];
    if (!self.showingVolumeBar && [self tryOpenNativeAirPlaySheet]) return;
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
            if (self.showingVolumeBar) self.transportContainer.hidden = YES;
        });
        [self scheduleVolumeAutoHide];
    }
}

- (void)onVolumeSliderChanged:(LM18PillSlider *)slider {
    [self scheduleVolumeAutoHide];
    if (self.delegate) [self.delegate card:self didChangeVolume:slider.value];
}

- (void)onVolumeSliderReleased:(LM18PillSlider *)slider {
    [self scheduleVolumeAutoHide];
    if (self.delegate) [self.delegate card:self didChangeVolume:slider.value];
}

@end

// ============================================================================
// Pass-through Container View (Single GPU Layer Transform for 60fps Unlock!)
// ============================================================================
@interface LM18PassThroughContainer : UIView
@end

@implementation LM18PassThroughContainer
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    UIView *v = [super hitTest:point withEvent:event];
    return (v == self) ? nil : v;
}
@end

// ============================================================================
// Full iOS 18 Lock Screen Coordinator (Singleton in SpringBoard)
// ============================================================================
@interface LM18LockController : NSObject <LM18NowPlayingCardDelegate, UIGestureRecognizerDelegate>
@property (nonatomic, weak) SBAwayView *awayView;
// Single lightweight container for 60fps swipe-up curtain animation
@property (nonatomic, strong) LM18PassThroughContainer *lockContainer;
@property (nonatomic, strong) LM18ClockHeaderView *clockHeaderView;
@property (nonatomic, strong) LM18WidgetsRowView *widgetsRowView;
@property (nonatomic, strong) LM18NowPlayingCardView *cardView;
@property (nonatomic, strong) LM18PassThroughContainer *notifHeaderBar;
@property (nonatomic, strong) UILabel *notifHeaderLabel;
@property (nonatomic, strong) UIButton *notifClearButton;
@property (nonatomic, strong) UITableView *observedBulletinTable;
@property (nonatomic, assign) CGFloat notifScrollOffset;
@property (nonatomic, assign) CGFloat bulletinRestOffsetY;
@property (nonatomic, assign) BOOL inBulletinOrigLayout;
@property (nonatomic, assign) BOOL isEnforcingBulletinLayout;
@property (nonatomic, assign) BOOL userHasScrolledNotifs;
@property (nonatomic, assign) BOOL isNotifScrollRasterized;
@property (nonatomic, strong) NSTimer *notifScrollIdleTimer;
@property (nonatomic, strong) UIButton *flashlightButton;
@property (nonatomic, strong) UIButton *cameraButton;
@property (nonatomic, strong) UIView *homeBarPill;
@property (nonatomic, strong) UIPanGestureRecognizer *unlockPan;
// Expanded Album Art overlay
@property (nonatomic, strong) UIView *expandedOverlay;
@property (nonatomic, strong) UIImageView *expandedBackdropView;
@property (nonatomic, strong) UIView *expandedDimView;
@property (nonatomic, strong) UIView *expandedArtShadow;
@property (nonatomic, strong) UIImageView *expandedArtView;
// State
@property (nonatomic, assign) BOOL isExpanded;
@property (nonatomic, assign) BOOL isScreenAwake;
@property (nonatomic, assign) BOOL isAdjustingLayout;
@property (nonatomic, assign) BOOL isCurtainUnlocking;
@property (nonatomic, assign) BOOL torchIsOn;
@property (nonatomic, assign) BOOL passcodeActive;
@property (nonatomic, assign) BOOL cardVisible;
@property (nonatomic, assign) BOOL forceShowCard;
@property (nonatomic, assign) BOOL notificationsActive;
@property (nonatomic, assign) CFAbsoluteTime unlockSuppressUntil;
@property (nonatomic, assign) CFAbsoluteTime trackChangeGraceUntil;
@property (nonatomic, strong) NSTimer *progressTimer;
@property (nonatomic, strong) NSTimer *clockTimer;
@property (nonatomic, strong) NSTimer *pendingHideTimer;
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
- (void)hideStockClutterInAwayView:(SBAwayView *)awayView;
- (BOOL)isStockClutterView:(UIView *)view;
- (BOOL)isPasscodeView:(UIView *)view;
- (CGRect)adjustedFrameForBulletinListView:(UIView *)bulletinView proposedFrame:(CGRect)frame;
- (void)reloadThemePreferences;
- (void)syncClockAndWidgetsNow;
- (void)openNotificationForCell:(UIView *)cell;
- (void)deleteNotificationForCell:(UIView *)cell;
- (void)clearAllNotifications;
- (UIView *)bulletinListViewInAwayView:(SBAwayView *)awayView;
- (void)enforceBulletinTableLayoutInView:(UIView *)bv;
- (void)setNotifScrollPerformanceMode:(BOOL)active;
@end

static __weak SBAwayBulletinListController *gLM18BulletinListController = nil;
static NSMutableArray *gLM18PersistentBulletins = nil;
static BOOL gLM18ReplayingPersistent = NO;
static BOOL gLM18UserExplicitlyRemoving = NO;
static BOOL gLM18OpeningNotification = NO;
static BOOL gLM18ScreenWasFullyOff = NO;
static CFAbsoluteTime gLM18LockInitiatedAt = 0.0;

static NSString *LM18BulletinKey(id b) {
    if (!b) return nil;
    @try {
        if ([b respondsToSelector:@selector(bulletinID)]) {
            NSString *bid = [(LM18BulletinStub *)b bulletinID];
            if ([bid isKindOfClass:[NSString class]] && bid.length > 0) return bid;
        }
        if ([b respondsToSelector:@selector(recordID)]) {
            NSString *rid = [(LM18BulletinStub *)b recordID];
            if ([rid isKindOfClass:[NSString class]] && rid.length > 0) return rid;
        }
        if ([b respondsToSelector:@selector(publisherBulletinID)]) {
            NSString *pid = [(LM18BulletinStub *)b publisherBulletinID];
            if ([pid isKindOfClass:[NSString class]] && pid.length > 0) return pid;
        }
    } @catch (NSException *e) {
    }
    return [NSString stringWithFormat:@"%p", b];
}

static void LM18StorePersistentBulletin(id b, unsigned feed, BOOL updateOnlyIfExists) {
    if (!b) return;
    NSString *key = LM18BulletinKey(b);
    if (key.length == 0) return;
    if (!gLM18PersistentBulletins) {
        gLM18PersistentBulletins = [[NSMutableArray alloc] init];
    }
    for (NSUInteger i = 0; i < gLM18PersistentBulletins.count; i++) {
        NSDictionary *entry = [gLM18PersistentBulletins objectAtIndex:i];
        NSString *ek = [entry objectForKey:@"key"];
        if ([ek isEqualToString:key]) {
            NSNumber *oldFeed = [entry objectForKey:@"feed"];
            unsigned keepFeed = (feed != 0) ? feed : (oldFeed ? [oldFeed unsignedIntValue] : 8);
            NSDictionary *updated = [NSDictionary dictionaryWithObjectsAndKeys:
                                     key, @"key",
                                     b, @"bulletin",
                                     [NSNumber numberWithUnsignedInt:keepFeed], @"feed",
                                     nil];
            [gLM18PersistentBulletins replaceObjectAtIndex:i withObject:updated];
            return;
        }
    }
    if (updateOnlyIfExists) return;
    unsigned useFeed = (feed != 0) ? feed : 8;
    NSDictionary *entry = [NSDictionary dictionaryWithObjectsAndKeys:
                           key, @"key",
                           b, @"bulletin",
                           [NSNumber numberWithUnsignedInt:useFeed], @"feed",
                           nil];
    [gLM18PersistentBulletins addObject:entry];
    while (gLM18PersistentBulletins.count > 40) {
        [gLM18PersistentBulletins removeObjectAtIndex:0];
    }
}

static void LM18RemovePersistentBulletin(id b) {
    if (!b || !gLM18PersistentBulletins || gLM18PersistentBulletins.count == 0) return;
    NSString *key = LM18BulletinKey(b);
    for (NSInteger i = (NSInteger)gLM18PersistentBulletins.count - 1; i >= 0; i--) {
        NSDictionary *entry = [gLM18PersistentBulletins objectAtIndex:(NSUInteger)i];
        id eb = [entry objectForKey:@"bulletin"];
        NSString *ek = [entry objectForKey:@"key"];
        if (eb == b || (key.length > 0 && [ek isEqualToString:key])) {
            [gLM18PersistentBulletins removeObjectAtIndex:(NSUInteger)i];
        }
    }
}

static void LM18ClearAllPersistentBulletins(void) {
    [gLM18PersistentBulletins removeAllObjects];
}

static SBAwayBulletinListController *LM18ResolveAwayBulletinListController(SBAwayView *awayView) {
    if (gLM18BulletinListController) return gLM18BulletinListController;
    Class acCls = NSClassFromString(@"SBAwayController");
    id ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
        ? [acCls sharedAwayControllerIfExists] : nil;
    if (ac) {
        @try {
            id bc = [ac valueForKey:@"_bulletinController"];
            if (bc) {
                gLM18BulletinListController = (SBAwayBulletinListController *)bc;
                return gLM18BulletinListController;
            }
        } @catch (NSException *e) {
        }
    }
    if (awayView) {
        if ([awayView respondsToSelector:@selector(bulletinController)]) {
            id bc = [awayView bulletinController];
            if (bc) {
                gLM18BulletinListController = (SBAwayBulletinListController *)bc;
                return gLM18BulletinListController;
            }
        }
        @try {
            id bc = [awayView valueForKey:@"_bulletinController"];
            if (bc) {
                gLM18BulletinListController = (SBAwayBulletinListController *)bc;
                return gLM18BulletinListController;
            }
        } @catch (NSException *e) {
        }
    }
    return nil;
}

static void LM18DarwinPrefsChangedCallback(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        [[LM18LockController sharedController] reloadThemePreferences];
    });
}

static void P18AttachAndActivateOverlayIfNeeded(UIView *lv);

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
    [nc addObserver:self selector:@selector(onBatteryOrTimeNotification:) name:UIDeviceBatteryLevelDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onBatteryOrTimeNotification:) name:UIDeviceBatteryStateDidChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onBatteryOrTimeNotification:) name:UIApplicationSignificantTimeChangeNotification object:nil];
    [nc addObserver:self selector:@selector(onPasscodeDismissedNotification:) name:@"LM18PasscodeDismissedNotification" object:nil];

    LM18ReloadUserPreferences();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(),
                                    NULL,
                                    LM18DarwinPrefsChangedCallback,
                                    CFSTR("com.solidglass.lockmusic18/prefsChanged"),
                                    NULL,
                                    CFNotificationSuspensionBehaviorDeliverImmediately);

    [UIDevice currentDevice].batteryMonitoringEnabled = YES;
    @try {
        [[MPMusicPlayerController iPodMusicPlayer] beginGeneratingPlaybackNotifications];
    } @catch (NSException *e) {
    }
}

- (void)onMediaNotification:(NSNotification *)note {
    [self refreshNowPlayingAnimated:YES];
}

- (void)onBatteryOrTimeNotification:(NSNotification *)note {
    [self.clockHeaderView updateClockAndDate];
    [self.widgetsRowView refreshWidgets];
}

- (void)onPasscodeDismissedNotification:(NSNotification *)note {
    [self handleUnlockCancelled];
}

- (void)reloadThemePreferences {
    LM18ReloadUserPreferences();
    [self.clockHeaderView applyThemeColors];
    [self.widgetsRowView refreshWidgets];
}

- (void)syncClockAndWidgetsNow {
    [self.clockHeaderView updateClockAndDate];
    static CFAbsoluteTime lastWidSync = 0.0;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - lastWidSync >= 2.0) {
        lastWidSync = now;
        [self.widgetsRowView refreshWidgets];
    }
}

- (BOOL)isUnlockSuppressed {
    return (CFAbsoluteTimeGetCurrent() < self.unlockSuppressUntil);
}

#pragma mark - Stock View Classification & Hiding

- (BOOL)isPasscodeView:(UIView *)view {
    if (!view) return NO;
    NSString *cls = NSStringFromClass([view class]);
    if (!cls || [cls hasPrefix:@"LM18"] || [cls hasPrefix:@"P18"]) return NO;
    return ([cls rangeOfString:@"DeviceLockView" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [cls rangeOfString:@"PasscodeLockView" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [cls rangeOfString:@"PasscodeView" options:NSCaseInsensitiveSearch].location != NSNotFound);
}

- (BOOL)isStockClutterView:(UIView *)view {
    if (!view) return NO;
    NSString *cls = NSStringFromClass([view class]);
    if (!cls || [cls hasPrefix:@"LM18"]) return NO;
    if ([cls rangeOfString:@"AwayDateView" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"TPLCDView" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"TopBar" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"LockBar" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"NowPlayingArt" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"AlbumArt" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"ChargingView" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([cls rangeOfString:@"BatteryCharging" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    return NO;
}

- (void)hideStockClutterInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;

    NSArray *keys = [NSArray arrayWithObjects:@"_awayDateView", @"_dateView", @"_topBar", @"_lockBar", @"_nowPlayingArtView", @"_albumArtView", @"_chargingView", nil];
    for (NSString *k in keys) {
        @try {
            id obj = [awayView valueForKey:k];
            if ([obj isKindOfClass:[UIView class]]) {
                UIView *v = (UIView *)obj;
                v.alpha = 0.0f;
                v.hidden = YES;
                v.userInteractionEnabled = NO;
            }
        } @catch (NSException *e) {
        }
    }

    BOOL foundVisiblePasscode = NO;
    for (UIView *sub in awayView.subviews) {
        if (sub == self.lockContainer || sub == self.expandedOverlay) continue;
        if ([self isPasscodeView:sub]) {
            if (!sub.hidden && sub.alpha > 0.05f) foundVisiblePasscode = YES;
        } else if ([self isStockClutterView:sub]) {
            sub.hidden = YES;
            sub.alpha = 0.0f;
            sub.userInteractionEnabled = NO;
        }
    }
    if (foundVisiblePasscode != self.passcodeActive) {
        self.passcodeActive = foundVisiblePasscode;
        [self updateOwnViewsVisibility];
    }
}

- (void)updateOwnViewsVisibility {
    BOOL hideAll = (self.passcodeActive || ([self isUnlockSuppressed] && !self.isCurtainUnlocking));
    self.lockContainer.hidden = hideAll;
    if (hideAll) {
        self.cardView.hidden = YES;
        self.expandedOverlay.hidden = YES;
        self.notifHeaderBar.hidden = YES;
    } else {
        self.cardView.hidden = !self.cardVisible;
        self.expandedOverlay.hidden = !self.isExpanded;
        self.widgetsRowView.alpha = self.isExpanded ? 0.0f : 1.0f;
        self.notifHeaderBar.hidden = (!self.notificationsActive || self.isExpanded);
    }
}

#pragma mark - Notification List Discovery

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
        if (sub == self.lockContainer || sub == self.expandedOverlay) continue;
        NSString *clsName = NSStringFromClass([sub class]);
        if (clsName && [clsName rangeOfString:@"BulletinList" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            return sub;
        }
    }
    return nil;
}

- (UIView *)findFloatingAlertViewInView:(UIView *)root excludingTable:(UITableView *)tv depth:(int)depth {
    if (!root || depth > 3) return nil;
    if (tv && (root == tv || [root isDescendantOfView:tv])) return nil;
    NSString *cls = NSStringFromClass([root class]);
    if (cls && ([cls rangeOfString:@"Floating" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                [cls rangeOfString:@"FirstAlert" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
        return root;
    }
    if (depth > 0 && [root isKindOfClass:[UITableViewCell class]]) {
        return root;
    }
    for (UIView *sub in root.subviews) {
        UIView *found = [self findFloatingAlertViewInView:sub excludingTable:tv depth:(depth + 1)];
        if (found) return found;
    }
    return nil;
}

- (BOOL)hasVisibleNotificationsInAwayView:(SBAwayView *)awayView {
    UIView *bv = [self bulletinListViewInAwayView:awayView];
    if (!bv || bv.hidden || bv.superview == nil) return NO;
    UITableView *tv = [self findTableViewInView:bv depth:0];
    UIView *floating = [self findFloatingAlertViewInView:bv excludingTable:tv depth:0];
    if (floating && !floating.hidden && floating.bounds.size.height > 10.0f) {
        return YES;
    }
    if (tv) {
        NSInteger totalRows = 0;
        NSInteger sections = [tv numberOfSections];
        for (NSInteger s = 0; s < sections; s++) {
            totalRows += [tv numberOfRowsInSection:s];
        }
        return (totalRows > 0);
    }
    if (!self.isExpanded && bv.alpha <= 0.05f) return NO;
    return (bv.bounds.size.height > 10.0f);
}

- (CGFloat)notificationRestTopYForBounds:(CGRect)bounds {
    CGFloat h = bounds.size.height;
    BOOL tall = (h >= 520.0f);
    CGFloat widgetsBottom = tall ? 210.0f : 186.0f;
    if (self.cardVisible && !self.isExpanded && ![self isUnlockSuppressed]) {
        CGFloat cardH = 142.0f;
        return floorf((float)(widgetsBottom + 2.0f + cardH + 28.0f));
    }
    return floorf((float)(widgetsBottom + 32.0f));
}

- (CGRect)bulletinZoneRectForBounds:(CGRect)bounds {
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;
    CGFloat bottomButtonsTop = h - 74.0f;
    // Full scrollable iOS 18 notification viewport from below Status Bar to right above Flashlight/Camera!
    CGFloat topY = 22.0f;
    CGFloat availH = MAX(140.0f, bottomButtonsTop - topY);
    return CGRectMake(0.0f, topY, w, floorf((float)availH));
}

- (void)enforceBulletinTableLayoutInView:(UIView *)bv {
    if (!bv || !self.awayView || self.isExpanded || self.passcodeActive || [self isUnlockSuppressed]) return;
    if (self.isEnforcingBulletinLayout || !CGAffineTransformIsIdentity(bv.transform)) return;
    self.isEnforcingBulletinLayout = YES;

    CGRect bounds = self.awayView.bounds;
    if (bounds.size.width < 100.0f || bounds.size.height < 100.0f) {
        bounds = [UIScreen mainScreen].bounds;
    }
    CGRect targetBV = [self bulletinZoneRectForBounds:bounds];
    CGFloat restTopY = [self notificationRestTopYForBounds:bounds];
    CGFloat desiredLocalTop = MAX(0.0f, restTopY - targetBV.origin.y);

    UITableView *tv = [self findTableViewInView:bv depth:0];

    // 1. Closed-loop check for any floating 1st notification view OUTSIDE UITableView:
    //    Measure its actual screen Y in awayView and shift its direct container inside bv
    //    so its visual top lands dead-on at restTopY (below Widgets / Music Card & header)!
    UIView *floating = [self findFloatingAlertViewInView:bv excludingTable:tv depth:0];
    if (floating && !floating.hidden && floating.alpha > 0.05f && CGAffineTransformIsIdentity(floating.transform)) {
        UIView *topFloating = floating;
        while (topFloating.superview && topFloating.superview != bv) {
            topFloating = topFloating.superview;
        }
        if (topFloating && topFloating != tv && (!tv || ![tv isDescendantOfView:topFloating]) &&
            CGAffineTransformIsIdentity(topFloating.transform)) {
            CGFloat floatH = MAX(64.0f, MIN(74.0f, floating.bounds.size.height));
            topFloating.clipsToBounds = NO;
            if (fabsf((float)(topFloating.frame.origin.y - desiredLocalTop)) > 1.0f ||
                fabsf((float)(topFloating.frame.size.width - targetBV.size.width)) > 1.0f ||
                fabsf((float)(topFloating.frame.size.height - floatH)) > 1.0f) {
                topFloating.frame = CGRectMake(0.0f, desiredLocalTop, targetBV.size.width, floatH);
            }
            if (floating != topFloating) {
                CGRect innerRect = CGRectMake(0.0f, 0.0f, targetBV.size.width, floatH);
                if (!CGRectEqualToRect(floating.frame, innerRect)) {
                    floating.frame = innerRect;
                }
            }
        }
    }

    if (!tv) {
        self.isEnforcingBulletinLayout = NO;
        return;
    }
    [self observeBulletinTable:tv];
    // iOS 6 disables UITableView scrolling when only 1 notification is present —
    // force scrolling ON so even the 1st notification can be swiped up smoothly!
    if (!tv.scrollEnabled) tv.scrollEnabled = YES;
    if (!tv.alwaysBounceVertical) tv.alwaysBounceVertical = YES;
    if (!tv.bounces) tv.bounces = YES;

    // 2. Collapse stock iOS 6 spacer tableHeaderView / tableFooterView height to 0pt
    //    so Row 0 never sits ~320pt below "Trung tâm thông báo"!
    BOOL collapsedHeader = NO;
    if (tv.tableHeaderView) {
        UIView *hdr = tv.tableHeaderView;
        hdr.hidden = YES;
        hdr.alpha = 0.0f;
        if (hdr.frame.size.height > 0.5f) {
            CGRect hf = hdr.frame;
            hf.size.height = 0.0f;
            hdr.frame = hf;
            tv.tableHeaderView = hdr;
            collapsedHeader = YES;
        }
    }
    if (tv.tableFooterView) {
        UIView *ftr = tv.tableFooterView;
        ftr.hidden = YES;
        ftr.alpha = 0.0f;
        if (ftr.frame.size.height > 0.5f) {
            CGRect ff = ftr.frame;
            ff.size.height = 0.0f;
            ftr.frame = ff;
            tv.tableFooterView = ftr;
        }
    }
    tv.sectionHeaderHeight = 0.0f;
    tv.sectionFooterHeight = 0.0f;
    if (collapsedHeader) {
        [tv layoutIfNeeded];
    }

    // 3. Closed-loop measurement of Row 0 inside UITableView:
    //    Also check the actual rendered visual Y of Row 0 (e.g. SBAwayBulletinFloatingCell
    //    centered vertically at ~177pt by iOS 6 when the 1st message arrives fresh!).
    CGFloat row0Y = 0.0f;
    if ([tv numberOfSections] > 0 && [tv numberOfRowsInSection:0] > 0) {
        NSIndexPath *ip0 = [NSIndexPath indexPathForRow:0 inSection:0];
        CGRect r0 = [tv rectForRowAtIndexPath:ip0];
        if (isfinite(r0.origin.y) && r0.origin.y > 0.0f && r0.origin.y <= 20.0f) {
            row0Y = r0.origin.y;
        }
    }

    CGFloat restOffsetY = row0Y - desiredLocalTop;
    CGFloat targetInsetTop = MAX(0.0f, -restOffsetY);
    CGFloat targetInsetBot = 240.0f;

    BOOL isUserScrolling = (tv.isTracking || tv.isDragging || tv.isDecelerating);
    BOOL shouldHoldAtRest = (!self.userHasScrolledNotifs || self.notifScrollOffset <= 8.0f);

    if (fabsf((float)(tv.contentInset.top - targetInsetTop)) > 1.0f ||
        fabsf((float)(tv.contentInset.bottom - targetInsetBot)) > 1.0f) {
        tv.contentInset = UIEdgeInsetsMake(targetInsetTop, 0.0f, targetInsetBot, 0.0f);
    }
    if (!isUserScrolling && shouldHoldAtRest && fabsf((float)(tv.contentOffset.y - restOffsetY)) > 1.5f) {
        tv.contentOffset = CGPointMake(0.0f, restOffsetY);
    }

    // 4. Final closed-loop visual verification: if Row 0 cell (e.g. SBAwayBulletinFloatingCell)
    //    still renders above/below restTopY in awayView (like iOS 6 centering the 1st message!),
    //    shift tv's contentInset/contentOffset by the exact visual delta so it lands dead-on at restTopY!
    if (!isUserScrolling && shouldHoldAtRest && [tv numberOfSections] > 0 && [tv numberOfRowsInSection:0] > 0) {
        UITableViewCell *cell0 = [tv cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
        if (cell0 && !cell0.hidden && cell0.superview) {
            CGRect visInAway = [self.awayView convertRect:cell0.bounds fromView:cell0];
            CGFloat errY = visInAway.origin.y - restTopY;
            if (fabsf((float)errY) > 2.0f && fabsf((float)errY) < 260.0f) {
                CGFloat correctedOffsetY = tv.contentOffset.y + errY;
                CGFloat neededInsetTop = MAX(targetInsetTop, -correctedOffsetY);
                if (fabsf((float)(tv.contentInset.top - neededInsetTop)) > 1.0f) {
                    tv.contentInset = UIEdgeInsetsMake(neededInsetTop, 0.0f, targetInsetBot, 0.0f);
                }
                tv.contentOffset = CGPointMake(0.0f, correctedOffsetY);
                restOffsetY = correctedOffsetY;
            }
        }
    }

    self.bulletinRestOffsetY = restOffsetY;
    self.isEnforcingBulletinLayout = NO;
}

- (void)detachBulletinTableObserver {
    if (self.observedBulletinTable) {
        @try {
            [self.observedBulletinTable removeObserver:self forKeyPath:@"contentOffset"];
        } @catch (NSException *e) {
        }
        self.observedBulletinTable = nil;
    }
}

- (void)observeBulletinTable:(UITableView *)tv {
    if (self.observedBulletinTable == tv) return;
    [self detachBulletinTableObserver];
    if (tv) {
        self.observedBulletinTable = tv;
        @try {
            [tv addObserver:self forKeyPath:@"contentOffset" options:NSKeyValueObservingOptionNew context:NULL];
        } @catch (NSException *e) {
            self.observedBulletinTable = nil;
        }
    }
}

- (void)setNotifScrollPerformanceMode:(BOOL)active {
    if (active) {
        if (!self.isNotifScrollRasterized) {
            self.isNotifScrollRasterized = YES;
            // Pause 6-bar waveform animation & rasterize heavy glass/shadow layers into flat GPU sprites
            // for silky 60fps scrolling on iPhone 4S PowerVR SGX543!
            [self.cardView.waveformView setAnimating:NO];
            CGFloat sc = [UIScreen mainScreen].scale;
            if (self.cardView) {
                self.cardView.layer.rasterizationScale = sc;
                self.cardView.layer.shouldRasterize = YES;
            }
            if (self.clockHeaderView) {
                self.clockHeaderView.layer.rasterizationScale = sc;
                self.clockHeaderView.layer.shouldRasterize = YES;
            }
            if (self.widgetsRowView) {
                self.widgetsRowView.layer.rasterizationScale = sc;
                self.widgetsRowView.layer.shouldRasterize = YES;
            }
        }
        [self.notifScrollIdleTimer invalidate];
        self.notifScrollIdleTimer = [NSTimer scheduledTimerWithTimeInterval:0.22
                                                                     target:self
                                                                   selector:@selector(onNotifScrollIdleTimerFired)
                                                                   userInfo:nil
                                                                    repeats:NO];
    } else {
        [self.notifScrollIdleTimer invalidate];
        self.notifScrollIdleTimer = nil;
        if (self.isNotifScrollRasterized) {
            self.isNotifScrollRasterized = NO;
            if (self.cardView) self.cardView.layer.shouldRasterize = NO;
            if (self.clockHeaderView) self.clockHeaderView.layer.shouldRasterize = NO;
            if (self.widgetsRowView) self.widgetsRowView.layer.shouldRasterize = NO;
            if (self.cardVisible && self.isScreenAwake && self.cardView && self.cardView.isPlaying &&
                !self.cardView.hidden && self.cardView.alpha > 0.15f && !self.isExpanded) {
                [self.cardView.waveformView setAnimating:YES];
            }
        }
    }
}

- (void)onNotifScrollIdleTimerFired {
    self.notifScrollIdleTimer = nil;
    UITableView *tv = self.observedBulletinTable;
    if (tv && (tv.isTracking || tv.isDragging || tv.isDecelerating)) {
        self.notifScrollIdleTimer = [NSTimer scheduledTimerWithTimeInterval:0.20
                                                                     target:self
                                                                   selector:@selector(onNotifScrollIdleTimerFired)
                                                                   userInfo:nil
                                                                    repeats:NO];
        return;
    }
    [self setNotifScrollPerformanceMode:NO];
}

- (void)applyNotificationScrollOffset:(CGFloat)scrollDelta {
    if (!self.lockContainer || self.isExpanded || self.passcodeActive || self.isCurtainUnlocking) return;
    if (!CGAffineTransformIsIdentity(self.lockContainer.transform)) return;

    CGFloat dy = MAX(0.0f, MIN(420.0f, scrollDelta));
    self.notifScrollOffset = dy;
    CGAffineTransform shift = (dy > 0.5f) ? CGAffineTransformMakeTranslation(0.0f, -dy) : CGAffineTransformIdentity;

    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    self.clockHeaderView.transform = shift;
    self.clockHeaderView.alpha = (dy <= 10.0f) ? 1.0f : MAX(0.0f, MIN(1.0f, 1.0f - (dy - 10.0f) / 95.0f));

    self.widgetsRowView.transform = shift;
    self.widgetsRowView.alpha = self.isExpanded ? 0.0f : ((dy <= 45.0f) ? 1.0f : MAX(0.0f, MIN(1.0f, 1.0f - (dy - 45.0f) / 90.0f)));

    if (self.cardVisible && !self.cardView.hidden) {
        self.cardView.transform = shift;
        CGFloat cardAlpha = (dy <= 175.0f) ? 1.0f : MAX(0.0f, MIN(1.0f, 1.0f - (dy - 175.0f) / 115.0f));
        self.cardView.alpha = cardAlpha;
        self.cardView.userInteractionEnabled = (cardAlpha > 0.25f);
    }

    if (self.notifHeaderBar && !self.notifHeaderBar.hidden) {
        self.notifHeaderBar.transform = shift;
        CGFloat curY = self.notifHeaderBar.frame.origin.y;
        CGFloat hdrAlpha = (curY >= 24.0f) ? 1.0f : MAX(0.0f, MIN(1.0f, (curY - 4.0f) / 20.0f));
        self.notifHeaderBar.alpha = hdrAlpha;
        self.notifHeaderBar.userInteractionEnabled = (hdrAlpha > 0.25f);
    }

    [CATransaction commit];
}

- (void)resetNotificationScrollAnimated:(BOOL)animated {
    self.notifScrollOffset = 0.0f;
    self.userHasScrolledNotifs = NO;
    [self setNotifScrollPerformanceMode:NO];
    void (^applyReset)(void) = ^{
        self.clockHeaderView.transform = CGAffineTransformIdentity;
        self.clockHeaderView.alpha = 1.0f;
        self.widgetsRowView.transform = CGAffineTransformIdentity;
        self.widgetsRowView.alpha = self.isExpanded ? 0.0f : 1.0f;
        if (self.cardVisible) {
            self.cardView.transform = CGAffineTransformIdentity;
            self.cardView.alpha = 1.0f;
            self.cardView.userInteractionEnabled = YES;
        }
        if (self.notifHeaderBar) {
            self.notifHeaderBar.transform = CGAffineTransformIdentity;
            self.notifHeaderBar.alpha = 1.0f;
            self.notifHeaderBar.userInteractionEnabled = YES;
        }
    };
    if (animated) {
        LM18FluidAnimate(0.28, applyReset, nil);
    } else {
        applyReset();
    }
    if (self.observedBulletinTable) {
        CGFloat targetY = self.bulletinRestOffsetY;
        if (fabsf((float)(self.observedBulletinTable.contentOffset.y - targetY)) > 1.0f) {
            [self.observedBulletinTable setContentOffset:CGPointMake(0.0f, targetY) animated:animated];
        }
    }
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if (object == self.observedBulletinTable && [keyPath isEqualToString:@"contentOffset"]) {
        if (self.inBulletinOrigLayout || self.isEnforcingBulletinLayout) return;
        UITableView *tv = (UITableView *)object;
        BOOL isUserTouching = (tv.isTracking || tv.isDragging);
        if (isUserTouching || tv.isDecelerating) {
            if (isUserTouching) self.userHasScrolledNotifs = YES;
            [self setNotifScrollPerformanceMode:YES];
        }
        // Ignore programmatic iOS 6 auto-scrolls (e.g. scrollToRowAtIndexPath: when music starts
        // or a new bulletin arrives) so Clock/Widgets/Music Card never jump off-screen on their own!
        if (!self.userHasScrolledNotifs && !isUserTouching && !tv.isDecelerating) {
            if (fabsf((float)(tv.contentOffset.y - self.bulletinRestOffsetY)) > 1.5f) {
                self.isEnforcingBulletinLayout = YES;
                tv.contentOffset = CGPointMake(0.0f, self.bulletinRestOffsetY);
                self.isEnforcingBulletinLayout = NO;
            }
            [self applyNotificationScrollOffset:0.0f];
            return;
        }
        CGFloat dy = MAX(0.0f, tv.contentOffset.y - self.bulletinRestOffsetY);
        if (dy <= 1.5f && !isUserTouching) {
            self.userHasScrolledNotifs = NO;
        }
        [self applyNotificationScrollOffset:dy];
    }
}

- (CGRect)adjustedFrameForBulletinListView:(UIView *)bulletinView proposedFrame:(CGRect)frame {
    if (self.passcodeActive || [self isUnlockSuppressed]) return frame;
    CGRect sb = (self.awayView && self.awayView.bounds.size.width >= 100.0f) ? self.awayView.bounds : [UIScreen mainScreen].bounds;
    return [self bulletinZoneRectForBounds:sb];
}

- (void)handleBulletinLayoutChanged {
    if (!self.awayView || [self isUnlockSuppressed] || self.isAdjustingLayout) return;
    [self layoutForAwayView:self.awayView];
    __weak LM18LockController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.08 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        LM18LockController *ss = weakSelf;
        if (ss && ss.awayView && ![ss isUnlockSuppressed] && !ss.isAdjustingLayout) {
            [ss layoutForAwayView:ss.awayView];
        }
    });
}

- (void)handleNewNotificationOrAlert {
    if (self.isExpanded) {
        [self setExpanded:NO animated:YES];
    }
    self.userHasScrolledNotifs = NO;
    self.notifScrollOffset = 0.0f;
    [self handleBulletinLayoutChanged];
    // Re-enforce after iOS 6 finishes animating a fresh 1st floating notification onto Lock Screen
    __weak LM18LockController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.26 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        LM18LockController *ss = weakSelf;
        if (ss && ss.awayView && !ss.isExpanded && ![ss isUnlockSuppressed]) {
            [ss layoutForAwayView:ss.awayView];
        }
    });
}

#pragma mark - View Creation, Layout & Z-Order (60fps Single Container)

static UIImage *LM18ClearXIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(12.0f, 12.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor colorWithWhite:1.0f alpha:0.92f] setStroke];
    CGContextSetLineWidth(ctx, 1.8f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextMoveToPoint(ctx, 2.5f, 2.5f);
    CGContextAddLineToPoint(ctx, 9.5f, 9.5f);
    CGContextMoveToPoint(ctx, 9.5f, 2.5f);
    CGContextAddLineToPoint(ctx, 2.5f, 9.5f);
    CGContextStrokePath(ctx);
    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (UIButton *)makeBottomCircleButtonWithImage:(UIImage *)img holdAction:(SEL)holdAction {
    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
    btn.backgroundColor = [UIColor colorWithRed:0.08f green:0.08f blue:0.11f alpha:0.44f];
    btn.layer.cornerRadius = 21.0f;
    btn.showsTouchWhenHighlighted = NO;
    btn.adjustsImageWhenHighlighted = NO;
    [btn setImage:img forState:UIControlStateNormal];
    [btn addTarget:self action:@selector(onCircleBtnDown:) forControlEvents:UIControlEventTouchDown];
    [btn addTarget:self action:@selector(onCircleBtnUp:) forControlEvents:(UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel)];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:holdAction];
    lp.minimumPressDuration = 0.30;
    lp.allowableMovement = 20.0f;
    lp.cancelsTouchesInView = NO;
    [btn addGestureRecognizer:lp];
    return btn;
}

- (void)ensureViewsInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    if (self.awayView != awayView) {
        [self detachBulletinTableObserver];
        [self.lockContainer removeFromSuperview];
        [self.expandedOverlay removeFromSuperview];
        if (self.unlockPan && self.unlockPan.view) {
            [self.unlockPan.view removeGestureRecognizer:self.unlockPan];
        }
        self.awayView = awayView;
        self.isExpanded = NO;
    }

    CGRect sb = awayView.bounds;
    if (sb.size.width < 100.0f) sb = [UIScreen mainScreen].bounds;

    if (!self.expandedOverlay) {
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
        self.expandedArtShadow.layer.shadowOpacity = 0.42f;
        self.expandedArtShadow.layer.shadowRadius = 16.0f;
        self.expandedArtShadow.layer.shadowOffset = CGSizeMake(0.0f, 8.0f);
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

    if (!self.lockContainer) {
        self.lockContainer = [[LM18PassThroughContainer alloc] initWithFrame:sb];
        self.lockContainer.backgroundColor = [UIColor clearColor];

        self.clockHeaderView = [[LM18ClockHeaderView alloc] initWithFrame:CGRectMake(0.0f, 24.0f, sb.size.width, 106.0f)];
        [self.lockContainer addSubview:self.clockHeaderView];

        self.widgetsRowView = [[LM18WidgetsRowView alloc] initWithFrame:CGRectMake(0.0f, 136.0f, sb.size.width, 44.0f)];
        [self.lockContainer addSubview:self.widgetsRowView];

        self.cardView = [[LM18NowPlayingCardView alloc] initWithFrame:CGRectMake(10.0f, 258.0f, sb.size.width - 20.0f, 142.0f)];
        self.cardView.delegate = self;
        self.cardView.alpha = 0.0f;
        self.cardView.hidden = YES;
        [self.lockContainer addSubview:self.cardView];

        // iOS 18 Notification Center Header ("Trung tâm thông báo" + circular Clear All X button)
        self.notifHeaderBar = [[LM18PassThroughContainer alloc] initWithFrame:CGRectMake(0.0f, 200.0f, sb.size.width, 28.0f)];
        self.notifHeaderBar.backgroundColor = [UIColor clearColor];
        self.notifHeaderBar.hidden = YES;
        [self.lockContainer addSubview:self.notifHeaderBar];

        self.notifHeaderLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.notifHeaderLabel.backgroundColor = [UIColor clearColor];
        self.notifHeaderLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.96f];
        self.notifHeaderLabel.shadowColor = [UIColor colorWithWhite:0.0f alpha:0.28f];
        self.notifHeaderLabel.shadowOffset = CGSizeMake(0.0f, 1.0f);
        self.notifHeaderLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:16.5f];
        if (!self.notifHeaderLabel.font) self.notifHeaderLabel.font = [UIFont boldSystemFontOfSize:16.5f];
        self.notifHeaderLabel.text = LM18IsVietnamese() ? @"Trung t\u00e2m th\u00f4ng b\u00e1o" : @"Notification Center";
        self.notifHeaderLabel.userInteractionEnabled = NO;
        [self.notifHeaderBar addSubview:self.notifHeaderLabel];

        self.notifClearButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.notifClearButton.backgroundColor = [UIColor colorWithRed:0.08f green:0.08f blue:0.11f alpha:0.46f];
        self.notifClearButton.layer.cornerRadius = 13.0f;
        self.notifClearButton.showsTouchWhenHighlighted = NO;
        [self.notifClearButton setImage:LM18ClearXIconImage() forState:UIControlStateNormal];
        [self.notifClearButton addTarget:self action:@selector(onClearAllNotificationsTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.notifHeaderBar addSubview:self.notifClearButton];

        self.flashlightButton = [self makeBottomCircleButtonWithImage:LM18FlashlightIconImage([UIColor whiteColor]) holdAction:@selector(onFlashlightHeld:)];
        [self.lockContainer addSubview:self.flashlightButton];

        self.cameraButton = [self makeBottomCircleButtonWithImage:LM18CameraIconImage() holdAction:@selector(onCameraHeld:)];
        [self.lockContainer addSubview:self.cameraButton];

        self.homeBarPill = [[UIView alloc] initWithFrame:CGRectZero];
        self.homeBarPill.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.88f];
        self.homeBarPill.layer.cornerRadius = 2.0f;
        self.homeBarPill.userInteractionEnabled = NO;
        [self.lockContainer addSubview:self.homeBarPill];
    }

    if (self.expandedOverlay.superview != awayView) [awayView addSubview:self.expandedOverlay];
    if (self.lockContainer.superview != awayView) [awayView addSubview:self.lockContainer];

    if (!self.unlockPan) {
        self.unlockPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onUnlockPan:)];
        self.unlockPan.delegate = self;
        self.unlockPan.cancelsTouchesInView = NO;
    }
    if (self.unlockPan.view != awayView) {
        [awayView addGestureRecognizer:self.unlockPan];
    }
}

- (NSArray *)notificationViewsInAwayView:(SBAwayView *)awayView {
    if (!awayView) return nil;
    NSMutableArray *list = [NSMutableArray array];
    for (UIView *sub in awayView.subviews) {
        if (sub == self.lockContainer || sub == self.expandedOverlay) continue;
        if ([self isPasscodeView:sub] || [self isStockClutterView:sub]) continue;
        NSString *clsName = NSStringFromClass([sub class]);
        if (clsName &&
            ([clsName rangeOfString:@"Bulletin" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [clsName rangeOfString:@"Alert" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [clsName rangeOfString:@"Notification" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
            [list addObject:sub];
        }
    }
    return list;
}

- (UIView *)statusBarViewForUnlockAnim {
    UIApplication *app = [UIApplication sharedApplication];
    if (!app) return nil;
    @try {
        id sb = [app valueForKey:@"_statusBar"];
        if ([sb isKindOfClass:[UIView class]]) return (UIView *)sb;
    } @catch (NSException *e) {
    }
    @try {
        id sbw = [app valueForKey:@"_statusBarWindow"];
        if ([sbw isKindOfClass:[UIView class]]) return (UIView *)sbw;
    } @catch (NSException *e) {
    }
    return nil;
}

- (void)resetStatusBarTransformAnimated:(BOOL)animated {
    UIView *sbv = [self statusBarViewForUnlockAnim];
    if (!sbv) return;
    if (!animated) {
        sbv.transform = CGAffineTransformIdentity;
        sbv.alpha = 1.0f;
        return;
    }
    sbv.transform = CGAffineTransformIdentity;
    sbv.alpha = 0.0f;
    [UIView animateWithDuration:0.26
                          delay:0.0
                        options:(UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        sbv.alpha = 1.0f;
    } completion:nil];
}

- (void)resetNotificationViewsTransforms {
    NSArray *nViews = [self notificationViewsInAwayView:self.awayView];
    for (UIView *nv in nViews) {
        nv.transform = CGAffineTransformIdentity;
        nv.alpha = self.isExpanded ? 0.0f : 1.0f;
        nv.userInteractionEnabled = !self.isExpanded;
    }
    [self resetStatusBarTransformAnimated:NO];
}

- (CGRect)targetCardFrameForBounds:(CGRect)bounds hasNotifs:(BOOL)hasNotifs expanded:(BOOL)expanded {
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;
    BOOL tall = (h >= 520.0f);
    CGFloat widgetsY = tall ? 158.0f : 134.0f;
    CGFloat widgetsH = 52.0f;
    CGFloat btnD = 42.0f;
    CGFloat btnY = h - btnD - 32.0f;
    CGFloat cardH = 142.0f;
    CGFloat cardW = w - 20.0f;
    CGFloat cardX = 10.0f;
    CGFloat lowCardY = floorf((float)(btnY - 14.0f - cardH));
    CGFloat cardY = lowCardY;
    if (hasNotifs && !expanded) {
        cardY = floorf((float)(widgetsY + widgetsH + 2.0f));
    }
    return CGRectMake(cardX, cardY, cardW, cardH);
}

- (void)ensureProperZOrderInAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    NSArray *subs = awayView.subviews;
    NSArray *nViews = [self notificationViewsInAwayView:awayView];
    UIView *topNotif = nil;
    NSUInteger maxNotifIdx = NSNotFound;
    for (UIView *nv in nViews) {
        NSUInteger idx = [subs indexOfObject:nv];
        if (idx != NSNotFound && (maxNotifIdx == NSNotFound || idx > maxNotifIdx)) {
            maxNotifIdx = idx;
            topNotif = nv;
        }
    }

    if (topNotif && self.expandedOverlay && self.expandedOverlay.superview == awayView) {
        NSUInteger expIdx = [subs indexOfObject:self.expandedOverlay];
        if (expIdx != NSNotFound && expIdx < maxNotifIdx) {
            [awayView insertSubview:self.expandedOverlay aboveSubview:topNotif];
            subs = awayView.subviews;
        }
    }

    if (self.lockContainer && self.lockContainer.superview == awayView) {
        NSUInteger lockIdx = [subs indexOfObject:self.lockContainer];
        NSUInteger expIdx = (self.expandedOverlay && self.expandedOverlay.superview == awayView)
            ? [subs indexOfObject:self.expandedOverlay] : NSNotFound;
        NSUInteger topNotifIdx = topNotif ? [subs indexOfObject:topNotif] : NSNotFound;

        UIView *anchor = nil;
        NSUInteger anchorIdx = NSNotFound;
        if (expIdx != NSNotFound) {
            anchor = self.expandedOverlay;
            anchorIdx = expIdx;
        }
        if (topNotifIdx != NSNotFound && (anchorIdx == NSNotFound || topNotifIdx > anchorIdx)) {
            anchor = topNotif;
            anchorIdx = topNotifIdx;
        }
        if (anchor && lockIdx != NSNotFound && lockIdx < anchorIdx) {
            [awayView insertSubview:self.lockContainer aboveSubview:anchor];
            subs = awayView.subviews;
        }
    }

    for (UIView *sub in subs) {
        if ([self isPasscodeView:sub] && sub != [subs lastObject]) {
            [awayView bringSubviewToFront:sub];
            break;
        }
    }
}

- (void)attachToAwayView:(SBAwayView *)awayView {
    if (!awayView) return;
    gLM18OpeningNotification = NO;
    self.unlockSuppressUntil = 0.0;
    self.isCurtainUnlocking = NO;
    self.passcodeActive = NO;
    [self ensureViewsInAwayView:awayView];
    self.lockContainer.transform = CGAffineTransformIdentity;
    self.lockContainer.alpha = 1.0f;
    self.cardView.userInteractionEnabled = YES;
    self.widgetsRowView.alpha = self.isExpanded ? 0.0f : 1.0f;
    self.homeBarPill.transform = CGAffineTransformIdentity;
    if (self.expandedOverlay) {
        self.expandedOverlay.transform = CGAffineTransformIdentity;
        self.expandedArtShadow.transform = CGAffineTransformIdentity;
        self.expandedArtShadow.alpha = 1.0f;
        self.expandedBackdropView.alpha = 1.0f;
        self.expandedDimView.alpha = 1.0f;
    }
    [self resetNotificationViewsTransforms];
    [self resetNotificationScrollAnimated:NO];
    [self hideStockClutterInAwayView:awayView];
    [self updateOwnViewsVisibility];
    [self.clockHeaderView updateClockAndDate];
    [self.widgetsRowView refreshWidgets];
    [self layoutForAwayView:awayView];
    [self refreshNowPlayingAnimated:NO];
    [self startClockTimer];
}

- (void)scheduleRestorePersistentBulletins {
    if (!gLM18PersistentBulletins || gLM18PersistentBulletins.count == 0) return;
    if (!self.isScreenAwake) return;
    if (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt < 0.40) return;
    // Restore immediately & silently while screen is lighting up (no pop-in flash, no sound!)
    [self restorePersistentBulletinsIfNeeded];
    __weak LM18LockController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        LM18LockController *ss = weakSelf;
        if (ss && ss.awayView && ss.isScreenAwake && !gLM18ScreenWasFullyOff &&
            (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt >= 0.40) &&
            !ss.passcodeActive && ![ss isUnlockSuppressed]) {
            [ss restorePersistentBulletinsIfNeeded];
        }
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        LM18LockController *ss = weakSelf;
        if (ss && ss.awayView && ss.isScreenAwake && !gLM18ScreenWasFullyOff &&
            (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt >= 0.40) &&
            !ss.passcodeActive && ![ss isUnlockSuppressed]) {
            [ss restorePersistentBulletinsIfNeeded];
        }
    });
}

- (void)restorePersistentBulletinsIfNeeded {
    if (!gLM18PersistentBulletins || gLM18PersistentBulletins.count == 0) return;
    if (!self.awayView || !self.isScreenAwake || gLM18ScreenWasFullyOff ||
        (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt < 0.40) ||
        self.passcodeActive || [self isUnlockSuppressed]) return;
    SBAwayBulletinListController *blc = LM18ResolveAwayBulletinListController(self.awayView);
    if (!blc || ![blc respondsToSelector:@selector(observer:addBulletin:forFeed:)]) return;

    NSMutableSet *existingKeys = [NSMutableSet set];
    @try {
        id items = [blc valueForKey:@"_listItems"];
        if ([items isKindOfClass:[NSArray class]]) {
            for (id item in (NSArray *)items) {
                if ([item respondsToSelector:@selector(bulletins)]) {
                    NSArray *bs = [(LM18BulletinItemStub *)item bulletins];
                    if ([bs isKindOfClass:[NSArray class]]) {
                        for (id b in bs) {
                            NSString *k = LM18BulletinKey(b);
                            if (k.length > 0) [existingKeys addObject:k];
                        }
                    }
                }
                if ([item respondsToSelector:@selector(activeBulletin)]) {
                    id ab = [(LM18BulletinItemStub *)item activeBulletin];
                    NSString *k = LM18BulletinKey(ab);
                    if (k.length > 0) [existingKeys addObject:k];
                }
            }
        }
    } @catch (NSException *e) {
    }

    id obs = nil;
    @try {
        obs = [blc valueForKey:@"_observer"];
    } @catch (NSException *e) {
    }

    NSArray *snapshot = [NSArray arrayWithArray:gLM18PersistentBulletins];
    BOOL addedAny = NO;
    BOOL prevAnims = [UIView areAnimationsEnabled];
    [UIView setAnimationsEnabled:NO];
    gLM18ReplayingPersistent = YES;
    for (NSDictionary *entry in snapshot) {
        NSString *key = [entry objectForKey:@"key"];
        id b = [entry objectForKey:@"bulletin"];
        NSNumber *feedNum = [entry objectForKey:@"feed"];
        unsigned feed = feedNum ? [feedNum unsignedIntValue] : 8;
        if (!b || (key.length > 0 && [existingKeys containsObject:key])) continue;
        @try {
            [blc observer:obs addBulletin:b forFeed:feed];
            if (key.length > 0) [existingKeys addObject:key];
            addedAny = YES;
        } @catch (NSException *e) {
        }
    }
    gLM18ReplayingPersistent = NO;
    [UIView setAnimationsEnabled:prevAnims];

    // Ensure SBAwayView actually shows SBAwayBulletinListView immediately on Wake #1
    // (on iOS 6, a freshly-created SBAwayView keeps bulletinView hidden/detached until showBulletinView runs!)
    BOOL hasItemsNow = (addedAny || existingKeys.count > 0);
    if (hasItemsNow) {
        self.userHasScrolledNotifs = NO;
        self.notifScrollOffset = 0.0f;
        if ([self.awayView respondsToSelector:@selector(showBulletinView)]) {
            @try {
                [self.awayView showBulletinView];
            } @catch (NSException *e) {
            }
        }
        UIView *bv = [self bulletinListViewInAwayView:self.awayView];
        if (!bv && [self.awayView respondsToSelector:@selector(bulletinView)]) {
            id v = [self.awayView bulletinView];
            if ([v isKindOfClass:[UIView class]]) bv = (UIView *)v;
        }
        if (!bv && [blc respondsToSelector:@selector(view)]) {
            id v = [blc view];
            if ([v isKindOfClass:[UIView class]]) bv = (UIView *)v;
        }
        if (!bv) {
            @try {
                id v = [blc valueForKey:@"_view"];
                if ([v isKindOfClass:[UIView class]]) bv = (UIView *)v;
            } @catch (NSException *e) {
            }
        }
        if (bv) {
            if (bv.superview != self.awayView) {
                [self.awayView addSubview:bv];
            }
            bv.hidden = NO;
            bv.alpha = 1.0f;
            bv.userInteractionEnabled = !self.isExpanded;
            UITableView *tv = [self findTableViewInView:bv depth:0];
            if (tv) [tv reloadData];
        }
        [self handleBulletinLayoutChanged];
    }
}

- (void)layoutForAwayView:(SBAwayView *)awayView {
    if (!awayView || !self.lockContainer || self.isAdjustingLayout) return;
    self.isAdjustingLayout = YES;

    CGRect bounds = awayView.bounds;
    if (bounds.size.width < 100.0f || bounds.size.height < 100.0f) {
        bounds = [UIScreen mainScreen].bounds;
    }
    CGFloat w = bounds.size.width;
    CGFloat h = bounds.size.height;
    BOOL tall = (h >= 520.0f);

    if (CGAffineTransformIsIdentity(self.lockContainer.transform)) {
        self.lockContainer.frame = bounds;
    }

    // 1. Header (Top-edge Padlock + Date + Vertically Centered iOS 18 Clock)
    CGFloat headerY = tall ? 4.0f : 2.0f;
    CGFloat headerH = tall ? 152.0f : 132.0f;
    if (CGAffineTransformIsIdentity(self.clockHeaderView.transform)) {
        self.clockHeaderView.frame = CGRectMake(0.0f, headerY, w, headerH);
    }

    // 2. Widgets Row (Clock sits dead-center between Date & Widgets, 52pt circles!)
    CGFloat widgetsY = tall ? 158.0f : 134.0f;
    CGFloat widgetsH = 52.0f;
    if (CGAffineTransformIsIdentity(self.widgetsRowView.transform)) {
        self.widgetsRowView.frame = CGRectMake(0.0f, widgetsY, w, widgetsH);
    }

    // 3. Bottom Controls (Balanced iOS 18 Flashlight + Camera + Home Bar proportions)
    CGFloat btnD = 42.0f;
    CGFloat btnInsetX = 42.0f;
    CGFloat btnY = h - btnD - 32.0f;
    if (CGAffineTransformIsIdentity(self.flashlightButton.transform)) {
        self.flashlightButton.frame = CGRectMake(btnInsetX, btnY, btnD, btnD);
        self.flashlightButton.layer.cornerRadius = btnD * 0.5f;
    }
    if (CGAffineTransformIsIdentity(self.cameraButton.transform)) {
        self.cameraButton.frame = CGRectMake(w - btnInsetX - btnD, btnY, btnD, btnD);
        self.cameraButton.layer.cornerRadius = btnD * 0.5f;
    }

    CGFloat barW = 114.0f;
    CGFloat barH = 4.0f;
    if (CGAffineTransformIsIdentity(self.homeBarPill.transform)) {
        self.homeBarPill.frame = CGRectMake(floorf((float)((w - barW) * 0.5f)), h - 12.0f, barW, barH);
    }

    // 4. Music Card
    BOOL hasNotifs = [self hasVisibleNotificationsInAwayView:awayView];
    BOOL notifStateChanged = (hasNotifs != self.notificationsActive);
    self.notificationsActive = hasNotifs;

    CGFloat cardH = 142.0f;
    CGFloat lowCardY = floorf((float)(btnY - 14.0f - cardH));
    CGRect targetCardFrame = [self targetCardFrameForBounds:bounds hasNotifs:hasNotifs expanded:self.isExpanded];
    UIImage *cardBg = (self.isExpanded && self.cachedArtBlur) ? self.cachedArtBlur : self.cachedWallpaperBlur;
    if (CGAffineTransformIsIdentity(self.cardView.transform)) {
        if (notifStateChanged && self.cardVisible && !self.cardView.hidden) {
            LM18GentleUnlockAnimate(0.44, ^{
                self.cardView.frame = targetCardFrame;
                if (cardBg) [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
            }, nil);
        } else {
            if (!CGRectEqualToRect(self.cardView.frame, targetCardFrame)) {
                self.cardView.frame = targetCardFrame;
            }
            if (cardBg) [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
        }
    } else if (cardBg) {
        [self.cardView updateBackdropImage:cardBg screenBounds:bounds];
    }

    // 5. Expanded Album Art overlay geometry
    if (self.expandedOverlay) {
        if (CGAffineTransformIsIdentity(self.expandedOverlay.transform)) {
            self.expandedOverlay.frame = bounds;
            self.expandedBackdropView.frame = bounds;
            self.expandedDimView.frame = bounds;
        }

        CGFloat artTopMin = tall ? (headerY + headerH + 4.0f) : (headerY + headerH - 10.0f);
        CGFloat spaceBetween = MAX(80.0f, lowCardY - artTopMin);
        CGFloat padV = tall ? 14.0f : 12.0f;
        CGFloat availH = MAX(86.0f, spaceBetween - padV * 2.0f);
        CGFloat artSide = floorf((float)MIN(w - 76.0f, availH));
        artSide = MAX(86.0f, MIN(220.0f, artSide));
        CGFloat artX = floorf((float)((w - artSide) * 0.5f));
        CGFloat artY = floorf((float)(artTopMin + (spaceBetween - artSide) * 0.5f));
        if (CGAffineTransformIsIdentity(self.expandedArtShadow.transform)) {
            self.expandedArtShadow.frame = CGRectMake(artX, artY, artSide, artSide);
            self.expandedArtView.frame = self.expandedArtShadow.bounds;
            self.expandedArtShadow.layer.shadowPath = [UIBezierPath bezierPathWithRoundedRect:self.expandedArtShadow.bounds cornerRadius:16.0f].CGPath;
        }
    }

    // 6. Position Bulletin List safely with full iOS 18 scrollable height & dynamic contentInset!
    UIView *bv = [self bulletinListViewInAwayView:awayView];
    CGFloat restTopY = [self notificationRestTopYForBounds:bounds];
    if (self.notifHeaderBar) {
        self.notifHeaderBar.hidden = (!hasNotifs || self.isExpanded || self.passcodeActive);
        if (CGAffineTransformIsIdentity(self.notifHeaderBar.transform)) {
            self.notifHeaderBar.frame = CGRectMake(0.0f, restTopY - 27.0f, w, 26.0f);
            self.notifHeaderLabel.frame = CGRectMake(14.0f, 1.0f, w - 62.0f, 24.0f);
            self.notifClearButton.frame = CGRectMake(w - 14.0f - 26.0f, 0.0f, 26.0f, 26.0f);
        }
    }
    if (bv && hasNotifs && !self.isExpanded && !self.passcodeActive && ![self isUnlockSuppressed] &&
        CGAffineTransformIsIdentity(bv.transform)) {
        CGRect targetBV = [self bulletinZoneRectForBounds:bounds];
        if (fabsf((float)(bv.frame.origin.y - targetBV.origin.y)) > 1.0f ||
            fabsf((float)(bv.frame.size.height - targetBV.size.height)) > 1.0f) {
            bv.frame = targetBV;
        }
        bv.clipsToBounds = YES;
        [self enforceBulletinTableLayoutInView:bv];
    } else if (!hasNotifs && self.notifScrollOffset > 0.5f) {
        [self resetNotificationScrollAnimated:YES];
    }

    // 7. Enforce clean Z-order: Notifications < Expanded Art Overlay < Lock Container < Passcode
    [self ensureProperZOrderInAwayView:awayView];

    self.isAdjustingLayout = NO;
}

- (void)captureWallpaperBackdropIfNeeded:(BOOL)force {
    if (!self.awayView) return;
    if (!force && self.cachedWallpaperBlur) return;

    [self hideStockClutterInAwayView:self.awayView];
    UIView *bv = [self bulletinListViewInAwayView:self.awayView];
    UIImage *blur = LM18BlurredLockWallpaper(self.awayView, self.lockContainer, self.expandedOverlay, bv);
    if (blur) {
        self.cachedWallpaperBlur = blur;
        CGRect sb = self.awayView.bounds;
        if (sb.size.width < 100.0f) sb = [UIScreen mainScreen].bounds;
        if (!self.isExpanded) {
            [self.cardView updateBackdropImage:blur screenBounds:sb];
        }
    }
}

#pragma mark - Modern Silent Swipe-Up Curtain Unlock + Flashlight + Camera

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    if (gestureRecognizer != self.unlockPan) return YES;
    if (self.passcodeActive || [self isUnlockSuppressed]) return NO;

    UIView *hit = touch.view;
    if (hit && ([hit isKindOfClass:[UIControl class]] || [hit isDescendantOfView:self.cardView] ||
                hit == self.flashlightButton || hit == self.cameraButton)) {
        return NO;
    }

    CGPoint pt = [touch locationInView:self.awayView];
    CGFloat h = self.awayView ? self.awayView.bounds.size.height : [UIScreen mainScreen].bounds.size.height;
    // Don't hijack taps right around Flashlight/Camera buttons
    if (CGRectContainsPoint(CGRectInset(self.flashlightButton.frame, -8.0f, -8.0f), pt)) return NO;
    if (CGRectContainsPoint(CGRectInset(self.cameraButton.frame, -8.0f, -8.0f), pt)) return NO;
    // Authentic iPhone X-18 unlock: ONLY swipe up from the bottom Home Bar zone!
    return (pt.y >= h - 66.0f);
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gestureRecognizer {
    if (gestureRecognizer != self.unlockPan) return YES;
    CGPoint vel = [self.unlockPan velocityInView:self.awayView];
    return (vel.y < -15.0f && fabsf((float)vel.y) >= fabsf((float)vel.x) * 0.8f);
}

- (BOOL)isPasscodeEnabledOnDevice {
    Class acCls = NSClassFromString(@"SBAwayController");
    if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
        SBAwayController *ac = [acCls sharedAwayControllerIfExists];
        if (ac) {
            if ([ac respondsToSelector:@selector(isPasswordProtected)] && [ac isPasswordProtected]) return YES;
            if ([ac respondsToSelector:@selector(isDeviceLockedOrBlocked)] && [ac isDeviceLockedOrBlocked]) return YES;
        }
    }
    return NO;
}

- (void)performSilentNativeUnlock {
    gLM18SuppressUnlockSound = YES;
    Class acCls = NSClassFromString(@"SBAwayController");
    SBAwayController *ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
        ? [acCls sharedAwayControllerIfExists] : nil;

    // On normal Home-Bar unlock, clear iOS 6's stock "Slide to View" unlockActionContext
    // so unlocking never auto-launches Discord/Messages when a notification is sitting on Lock Screen!
    if (!gLM18OpeningNotification && ac && [ac respondsToSelector:@selector(setUnlockActionContext:)]) {
        [ac setUnlockActionContext:nil];
    }

    if ([self isPasscodeEnabledOnDevice]) {
        // Respect Passcode security cleanly
        if (ac && [ac respondsToSelector:@selector(attemptUnlock)]) {
            [ac attemptUnlock];
        } else if (self.awayView && [self.awayView respondsToSelector:@selector(lockBar)]) {
            UIView *lb = [self.awayView lockBar];
            if (lb && [lb respondsToSelector:@selector(unlock)]) {
                [(SBAwayLockBar *)lb unlock];
            }
        }
    } else if (ac) {
        // No passcode: unlock completely silently (no iOS 6 mechanical click sound!)
        if ([ac respondsToSelector:@selector(unlockWithSound:)]) {
            [ac unlockWithSound:NO];
        } else if ([ac respondsToSelector:@selector(_unlockWithSound:isAutoUnlock:)]) {
            [ac _unlockWithSound:NO isAutoUnlock:NO];
        } else if ([ac respondsToSelector:@selector(attemptUnlock)]) {
            [ac attemptUnlock];
        }
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.50 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gLM18SuppressUnlockSound = NO;
    });
}

- (void)onUnlockPan:(UIPanGestureRecognizer *)pan {
    if (!self.awayView || self.passcodeActive || [self isUnlockSuppressed]) return;
    CGPoint tr = [pan translationInView:self.awayView];
    CGPoint vel = [pan velocityInView:self.awayView];
    CGFloat h = MAX(320.0f, self.awayView.bounds.size.height);

    if (pan.state == UIGestureRecognizerStateBegan) {
        gLM18OpeningNotification = NO;
        LM18RestartLockScreenDimTimer();
        return;
    }

    if (pan.state == UIGestureRecognizerStateChanged) {
        CGFloat dy = MAX(0.0f, -tr.y);
        CGFloat progress = MIN(1.0f, dy / (h * 0.66f));
        CGAffineTransform lift = CGAffineTransformMakeTranslation(0.0f, -dy * 0.82f);
        CGFloat fadeAlpha = MAX(0.40f, 1.0f - progress * 0.45f);

        self.lockContainer.transform = lift;
        self.lockContainer.alpha = fadeAlpha;
        if (self.isExpanded) {
            // Keep full-screen blurred backdrop pinned & gently fading (no hard horizontal cutoff!),
            // while the big album cover slides up in exact 1:1 lockstep with the Music Card & Clock!
            self.expandedArtShadow.transform = lift;
            self.expandedArtShadow.alpha = fadeAlpha;
            CGFloat bgAlpha = MAX(0.35f, 1.0f - progress * 0.55f);
            self.expandedBackdropView.alpha = bgAlpha;
            self.expandedDimView.alpha = bgAlpha;
        }
        // Move ALL notification views & top Status Bar UP smoothly in lockstep with the Lock Screen!
        // Keep notifications hidden when Expanded Album Art is active so they never flash over the cover!
        if (!self.isExpanded) {
            NSArray *nViews = [self notificationViewsInAwayView:self.awayView];
            for (UIView *nv in nViews) {
                nv.transform = lift;
                nv.alpha = fadeAlpha;
            }
        }
        UIView *sbv = [self statusBarViewForUnlockAnim];
        if (sbv) {
            sbv.transform = lift;
            sbv.alpha = fadeAlpha;
        }
        self.homeBarPill.transform = CGAffineTransformMakeScale(1.08f, 1.0f);
        return;
    }

    if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        CGFloat dy = MAX(0.0f, -tr.y);
        NSArray *nViews = [self notificationViewsInAwayView:self.awayView];
        UIView *sbv = [self statusBarViewForUnlockAnim];
        // Require a clear higher swipe up (125pt, or purposeful fast flick >= 75pt)
        BOOL shouldUnlock = (pan.state == UIGestureRecognizerStateEnded) &&
                            (dy >= 125.0f || (vel.y <= -680.0f && dy >= 75.0f));
        if (shouldUnlock) {
            BOOL hasPasscode = [self isPasscodeEnabledOnDevice];
            self.isCurtainUnlocking = YES;
            self.unlockSuppressUntil = CFAbsoluteTimeGetCurrent() + (hasPasscode ? 0.90 : 1.45);
            self.isScreenAwake = NO;
            [self stopClockTimer];
            [self updateProgressTimerRunning:NO];
            [self.cardView.waveformView setAnimating:NO];

            // Even, velvety-slow unlock glide (0.58s without passcode; crisp 0.36s into Passcode keypad)
            NSTimeInterval glideDur = hasPasscode ? 0.36 : 0.58;
            LM18GentleUnlockAnimate(glideDur, ^{
                CGAffineTransform offTop = CGAffineTransformMakeTranslation(0.0f, -h * 1.04f);
                self.lockContainer.transform = offTop;
                self.lockContainer.alpha = 0.0f;
                if (self.isExpanded) {
                    self.expandedArtShadow.transform = offTop;
                    self.expandedArtShadow.alpha = 0.0f;
                    self.expandedBackdropView.alpha = 0.0f;
                    self.expandedDimView.alpha = 0.0f;
                }
                if (!self.isExpanded) {
                    for (UIView *nv in nViews) {
                        nv.transform = offTop;
                        nv.alpha = 0.0f;
                    }
                }
                if (sbv) {
                    sbv.transform = CGAffineTransformMakeTranslation(0.0f, -64.0f);
                    sbv.alpha = 0.0f;
                }
            }, ^(BOOL finished) {
                if (!self.isCurtainUnlocking) return;
                self.isCurtainUnlocking = NO;
                self.lockContainer.hidden = YES;
                self.notifHeaderBar.hidden = YES;
                [self resetNotificationScrollAnimated:NO];
                self.lockContainer.transform = CGAffineTransformIdentity;
                self.lockContainer.alpha = 1.0f;
                self.expandedOverlay.hidden = YES;
                self.expandedOverlay.transform = CGAffineTransformIdentity;
                self.expandedOverlay.alpha = 0.0f;
                self.expandedArtShadow.transform = CGAffineTransformIdentity;
                self.expandedArtShadow.alpha = 1.0f;
                self.expandedBackdropView.alpha = 1.0f;
                self.expandedDimView.alpha = 1.0f;
                self.widgetsRowView.alpha = 1.0f;
                self.isExpanded = NO;
                [self.cardView setExpandedMode:NO animated:NO];
                for (UIView *nv in nViews) {
                    nv.transform = CGAffineTransformIdentity;
                    nv.alpha = 1.0f;
                    nv.userInteractionEnabled = YES;
                }
                // Fade Status Bar smoothly back in at top of Home Screen / Passcode!
                [self resetNotificationScrollAnimated:NO];
                [self resetStatusBarTransformAnimated:YES];
            });

            // Sync native unlock smoothly with the curtain glide
            double unlockDelay = hasPasscode ? 0.12 : 0.34;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(unlockDelay * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self performSilentNativeUnlock];
            });
        } else {
            LM18GentleUnlockAnimate(0.46, ^{
                self.lockContainer.transform = CGAffineTransformIdentity;
                self.lockContainer.alpha = 1.0f;
                self.homeBarPill.transform = CGAffineTransformIdentity;
                if (self.isExpanded) {
                    self.expandedArtShadow.transform = CGAffineTransformIdentity;
                    self.expandedArtShadow.alpha = 1.0f;
                    self.expandedBackdropView.alpha = 1.0f;
                    self.expandedDimView.alpha = 1.0f;
                }
                if (!self.isExpanded) {
                    for (UIView *nv in nViews) {
                        nv.transform = CGAffineTransformIdentity;
                        nv.alpha = 1.0f;
                    }
                }
                if (sbv) {
                    sbv.transform = CGAffineTransformIdentity;
                    sbv.alpha = 1.0f;
                }
            }, nil);
        }
    }
}

- (void)onCircleBtnDown:(UIButton *)btn {
    LM18RestartLockScreenDimTimer();
    // Signature iPhone Haptic-Touch swell while pressing & holding!
    [UIView animateWithDuration:0.26
                          delay:0.0
                        options:(UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        btn.transform = CGAffineTransformMakeScale(1.22f, 1.22f);
    } completion:nil];
}

- (void)onCircleBtnUp:(UIButton *)btn {
    LM18FluidAnimate(0.24, ^{
        btn.transform = CGAffineTransformIdentity;
    }, nil);
}

- (void)popCircleButtonFeedback:(UIButton *)btn {
    [UIView animateWithDuration:0.08
                          delay:0.0
                        options:(UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        btn.transform = CGAffineTransformMakeScale(1.30f, 1.30f);
    } completion:^(BOOL finished) {
        LM18FluidAnimate(0.24, ^{
            btn.transform = CGAffineTransformIdentity;
        }, nil);
    }];
}

- (void)setTorchEnabled:(BOOL)enabled {
    @try {
        AVCaptureDevice *device = [AVCaptureDevice defaultDeviceWithMediaType:AVMediaTypeVideo];
        if (device && [device hasTorch]) {
            NSError *err = nil;
            if ([device lockForConfiguration:&err]) {
                [device setTorchMode:(enabled ? AVCaptureTorchModeOn : AVCaptureTorchModeOff)];
                [device unlockForConfiguration];
                self.torchIsOn = enabled;
            }
        }
    } @catch (NSException *e) {
        self.torchIsOn = NO;
    }

    [UIView animateWithDuration:0.18 animations:^{
        if (self.torchIsOn) {
            self.flashlightButton.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.92f];
            [self.flashlightButton setImage:LM18FlashlightIconImage([UIColor colorWithWhite:0.10f alpha:1.0f]) forState:UIControlStateNormal];
        } else {
            self.flashlightButton.backgroundColor = [UIColor colorWithRed:0.08f green:0.08f blue:0.11f alpha:0.44f];
            [self.flashlightButton setImage:LM18FlashlightIconImage([UIColor whiteColor]) forState:UIControlStateNormal];
        }
    }];
}

- (void)onFlashlightHeld:(UILongPressGestureRecognizer *)lp {
    UIButton *btn = (UIButton *)lp.view;
    if (lp.state == UIGestureRecognizerStateBegan) {
        [self popCircleButtonFeedback:btn];
        [self setTorchEnabled:!self.torchIsOn];
    } else if (lp.state == UIGestureRecognizerStateEnded || lp.state == UIGestureRecognizerStateCancelled) {
        [self onCircleBtnUp:btn];
    }
}

- (void)onCameraHeld:(UILongPressGestureRecognizer *)lp {
    UIButton *btn = (UIButton *)lp.view;
    if (lp.state == UIGestureRecognizerStateEnded || lp.state == UIGestureRecognizerStateCancelled) {
        [self onCircleBtnUp:btn];
        return;
    }
    if (lp.state != UIGestureRecognizerStateBegan) return;

    [self popCircleButtonFeedback:btn];
    if (self.torchIsOn) [self setTorchEnabled:NO];

    BOOL hasPasscode = [self isPasscodeEnabledOnDevice];
    if (hasPasscode) {
        Class acCls = NSClassFromString(@"SBAwayController");
        SBAwayController *ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
            ? [acCls sharedAwayControllerIfExists] : nil;
        if (ac && [ac respondsToSelector:@selector(_activateCamera)]) {
            [ac _activateCamera];
            return;
        }
        if (ac && [ac respondsToSelector:@selector(activateCamera)]) {
            [ac activateCamera];
            return;
        }
    }

    // Reliable iOS 6 Camera launch: unlock silently & open com.apple.camera!
    [self handleUnlockStarting];
    [self performSilentNativeUnlock];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        UIApplication *sb = [UIApplication sharedApplication];
        if (sb && [sb respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
            [(SpringBoard *)sb launchApplicationWithIdentifier:@"com.apple.camera" suspended:NO];
            return;
        }
        Class appCtrlCls = NSClassFromString(@"SBApplicationController");
        Class uiCtrlCls = NSClassFromString(@"SBUIController");
        if (appCtrlCls && uiCtrlCls && [appCtrlCls respondsToSelector:@selector(sharedInstance)] && [uiCtrlCls respondsToSelector:@selector(sharedInstance)]) {
            SBApplication *cam = [[appCtrlCls sharedInstance] applicationWithDisplayIdentifier:@"com.apple.camera"];
            SBUIController *uic = [uiCtrlCls sharedInstance];
            if (cam && [uic respondsToSelector:@selector(activateApplicationAnimated:)]) {
                [uic activateApplicationAnimated:cam];
            }
        }
    });
}

#pragma mark - Now Playing Extraction & Debounced Hide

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
    if (appID.length > 0) return [appID isEqualToString:@"com.apple.mobileipod"];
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
    if (mc && [mc respondsToSelector:@selector(hasTrack)]) hasTrack = [mc hasTrack];
    if (!hasTrack && ipodItem != nil) hasTrack = YES;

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
    if (title.length == 0 && mc && [mc respondsToSelector:@selector(nowPlayingTitle)]) title = [mc nowPlayingTitle];

    if (artist.length == 0 && info) {
        id a = [info objectForKey:@"kMRMediaRemoteNowPlayingInfoArtist"];
        if ([a isKindOfClass:[NSString class]]) artist = (NSString *)a;
    }
    if (artist.length == 0 && mc && [mc respondsToSelector:@selector(nowPlayingArtist)]) artist = [mc nowPlayingArtist];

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
                if (delta > 0.0 && delta < 86400.0) elapsed += delta * rate;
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
        [self hideStockClutterInAwayView:self.awayView];
        // Lazy blur: ONLY capture wallpaper blur when music card is actually shown!
        [self captureWallpaperBackdropIfNeeded:NO];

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
                if (art) artImg = [art imageWithSize:CGSizeMake(200.0f, 200.0f)];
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
    if (self.isExpanded) [self setExpanded:NO animated:animated];
    [self.cardView updateIsPlaying:NO waveformAllowed:NO];
    [self setCardVisible:NO animated:animated];
    [self updateProgressTimerRunning:NO];
}

- (void)setCardVisible:(BOOL)visible animated:(BOOL)animated {
    if (self.cardVisible == visible && self.cardView.hidden == !visible) return;
    self.cardVisible = visible;
    if (self.passcodeActive || [self isUnlockSuppressed]) {
        self.cardView.hidden = YES;
        return;
    }
    if (visible) {
        self.userHasScrolledNotifs = NO;
        self.notifScrollOffset = 0.0f;
        [self layoutForAwayView:self.awayView];
        self.cardView.hidden = NO;
        __weak LM18LockController *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.06 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            LM18LockController *ss = weakSelf;
            if (ss && ss.awayView && !ss.isExpanded && ![ss isUnlockSuppressed]) {
                UIView *bv = [ss bulletinListViewInAwayView:ss.awayView];
                if (bv) [ss enforceBulletinTableLayoutInView:bv];
            }
        });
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
            [self layoutForAwayView:self.awayView];
            return;
        }
        LM18FluidAnimate(0.22, ^{
            self.cardView.alpha = 0.0f;
            self.cardView.transform = CGAffineTransformMakeScale(0.95f, 0.95f);
        }, ^(BOOL finished) {
            if (!self.cardVisible) {
                self.cardView.hidden = YES;
                self.cardView.transform = CGAffineTransformIdentity;
                [self layoutForAwayView:self.awayView];
            }
        });
    }
}

- (void)startClockTimer {
    if (!self.clockTimer && self.isScreenAwake) {
        self.clockTimer = [NSTimer scheduledTimerWithTimeInterval:1.0
                                                           target:self
                                                         selector:@selector(onClockTick)
                                                         userInfo:nil
                                                          repeats:YES];
    }
}

- (void)stopClockTimer {
    [self.clockTimer invalidate];
    self.clockTimer = nil;
}

- (void)onClockTick {
    if (!self.isScreenAwake) {
        [self stopClockTimer];
        return;
    }
    [self.clockHeaderView updateClockAndDate];
    static int widTickCount = 0;
    widTickCount++;
    if (widTickCount >= 5) {
        widTickCount = 0;
        [self.widgetsRowView refreshWidgets];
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

#pragma mark - Expand / Collapse Album Art Mode (Silky 0.48s / 0.44s)

- (void)setExpanded:(BOOL)expanded animated:(BOOL)animated {
    if (!self.expandedOverlay || !self.cardView) return;
    if (self.isExpanded == expanded) return;
    self.isExpanded = expanded;
    LM18RestartLockScreenDimTimer();

    CGRect sb = (self.awayView && self.awayView.bounds.size.width >= 100.0f) ? self.awayView.bounds : [UIScreen mainScreen].bounds;
    BOOL hasNotifs = [self hasVisibleNotificationsInAwayView:self.awayView];
    NSArray *nViews = [self notificationViewsInAwayView:self.awayView];

    if (expanded) {
        BOOL hadNotifHeader = (self.notifHeaderBar && !self.notifHeaderBar.hidden);
        [self resetNotificationScrollAnimated:NO];
        CGRect preCardFrame = self.cardView.frame;
        [self layoutForAwayView:self.awayView];
        [self ensureProperZOrderInAwayView:self.awayView];

        CGRect targetExpandedCardFrame = [self targetCardFrameForBounds:sb hasNotifs:hasNotifs expanded:YES];
        UIImage *expandedBg = self.cachedArtBlur ? self.cachedArtBlur : self.cachedWallpaperBlur;
        self.expandedArtView.image = self.cachedArtwork ? self.cachedArtwork : LM18PlaceholderArtworkImage();
        self.expandedBackdropView.image = expandedBg;
        [self.cardView setExpandedMode:YES animated:animated];

        self.expandedOverlay.hidden = NO;
        self.expandedOverlay.transform = CGAffineTransformIdentity;
        self.expandedArtShadow.alpha = 1.0f;
        self.expandedBackdropView.alpha = 1.0f;
        self.expandedDimView.alpha = 1.0f;

        for (UIView *nv in nViews) {
            nv.userInteractionEnabled = NO;
        }

        if (!animated) {
            self.expandedOverlay.alpha = 1.0f;
            self.widgetsRowView.alpha = 0.0f;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
            self.cardView.frame = targetExpandedCardFrame;
            if (expandedBg) [self.cardView updateBackdropImage:expandedBg screenBounds:sb];
            if (self.notifHeaderBar) {
                self.notifHeaderBar.alpha = 0.0f;
                self.notifHeaderBar.hidden = YES;
            }
            for (UIView *nv in nViews) {
                nv.alpha = 0.0f;
                nv.transform = CGAffineTransformMakeTranslation(0.0f, 18.0f);
            }
            return;
        }

        // Glide card smoothly down from its notification-docked position to under the big cover
        self.cardView.frame = preCardFrame;
        if (hadNotifHeader && self.notifHeaderBar) {
            self.notifHeaderBar.hidden = NO;
            self.notifHeaderBar.alpha = 1.0f;
        }
        self.expandedOverlay.alpha = 0.0f;
        self.expandedArtShadow.transform = CGAffineTransformConcat(
            CGAffineTransformMakeScale(0.76f, 0.76f),
            CGAffineTransformMakeTranslation(0.0f, 28.0f));
        LM18SmoothAnimate(0.48, ^{
            self.expandedOverlay.alpha = 1.0f;
            self.widgetsRowView.alpha = 0.0f;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
            self.cardView.frame = targetExpandedCardFrame;
            if (expandedBg) [self.cardView updateBackdropImage:expandedBg screenBounds:sb];
            if (self.notifHeaderBar) self.notifHeaderBar.alpha = 0.0f;
            for (UIView *nv in nViews) {
                nv.alpha = 0.0f;
                nv.transform = CGAffineTransformMakeTranslation(0.0f, 18.0f);
            }
        }, ^(BOOL finished) {
            if (self.isExpanded && self.notifHeaderBar) {
                self.notifHeaderBar.hidden = YES;
            }
        });
    } else {
        [self.cardView setExpandedMode:NO animated:animated];
        CGRect targetCollapsedCardFrame = [self targetCardFrameForBounds:sb hasNotifs:hasNotifs expanded:NO];
        for (UIView *nv in nViews) {
            nv.userInteractionEnabled = YES;
        }
        if (hasNotifs && !self.passcodeActive && self.notifHeaderBar) {
            self.notifHeaderBar.hidden = NO;
            if (animated) self.notifHeaderBar.alpha = 0.0f;
        }

        if (!animated) {
            self.expandedOverlay.alpha = 0.0f;
            self.expandedOverlay.hidden = YES;
            self.widgetsRowView.alpha = 1.0f;
            self.expandedArtShadow.transform = CGAffineTransformIdentity;
            self.cardView.frame = targetCollapsedCardFrame;
            if (self.cachedWallpaperBlur) [self.cardView updateBackdropImage:self.cachedWallpaperBlur screenBounds:sb];
            if (self.notifHeaderBar) {
                self.notifHeaderBar.alpha = 1.0f;
                self.notifHeaderBar.hidden = (!hasNotifs || self.passcodeActive);
            }
            for (UIView *nv in nViews) {
                nv.alpha = 1.0f;
                nv.transform = CGAffineTransformIdentity;
            }
            [self layoutForAwayView:self.awayView];
            return;
        }

        LM18SmoothAnimate(0.44, ^{
            self.expandedOverlay.alpha = 0.0f;
            self.widgetsRowView.alpha = 1.0f;
            self.expandedArtShadow.transform = CGAffineTransformConcat(
                CGAffineTransformMakeScale(0.78f, 0.78f),
                CGAffineTransformMakeTranslation(0.0f, 26.0f));
            self.cardView.frame = targetCollapsedCardFrame;
            if (self.cachedWallpaperBlur) [self.cardView updateBackdropImage:self.cachedWallpaperBlur screenBounds:sb];
            if (hasNotifs && !self.passcodeActive && self.notifHeaderBar) {
                self.notifHeaderBar.alpha = 1.0f;
            }
            for (UIView *nv in nViews) {
                nv.alpha = 1.0f;
                nv.transform = CGAffineTransformIdentity;
            }
        }, ^(BOOL finished) {
            if (!self.isExpanded) {
                self.expandedOverlay.hidden = YES;
                self.expandedArtShadow.transform = CGAffineTransformIdentity;
                [self layoutForAwayView:self.awayView];
            }
        });
    }
}

- (void)onExpandedOverlayTapped {
    [self setExpanded:NO animated:YES];
}

#pragma mark - iOS 18 Notification Actions (Tap to Open, Swipe Left to Clear, Clear All X)

- (UITableView *)tableViewContainingCell:(UIView *)cell {
    UIView *v = cell ? cell.superview : nil;
    int guard = 0;
    while (v && guard < 6) {
        if ([v isKindOfClass:[UITableView class]]) return (UITableView *)v;
        v = v.superview;
        guard++;
    }
    return nil;
}

- (id)listItemForCell:(UIView *)cell {
    SBAwayBulletinListController *blc = gLM18BulletinListController;
    if (!blc || !cell) return nil;
    NSArray *arr = nil;
    @try {
        id items = [blc valueForKey:@"_listItems"];
        if ([items isKindOfClass:[NSArray class]]) arr = (NSArray *)items;
    } @catch (NSException *e) {
    }
    if (!arr || arr.count == 0) return nil;

    if ([cell isKindOfClass:[UITableViewCell class]]) {
        UITableView *tv = [self tableViewContainingCell:cell];
        if (tv) {
            NSIndexPath *ip = [tv indexPathForCell:(UITableViewCell *)cell];
            if (ip && ip.row >= 0 && ip.row < (NSInteger)arr.count) {
                return [arr objectAtIndex:(NSUInteger)ip.row];
            }
        }
    }
    // Fallback for single floating 1st notification cell (SBAwayBulletinFloatingCell)
    return [arr objectAtIndex:0];
}

- (void)removeBulletinsOfListItem:(id)item {
    SBAwayBulletinListController *blc = LM18ResolveAwayBulletinListController(self.awayView);
    if (!blc || !item) return;

    id obs = nil;
    @try {
        obs = [blc valueForKey:@"_observer"];
    } @catch (NSException *e) {
    }

    NSMutableArray *bulletins = [NSMutableArray array];
    @try {
        if ([item respondsToSelector:@selector(bulletins)]) {
            NSArray *arr = [(LM18BulletinItemStub *)item bulletins];
            if ([arr isKindOfClass:[NSArray class]] && arr.count > 0) {
                [bulletins addObjectsFromArray:arr];
            }
        }
        if (bulletins.count == 0 && [item respondsToSelector:@selector(activeBulletin)]) {
            id b = [(LM18BulletinItemStub *)item activeBulletin];
            if (b) [bulletins addObject:b];
        }
    } @catch (NSException *e) {
    }

    gLM18UserExplicitlyRemoving = YES;
    for (id b in bulletins) {
        LM18RemovePersistentBulletin(b);
        NSString *secID = nil;
        @try {
            if ([b respondsToSelector:@selector(sectionID)]) secID = [(LM18BulletinStub *)b sectionID];
            if (secID.length == 0 && [b respondsToSelector:@selector(section)]) secID = [(LM18BulletinStub *)b section];
        } @catch (NSException *e) {
        }
        if (obs && secID.length > 0 && [obs respondsToSelector:@selector(clearBulletins:inSection:)]) {
            @try {
                [(LM18BBObserverStub *)obs clearBulletins:[NSSet setWithObject:b] inSection:secID];
            } @catch (NSException *e) {
            }
        }
        if ([blc respondsToSelector:@selector(observer:removeBulletin:)]) {
            @try {
                [blc observer:obs removeBulletin:b];
            } @catch (NSException *e) {
            }
        }
    }
    gLM18UserExplicitlyRemoving = NO;
}

- (void)openNotificationForCell:(UIView *)cell {
    id item = [self listItemForCell:cell];
    if (!item) return;

    // Tapping a notification to open its app marks it handled so it doesn't linger on next lock
    @try {
        if ([item respondsToSelector:@selector(bulletins)]) {
            NSArray *bs = [(LM18BulletinItemStub *)item bulletins];
            if ([bs isKindOfClass:[NSArray class]]) {
                for (id b in bs) LM18RemovePersistentBulletin(b);
            }
        }
        if ([item respondsToSelector:@selector(activeBulletin)]) {
            id ab = [(LM18BulletinItemStub *)item activeBulletin];
            if (ab) LM18RemovePersistentBulletin(ab);
        }
    } @catch (NSException *e) {
    }

    NSString *bundleID = nil;
    id actionCtx = nil;
    @try {
        if ([item respondsToSelector:@selector(actionContext)]) {
            actionCtx = [(LM18BulletinItemStub *)item actionContext];
        }
        id b = [item respondsToSelector:@selector(activeBulletin)] ? [(LM18BulletinItemStub *)item activeBulletin] : nil;
        if (b) {
            if ([b respondsToSelector:@selector(sectionID)]) bundleID = [(LM18BulletinStub *)b sectionID];
            if (bundleID.length == 0 && [b respondsToSelector:@selector(section)]) bundleID = [(LM18BulletinStub *)b section];
        }
    } @catch (NSException *e) {
    }

    gLM18OpeningNotification = YES;
    if ([self isPasscodeEnabledOnDevice]) {
        Class acCls = NSClassFromString(@"SBAwayController");
        SBAwayController *ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
            ? [acCls sharedAwayControllerIfExists] : nil;
        if (ac && actionCtx && [ac respondsToSelector:@selector(setUnlockActionContext:)]) {
            [ac setUnlockActionContext:actionCtx];
        }
        [self performSilentNativeUnlock];
        return;
    }

    [self handleUnlockStarting];
    [self performSilentNativeUnlock];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.60 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        gLM18OpeningNotification = NO;
    });
    if (bundleID.length > 0) {
        NSString *launchID = [bundleID copy];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.18 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            UIApplication *sb = [UIApplication sharedApplication];
            if (sb && [sb respondsToSelector:@selector(launchApplicationWithIdentifier:suspended:)]) {
                [(SpringBoard *)sb launchApplicationWithIdentifier:launchID suspended:NO];
                return;
            }
            Class appCtrlCls = NSClassFromString(@"SBApplicationController");
            Class uiCtrlCls = NSClassFromString(@"SBUIController");
            if (appCtrlCls && uiCtrlCls && [appCtrlCls respondsToSelector:@selector(sharedInstance)] && [uiCtrlCls respondsToSelector:@selector(sharedInstance)]) {
                SBApplication *app = [[appCtrlCls sharedInstance] applicationWithDisplayIdentifier:launchID];
                SBUIController *uic = [uiCtrlCls sharedInstance];
                if (app && [uic respondsToSelector:@selector(activateApplicationAnimated:)]) {
                    [uic activateApplicationAnimated:app];
                }
            }
        });
    }
}

- (void)deleteNotificationForCell:(UIView *)cell {
    id item = [self listItemForCell:cell];
    if (item) {
        [self removeBulletinsOfListItem:item];
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.16 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self handleBulletinLayoutChanged];
    });
}

- (void)clearAllNotifications {
    SBAwayBulletinListController *blc = gLM18BulletinListController;
    if (!blc) return;
    NSArray *snapshot = nil;
    @try {
        id items = [blc valueForKey:@"_listItems"];
        if ([items isKindOfClass:[NSArray class]]) {
            snapshot = [NSArray arrayWithArray:(NSArray *)items];
        }
    } @catch (NSException *e) {
    }
    if (snapshot.count == 0) return;

    NSArray *nViews = [self notificationViewsInAwayView:self.awayView];
    LM18GentleUnlockAnimate(0.44, ^{
        for (UIView *nv in nViews) {
            nv.alpha = 0.0f;
            nv.transform = CGAffineTransformMakeTranslation(0.0f, -14.0f);
        }
        if (self.notifHeaderBar) {
            self.notifHeaderBar.alpha = 0.0f;
        }
    }, ^(BOOL finished) {
        LM18ClearAllPersistentBulletins();
        for (id item in snapshot) {
            [self removeBulletinsOfListItem:item];
        }
        for (UIView *nv in nViews) {
            nv.transform = CGAffineTransformIdentity;
            nv.alpha = 1.0f;
        }
        if (self.notifHeaderBar) {
            self.notifHeaderBar.alpha = 1.0f;
            self.notifHeaderBar.hidden = YES;
        }
        [self resetNotificationScrollAnimated:YES];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [self handleBulletinLayoutChanged];
        });
    });
}

- (void)onClearAllNotificationsTapped {
    LM18RestartLockScreenDimTimer();
    [UIView animateWithDuration:0.10 animations:^{
        self.notifClearButton.transform = CGAffineTransformMakeScale(0.84f, 0.84f);
    } completion:^(BOOL finished) {
        LM18FluidAnimate(0.22, ^{
            self.notifClearButton.transform = CGAffineTransformIdentity;
        }, nil);
    }];
    [self clearAllNotifications];
}

#pragma mark - Lock Screen Lifecycle

- (void)handleScreenWake {
    if (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt < 0.40) {
        return;
    }
    gLM18ScreenWasFullyOff = NO;
    BOOL wasAwake = self.isScreenAwake;
    self.unlockSuppressUntil = 0.0;
    self.isCurtainUnlocking = NO;
    self.isScreenAwake = YES;
    if (!wasAwake) {
        if (self.awayView) {
            [self attachToAwayView:self.awayView];
        }
        [self scheduleRestorePersistentBulletins];
    } else if (gLM18PersistentBulletins && gLM18PersistentBulletins.count > 0 && !self.notificationsActive) {
        [self scheduleRestorePersistentBulletins];
    }
}

- (void)handleScreenDim {
    self.isScreenAwake = NO;
    gLM18ScreenWasFullyOff = YES;
    [self stopClockTimer];
    [self updateProgressTimerRunning:NO];
    [self setNotifScrollPerformanceMode:NO];
    [self.cardView.waveformView setAnimating:NO];
    [self.cardView hideVolumeBarAnimated:NO];
    [self resetStatusBarTransformAnimated:NO];
}

- (void)handleUnlockStarting {
    if (self.isCurtainUnlocking) return;
    self.unlockSuppressUntil = CFAbsoluteTimeGetCurrent() + 0.75;
    self.isScreenAwake = NO;
    self.forceShowCard = NO;
    [self stopClockTimer];
    [self.pendingHideTimer invalidate];
    self.pendingHideTimer = nil;
    [self updateProgressTimerRunning:NO];
    [self.cardView.waveformView setAnimating:NO];
    [self.cardView hideVolumeBarAnimated:NO];
    [self resetStatusBarTransformAnimated:NO];

    self.lockContainer.hidden = YES;
    self.notifHeaderBar.hidden = YES;
    [self resetNotificationScrollAnimated:NO];
    self.cardView.alpha = 0.0f;
    self.cardView.hidden = YES;
    self.cardVisible = NO;
    self.cardView.transform = CGAffineTransformIdentity;
    self.cardView.userInteractionEnabled = YES;
    [self.cardView setExpandedMode:NO animated:NO];
    if (self.expandedOverlay) {
        self.expandedOverlay.alpha = 0.0f;
        self.expandedOverlay.hidden = YES;
        self.isExpanded = NO;
    }
    self.widgetsRowView.alpha = 1.0f;
    [self resetNotificationViewsTransforms];
}

- (void)handleUnlockCancelled {
    gLM18OpeningNotification = NO;
    self.unlockSuppressUntil = 0.0;
    self.isCurtainUnlocking = NO;
    self.isScreenAwake = YES;
    self.passcodeActive = NO;
    self.lockContainer.transform = CGAffineTransformIdentity;
    self.lockContainer.alpha = 1.0f;
    self.cardView.userInteractionEnabled = YES;
    self.widgetsRowView.alpha = self.isExpanded ? 0.0f : 1.0f;
    self.homeBarPill.transform = CGAffineTransformIdentity;
    if (self.expandedOverlay) {
        self.expandedOverlay.transform = CGAffineTransformIdentity;
        self.expandedArtShadow.transform = CGAffineTransformIdentity;
        self.expandedArtShadow.alpha = 1.0f;
        self.expandedBackdropView.alpha = 1.0f;
        self.expandedDimView.alpha = 1.0f;
    }
    [self resetNotificationViewsTransforms];
    [self resetNotificationScrollAnimated:NO];
    [self updateOwnViewsVisibility];
    [self startClockTimer];
    [self refreshNowPlayingAnimated:YES];
}

- (void)handleUnlocked {
    [self handleUnlockStarting];
}

- (void)handleDoubleTapHomeOnLockScreen {
    if (!self.awayView || !self.cardView || self.passcodeActive) return;
    if (self.cardVisible) {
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
        if (ipod) ipod.currentPlaybackTime = target;
    } else {
        LM18TryMediaRemoteSetElapsedTime(target);
    }

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self refreshNowPlayingAnimated:NO];
    });
}

- (float)cardCurrentSystemVolume:(LM18NowPlayingCardView *)card {
    SBMediaController *mc = [self mediaController];
    if (mc && [mc respondsToSelector:@selector(volume)]) return [mc volume];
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
static int LM18ReadRawBatteryPercentage(BOOL *outCharging, id fallbackItem) {
    int pct = -1;
    BOOL charging = NO;
    Class uiCls = NSClassFromString(@"SBUIController");
    if (uiCls && [uiCls respondsToSelector:@selector(sharedInstance)]) {
        SBUIController *uic = [uiCls sharedInstance];
        if (uic) {
            if ([uic respondsToSelector:@selector(batteryCapacityAsPercentage)]) {
                int p = [uic batteryCapacityAsPercentage];
                if (p >= 0 && p <= 100) pct = p;
            }
            if (pct < 0 && [uic respondsToSelector:@selector(curvedBatteryCapacityAsPercentage)]) {
                int p = [uic curvedBatteryCapacityAsPercentage];
                if (p >= 0 && p <= 100) pct = p;
            }
            if ([uic respondsToSelector:@selector(isBatteryCharging)]) {
                charging = [uic isBatteryCharging];
            } else if ([uic respondsToSelector:@selector(isOnAC)]) {
                charging = [uic isOnAC];
            }
        }
    }
    if (fallbackItem) {
        @try {
            if (pct < 0) {
                id capObj = [fallbackItem valueForKey:@"_capacity"];
                if ([capObj isKindOfClass:[NSNumber class]]) {
                    int c = [(NSNumber *)capObj intValue];
                    if (c >= 0 && c <= 100) pct = c;
                }
            }
            if (!charging) {
                id stObj = [fallbackItem valueForKey:@"_state"];
                if ([stObj isKindOfClass:[NSNumber class]]) {
                    int st = [(NSNumber *)stObj intValue];
                    if (st == 1 || st == 2) charging = YES;
                }
            }
        } @catch (NSException *e) {
        }
    }
    if (pct < 0) {
        UIDevice *dev = [UIDevice currentDevice];
        dev.batteryMonitoringEnabled = YES;
        float lvl = dev.batteryLevel;
        pct = (lvl >= 0.0f) ? (int)lroundf(lvl * 100.0f) : 100;
        if (!charging) {
            charging = (dev.batteryState == UIDeviceBatteryStateCharging || dev.batteryState == UIDeviceBatteryStateFull);
        }
    }
    if (outCharging) *outCharging = charging;
    return MAX(0, MIN(100, pct));
}

static UIImage *LM18StatusBarBatteryImage(int pct, BOOL charging) {
    static int gLastPct = -1;
    static BOOL gLastCharging = NO;
    static UIImage *gCachedBatteryImg = nil;

    pct = MAX(0, MIN(100, pct));
    if (gCachedBatteryImg && gLastPct == pct && gLastCharging == charging) {
        return gCachedBatteryImg;
    }

    // Pure iOS 18 rounded battery icon (no digits inside; % stays on the left!)
    CGSize sz = CGSizeMake(27.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();

    CGRect bodyRect = CGRectMake(0.5f, 4.25f, 23.0f, 11.5f);
    UIBezierPath *bodyPath = [UIBezierPath bezierPathWithRoundedRect:bodyRect cornerRadius:3.2f];

    // Subtle dark backing for legibility over light wallpapers
    [[UIColor colorWithWhite:0.0f alpha:0.20f] setFill];
    [bodyPath fill];

    // Crisp iOS 18 translucent rounded outline
    [[UIColor colorWithWhite:1.0f alpha:0.48f] setStroke];
    bodyPath.lineWidth = 1.0f;
    [bodyPath stroke];

    // Right rounded battery terminal nub
    CGRect nubRect = CGRectMake(24.5f, 8.0f, 1.5f, 4.0f);
    UIBezierPath *nubPath = [UIBezierPath bezierPathWithRoundedRect:nubRect
                                                  byRoundingCorners:(UIRectCornerTopRight | UIRectCornerBottomRight)
                                                        cornerRadii:CGSizeMake(1.0f, 1.0f)];
    [[UIColor colorWithWhite:1.0f alpha:0.50f] setFill];
    [nubPath fill];

    // Inner dynamic fill bar (inset 2pt inside outline)
    CGRect innerTrack = CGRectInset(bodyRect, 2.0f, 2.0f);
    CGFloat frac = (CGFloat)pct / 100.0f;
    CGFloat fillW = MAX(2.0f, innerTrack.size.width * frac);
    CGRect fillRect = CGRectMake(innerTrack.origin.x, innerTrack.origin.y, fillW, innerTrack.size.height);
    UIBezierPath *fillPath = [UIBezierPath bezierPathWithRoundedRect:fillRect cornerRadius:1.6f];

    if (charging) {
        [[UIColor colorWithRed:0.20f green:0.84f blue:0.32f alpha:1.0f] setFill];
    } else if (pct <= 20) {
        [[UIColor colorWithRed:1.0f green:0.23f blue:0.19f alpha:1.0f] setFill];
    } else {
        [[UIColor whiteColor] setFill];
    }
    [fillPath fill];

    // Centered crisp white lightning bolt when charging
    if (charging) {
        CGFloat boltW = 5.6f;
        CGFloat boltH = 9.4f;
        CGFloat bx = bodyRect.origin.x + (bodyRect.size.width - boltW) * 0.5f;
        CGFloat by = bodyRect.origin.y + (bodyRect.size.height - boltH) * 0.5f;
        UIBezierPath *bolt = [UIBezierPath bezierPath];
        [bolt moveToPoint:CGPointMake(bx + boltW * 0.64f, by)];
        [bolt addLineToPoint:CGPointMake(bx, by + boltH * 0.56f)];
        [bolt addLineToPoint:CGPointMake(bx + boltW * 0.46f, by + boltH * 0.56f)];
        [bolt addLineToPoint:CGPointMake(bx + boltW * 0.34f, by + boltH)];
        [bolt addLineToPoint:CGPointMake(bx + boltW, by + boltH * 0.42f)];
        [bolt addLineToPoint:CGPointMake(bx + boltW * 0.54f, by + boltH * 0.42f)];
        [bolt closePath];

        CGContextSaveGState(ctx);
        CGContextSetShadowWithColor(ctx, CGSizeMake(0.0f, 0.5f), 1.0f, [UIColor colorWithWhite:0.0f alpha:0.45f].CGColor);
        [[UIColor whiteColor] setFill];
        [bolt fill];
        CGContextRestoreGState(ctx);
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    gLastPct = pct;
    gLastCharging = charging;
    gCachedBatteryImg = img;
    return img;
}

static int gLM18StatusBarLastPct = -1;
static BOOL gLM18StatusBarLastChg = NO;

%hook UIStatusBarBackgroundView

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
    self.backgroundColor = [UIColor clearColor];
}

- (void)layoutSubviews {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
    self.backgroundColor = [UIColor clearColor];
}

- (void)setAlpha:(CGFloat)alpha {
    %orig(0.0f);
}

- (void)setHidden:(BOOL)hidden {
    %orig(YES);
}

- (void)updateClock {
    %orig;
    [[LM18LockController sharedController] syncClockAndWidgetsNow];
}

- (void)update {
    %orig;
    [[LM18LockController sharedController] syncClockAndWidgetsNow];
}

%end

%hook UIStatusBarBatteryItemView

- (BOOL)updateForNewData:(id)data actions:(int)actions {
    BOOL origChanged = %orig;
    BOOL chg = NO;
    int pct = LM18ReadRawBatteryPercentage(&chg, self);
    if (pct != gLM18StatusBarLastPct || chg != gLM18StatusBarLastChg) {
        gLM18StatusBarLastPct = pct;
        gLM18StatusBarLastChg = chg;
        return YES;
    }
    return origChanged;
}

- (id)contentsImageForStyle:(int)style {
    id origImg = %orig;
    if (origImg && ![origImg isKindOfClass:[UIImage class]]) {
        return origImg;
    }
    BOOL chg = NO;
    int pct = LM18ReadRawBatteryPercentage(&chg, self);
    gLM18StatusBarLastPct = pct;
    gLM18StatusBarLastChg = chg;
    UIImage *pill = LM18StatusBarBatteryImage(pct, chg);
    return pill ? pill : origImg;
}

- (BOOL)_needsAccessoryImage {
    return NO;
}

- (CGFloat)extraRightPadding {
    return 2.0f;
}

%end

%hook SBAwayDateView

- (void)didMoveToSuperview {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
    self.userInteractionEnabled = NO;
}

- (void)layoutSubviews {
    %orig;
    self.hidden = YES;
    self.alpha = 0.0f;
    self.userInteractionEnabled = NO;
}

- (void)setAlpha:(CGFloat)alpha {
    %orig(0.0f);
}

- (void)setHidden:(BOOL)hidden {
    %orig(YES);
}

- (void)updateClock {
    %orig;
    [[LM18LockController sharedController] syncClockAndWidgetsNow];
}

- (void)update {
    %orig;
    [[LM18LockController sharedController] syncClockAndWidgetsNow];
}

%end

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

static void LM18CleanStockNotificationChromeInView(UIView *root, UIView *keepCard, int depth) {
    if (!root || depth > 4) return;
    CGFloat superH = root.bounds.size.height;
    for (UIView *sub in root.subviews) {
        if (sub == keepCard || sub.tag == 180901 || sub.tag == 180902 || sub.tag == 180903 || sub.tag == 180904) continue;
        if ([sub isKindOfClass:[UILabel class]]) continue;

        NSString *cls = NSStringFromClass([sub class]);
        BOOL isChromeClass = (cls &&
            ([cls rangeOfString:@"Background" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Gloss" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Separator" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Shadow" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Bezel" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Highlight" options:NSCaseInsensitiveSearch].location != NSNotFound ||
             [cls rangeOfString:@"Gradient" options:NSCaseInsensitiveSearch].location != NSNotFound));

        if (isChromeClass) {
            sub.hidden = YES;
            sub.alpha = 0.0f;
            continue;
        }
        if ([sub isKindOfClass:[UIImageView class]]) {
            if (sub.bounds.size.width > 54.0f || sub.bounds.size.height <= 3.5f) {
                sub.hidden = YES;
                sub.alpha = 0.0f;
            } else if (sub.bounds.size.width >= 20.0f && sub.bounds.size.height >= 20.0f) {
                // Sleek 28x28pt rounded app icon vertically centered inside plump iOS 18 card!
                CGFloat targetD = 28.0f;
                CGPoint c = sub.center;
                CGFloat cy = (superH >= 48.0f) ? (superH * 0.5f) : c.y;
                if (fabsf((float)(sub.frame.size.width - targetD)) > 0.5f ||
                    fabsf((float)(sub.frame.size.height - targetD)) > 0.5f ||
                    fabsf((float)(c.y - cy)) > 1.0f) {
                    sub.frame = CGRectMake(floorf((float)(c.x - targetD * 0.5f)),
                                           floorf((float)(cy - targetD * 0.5f)),
                                           targetD, targetD);
                }
                sub.contentMode = UIViewContentModeScaleAspectFit;
                sub.layer.cornerRadius = 7.0f;
                sub.clipsToBounds = YES;
            }
            continue;
        }
        if (sub.bounds.size.height <= 3.0f && sub.bounds.size.width > 60.0f) {
            sub.hidden = YES;
            sub.alpha = 0.0f;
            continue;
        }
        sub.backgroundColor = [UIColor clearColor];
        sub.layer.shadowOpacity = 0.0f;
        sub.layer.borderWidth = 0.0f;
        if (depth < 4) {
            LM18CleanStockNotificationChromeInView(sub, keepCard, depth + 1);
        }
    }
}

static void LM18CollectLabelsInView(UIView *root, NSMutableArray *outLabels, int depth) {
    if (!root || depth > 5) return;
    for (UIView *sub in root.subviews) {
        if (sub.tag == 180901 || sub.tag == 180902 || sub.tag == 180903 || sub.tag == 180904 || sub.hidden) continue;
        if ([sub isKindOfClass:[UILabel class]]) {
            [outLabels addObject:sub];
        } else {
            LM18CollectLabelsInView(sub, outLabels, depth + 1);
        }
    }
}

static void LM18CenterNotificationContentInCell(UIView *cell) {
    if (!cell || cell.bounds.size.width < 100.0f || cell.bounds.size.height < 30.0f) return;
    UIView *card = [cell viewWithTag:180901];
    if (card && !CGAffineTransformIsIdentity(card.transform)) return;

    CGFloat w = cell.bounds.size.width;
    CGFloat h = cell.bounds.size.height;
    CGFloat cardCenterY = h * 0.5f;
    CGFloat maxRightInCell = w - 18.0f; // 10pt inner right padding inside pill (w - 8)

    NSMutableArray *allLabels = [NSMutableArray array];
    LM18CollectLabelsInView(cell, allLabels, 0);

    NSMutableArray *leftLabels = [NSMutableArray array];
    NSMutableArray *rightLabels = [NSMutableArray array];
    CGFloat rightMinX = maxRightInCell;

    for (UILabel *lbl in allLabels) {
        if (!lbl.superview || lbl.bounds.size.height < 4.0f) continue;
        CGRect rInCell = [cell convertRect:lbl.frame fromView:lbl.superview];
        if (rInCell.origin.x > maxRightInCell * 0.48f) {
            [rightLabels addObject:lbl];
        } else if (lbl.text.length > 0) {
            [leftLabels addObject:lbl];
        }
    }

    // 1. Align & vertically center right-side timestamp ("bây giờ" / "1 phút trước") dead-center in card!
    for (UILabel *lbl in rightLabels) {
        CGRect f = lbl.frame;
        CGRect rInCell = [cell convertRect:f fromView:lbl.superview];
        CGFloat dx = 0.0f;
        if (rInCell.origin.x + rInCell.size.width > maxRightInCell) {
            dx = maxRightInCell - (rInCell.origin.x + rInCell.size.width);
        }
        CGFloat targetYInCell = floorf((float)(cardCenterY - rInCell.size.height * 0.5f));
        CGFloat dy = targetYInCell - rInCell.origin.y;
        if (fabsf((float)dx) > 0.5f || fabsf((float)dy) > 0.5f) {
            f.origin.x += dx;
            f.origin.y += dy;
            lbl.frame = f;
        }
        CGRect newR = [cell convertRect:lbl.frame fromView:lbl.superview];
        if (newR.origin.x < rightMinX) rightMinX = newR.origin.x;
    }

    // 2. Clamp left text width safely and vertically center the entire left text group (title + message) in card!
    CGFloat leftLimitX = (rightLabels.count > 0) ? MAX(120.0f, rightMinX - 8.0f) : maxRightInCell;
    CGFloat minY = 9999.0f;
    CGFloat maxY = -9999.0f;
    for (UILabel *lbl in leftLabels) {
        CGRect f = lbl.frame;
        CGRect rInCell = [cell convertRect:f fromView:lbl.superview];
        if (rInCell.origin.x + rInCell.size.width > leftLimitX) {
            f.size.width = MAX(40.0f, leftLimitX - rInCell.origin.x);
            lbl.frame = f;
            rInCell = [cell convertRect:lbl.frame fromView:lbl.superview];
        }
        if (rInCell.origin.y < minY) minY = rInCell.origin.y;
        if (rInCell.origin.y + rInCell.size.height > maxY) maxY = rInCell.origin.y + rInCell.size.height;
    }

    if (leftLabels.count > 0 && maxY > minY) {
        CGFloat groupH = maxY - minY;
        CGFloat desiredMinY = MAX(7.0f, floorf((float)((h - groupH) * 0.5f)));
        CGFloat shiftY = desiredMinY - minY;
        if (fabsf((float)shiftY) > 0.5f) {
            for (UILabel *lbl in leftLabels) {
                CGRect f = lbl.frame;
                f.origin.y += shiftY;
                lbl.frame = f;
            }
        }
    }
}

static void LM18CenterAppIconsInCell(UIView *root, UIView *cell, int depth) {
    if (!root || !cell || depth > 4) return;
    CGFloat h = cell.bounds.size.height;
    for (UIView *sub in root.subviews) {
        if (sub.tag == 180901 || sub.tag == 180902 || sub.tag == 180903 || sub.tag == 180904 || sub.hidden) continue;
        if ([sub isKindOfClass:[UIImageView class]]) {
            if (sub.bounds.size.width >= 20.0f && sub.bounds.size.width <= 54.0f &&
                sub.bounds.size.height >= 20.0f && sub.bounds.size.height <= 54.0f) {
                CGFloat targetD = 28.0f;
                CGPoint cellMidInSuper = [sub.superview convertPoint:CGPointMake(0.0f, h * 0.5f) fromView:cell];
                CGFloat cy = cellMidInSuper.y;
                CGFloat cx = sub.center.x;
                CGRect targetF = CGRectMake(floorf((float)(cx - targetD * 0.5f)),
                                            floorf((float)(cy - targetD * 0.5f)),
                                            targetD, targetD);
                if (fabsf((float)(sub.frame.origin.y - targetF.origin.y)) > 0.5f ||
                    fabsf((float)(sub.frame.size.width - targetD)) > 0.5f) {
                    sub.frame = targetF;
                }
                sub.contentMode = UIViewContentModeScaleAspectFit;
                sub.layer.cornerRadius = 7.0f;
                sub.clipsToBounds = YES;
            }
        } else {
            LM18CenterAppIconsInCell(sub, cell, depth + 1);
        }
    }
}

// ============================================================================
// Notification Card Interactive Handler (Tap to Open + Swipe Left to Delete)
// ============================================================================
@interface LM18NotifCellGestureHandler : NSObject <UIGestureRecognizerDelegate>
@property (nonatomic, weak) UIView *cell;
@property (nonatomic, strong) UIPanGestureRecognizer *swipePan;
@property (nonatomic, strong) UITapGestureRecognizer *tapGR;
@property (nonatomic, assign) BOOL isSliding;
- (id)initWithCell:(UIView *)cell;
@end

static char kLM18NotifGestureKey;

static BOOL LM18IsCellSliding(UIView *cell) {
    if (!cell) return NO;
    LM18NotifCellGestureHandler *h = objc_getAssociatedObject(cell, &kLM18NotifGestureKey);
    return (h != nil && h.isSliding);
}

@implementation LM18NotifCellGestureHandler

- (id)initWithCell:(UIView *)cell {
    self = [super init];
    if (self) {
        self.cell = cell;
        self.swipePan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(onCellSwipe:)];
        self.swipePan.delegate = self;
        self.swipePan.cancelsTouchesInView = YES;
        [cell addGestureRecognizer:self.swipePan];

        self.tapGR = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onCellTap:)];
        self.tapGR.delegate = self;
        self.tapGR.cancelsTouchesInView = NO;
        [self.tapGR requireGestureRecognizerToFail:self.swipePan];
        [cell addGestureRecognizer:self.tapGR];
    }
    return self;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {
    if (gr == self.swipePan && self.cell) {
        CGPoint vel = [self.swipePan velocityInView:self.cell];
        // Strictly horizontal leftward swipe so vertical UITableView scrolling stays 100% smooth!
        return (vel.x < -12.0f && fabsf((float)vel.x) > fabsf((float)vel.y) * 1.35f);
    }
    return YES;
}

- (void)applyHorizontalSlide:(CGFloat)dx toCell:(UIView *)c {
    UIView *delPill = [c viewWithTag:180902];
    CGAffineTransform tf = (fabsf((float)dx) > 0.5f) ? CGAffineTransformMakeTranslation(dx, 0.0f) : CGAffineTransformIdentity;
    // Slide EVERY subview of the cell (card, contentView, timestamp "bây giờ", accessories)
    // as one solid unit!
    for (UIView *sub in c.subviews) {
        if (sub == delPill || sub.tag == 180902) continue;
        sub.transform = tf;
    }
    // Expand the red "Xóa" pill strictly in the gap to the RIGHT of the sliding card's trailing edge
    // (6pt gap between card & red pill -> ZERO overlap with "bây giờ" at any swipe distance!)
    if (delPill) {
        CGFloat w = c.bounds.size.width;
        CGFloat h = c.bounds.size.height;
        CGFloat cardH = MAX(52.0f, h - 7.0f);
        CGFloat gap = MAX(0.0f, -dx);
        CGFloat pillW = MAX(0.0f, gap - 6.0f);
        CGFloat pillX = (w - 8.0f) - pillW;
        delPill.clipsToBounds = YES;
        delPill.frame = CGRectMake(pillX, 3.5f, pillW, cardH);
        UIView *delLbl = [delPill viewWithTag:180903];
        if (delLbl) {
            delLbl.frame = delPill.bounds;
            delLbl.alpha = MAX(0.0f, MIN(1.0f, (pillW - 26.0f) / 28.0f));
        }
        CGFloat reveal = MAX(0.0f, MIN(1.0f, (pillW - 4.0f) / 18.0f));
        delPill.alpha = reveal;
        delPill.hidden = (pillW <= 4.0f);
    }
}

- (void)onCellTap:(UITapGestureRecognizer *)tap {
    if (tap.state != UIGestureRecognizerStateEnded || !self.cell) return;
    LM18RestartLockScreenDimTimer();
    UIView *c = self.cell;
    UIView *card = [c viewWithTag:180901];
    if (card) {
        [UIView animateWithDuration:0.08 animations:^{
            card.transform = CGAffineTransformMakeScale(0.97f, 0.97f);
        } completion:^(BOOL finished) {
            card.transform = CGAffineTransformIdentity;
            [[LM18LockController sharedController] openNotificationForCell:c];
        }];
    } else {
        [[LM18LockController sharedController] openNotificationForCell:c];
    }
}

- (void)onCellSwipe:(UIPanGestureRecognizer *)pan {
    UIView *c = self.cell;
    if (!c) return;
    CGPoint tr = [pan translationInView:c];
    CGPoint vel = [pan velocityInView:c];
    CGFloat w = MAX(280.0f, c.bounds.size.width);

    if (pan.state == UIGestureRecognizerStateBegan) {
        LM18RestartLockScreenDimTimer();
        self.isSliding = YES;
        return;
    }
    if (pan.state == UIGestureRecognizerStateChanged) {
        self.isSliding = YES;
        CGFloat dx = MIN(0.0f, tr.x);
        [self applyHorizontalSlide:dx toCell:c];
        return;
    }
    if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        CGFloat dx = MIN(0.0f, tr.x);
        BOOL shouldDelete = (pan.state == UIGestureRecognizerStateEnded) &&
                            (dx <= -88.0f || (vel.x <= -520.0f && dx <= -40.0f));
        if (shouldDelete) {
            self.isSliding = YES;
            LM18GentleUnlockAnimate(0.48, ^{
                [self applyHorizontalSlide:-w toCell:c];
                c.alpha = 0.0f;
            }, ^(BOOL finished) {
                [self applyHorizontalSlide:0.0f toCell:c];
                c.alpha = 1.0f;
                self.isSliding = NO;
                [[LM18LockController sharedController] deleteNotificationForCell:c];
            });
        } else {
            self.isSliding = YES;
            LM18GentleUnlockAnimate(0.42, ^{
                [self applyHorizontalSlide:0.0f toCell:c];
            }, ^(BOOL finished) {
                self.isSliding = NO;
            });
        }
    }
}

@end

static void LM18EnsureNotifCellGestures(UIView *cell) {
    if (!cell) return;
    LM18NotifCellGestureHandler *h = objc_getAssociatedObject(cell, &kLM18NotifGestureKey);
    if (!h) {
        h = [[LM18NotifCellGestureHandler alloc] initWithCell:cell];
        objc_setAssociatedObject(cell, &kLM18NotifGestureKey, h, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
}

static void LM18StyleNotificationCell(UIView *cell) {
    if (!cell || LM18IsCellSliding(cell)) return;
    CGFloat w = cell.bounds.size.width;
    CGFloat h = cell.bounds.size.height;
    if (w < 100.0f || h < 20.0f) return;

    cell.backgroundColor = [UIColor clearColor];
    cell.layer.shadowOpacity = 0.0f;
    cell.layer.borderWidth = 0.0f;
    BOOL isTableCell = [cell isKindOfClass:[UITableViewCell class]];
    UITableViewCell *tc = isTableCell ? (UITableViewCell *)cell : nil;
    if (tc) {
        tc.contentView.backgroundColor = [UIColor clearColor];
        tc.selectionStyle = UITableViewCellSelectionStyleNone;
        if (tc.backgroundView) {
            tc.backgroundView.hidden = YES;
            tc.backgroundView.alpha = 0.0f;
        }
    }

    // Red rounded "Xóa" pill tucked behind right side (revealed on swipe-left!)
    UIView *delPill = [cell viewWithTag:180902];
    if (!delPill) {
        delPill = [[UIView alloc] initWithFrame:CGRectZero];
        delPill.tag = 180902;
        delPill.userInteractionEnabled = NO;
        delPill.backgroundColor = [UIColor colorWithRed:1.0f green:0.23f blue:0.19f alpha:0.92f];
        delPill.layer.cornerRadius = 19.0f;
        delPill.alpha = 0.0f;
        delPill.hidden = YES;

        UILabel *delLbl = [[UILabel alloc] initWithFrame:CGRectZero];
        delLbl.tag = 180903;
        delLbl.backgroundColor = [UIColor clearColor];
        delLbl.textColor = [UIColor whiteColor];
        delLbl.textAlignment = NSTextAlignmentCenter;
        delLbl.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:13.5f];
        if (!delLbl.font) delLbl.font = [UIFont boldSystemFontOfSize:13.5f];
        delLbl.text = LM18IsVietnamese() ? @"X\u00f3a" : @"Clear";
        [delPill addSubview:delLbl];
        [cell insertSubview:delPill atIndex:0];
    }
    CGFloat cardH = MAX(52.0f, h - 7.0f);

    // Plump iOS 18 frosted notification pill card
    UIView *card = [cell viewWithTag:180901];
    if (!card) {
        card = [[UIView alloc] initWithFrame:CGRectZero];
        card.tag = 180901;
        card.userInteractionEnabled = NO;
        card.backgroundColor = [UIColor colorWithRed:0.09f green:0.09f blue:0.12f alpha:0.68f];
        card.layer.cornerRadius = 19.0f;
        card.layer.borderWidth = 0.5f;
        card.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.20f].CGColor;
        [cell insertSubview:card atIndex:1];
    }
    if (CGAffineTransformIsIdentity(card.transform)) {
        card.frame = CGRectMake(8.0f, 3.5f, w - 16.0f, cardH);
        delPill.frame = CGRectMake(w - 8.0f, 3.5f, 0.0f, cardH);
        delPill.hidden = YES;
        delPill.alpha = 0.0f;
        cell.alpha = 1.0f;
    }
    if (cell.subviews.count > 0 && [cell.subviews objectAtIndex:0] != delPill) {
        [cell sendSubviewToBack:delPill];
    }

    // Clean stock glossy backgrounds & dividers cleanly at all subview levels
    LM18CleanStockNotificationChromeInView(cell, card, 0);

    // Match 1st floating alert cell (SBAwayBulletinFloatingCell) visually 1:1 with standard List Mode cards:
    // add crisp right-aligned "bây giờ" timestamp and use balanced top offset (floating cells already have built-in top inset!)
    Class floatCls = NSClassFromString(@"SBAwayBulletinFloatingCell");
    BOOL isFloatingCell = (floatCls && [cell isKindOfClass:floatCls]);
    UILabel *floatTimeLbl = (UILabel *)[cell viewWithTag:180904];
    if (isFloatingCell) {
        if (!floatTimeLbl) {
            floatTimeLbl = [[UILabel alloc] initWithFrame:CGRectZero];
            floatTimeLbl.tag = 180904;
            floatTimeLbl.backgroundColor = [UIColor clearColor];
            floatTimeLbl.textColor = [UIColor colorWithWhite:1.0f alpha:0.90f];
            floatTimeLbl.shadowColor = [UIColor colorWithWhite:0.0f alpha:0.35f];
            floatTimeLbl.shadowOffset = CGSizeMake(0.0f, 1.0f);
            floatTimeLbl.textAlignment = NSTextAlignmentRight;
            floatTimeLbl.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:12.5f];
            if (!floatTimeLbl.font) floatTimeLbl.font = [UIFont boldSystemFontOfSize:12.5f];
            floatTimeLbl.text = LM18IsVietnamese() ? @"b\u00e2y gi\u1edd" : @"now";
            floatTimeLbl.userInteractionEnabled = NO;
            [cell addSubview:floatTimeLbl];
        }
        floatTimeLbl.hidden = NO;
        if (CGAffineTransformIsIdentity(floatTimeLbl.transform)) {
            floatTimeLbl.frame = CGRectMake(w - 18.0f - 66.0f, 14.0f, 66.0f, 16.0f);
        }
    } else if (floatTimeLbl) {
        floatTimeLbl.hidden = YES;
    }

    // On iOS 6 SBAwayBulletinCell, title ("Discord"), message, and timestamp ("bây giờ") are drawn
    // directly by SBBulletinCellContentViewBase's drawRect: near the top of contentView (~y=5..40pt).
    // Shifting contentView down by +8.5pt (or +2pt on SBAwayBulletinFloatingCell which already has top padding)
    // vertically centers all drawn text inside the plump 64pt glass pill, while LM18CenterAppIconsInCell keeps the 28x28 icon dead-center!
    CGFloat innerW = isFloatingCell ? (w - 86.0f) : (w - 24.0f);
    CGFloat textTopPad = isFloatingCell ? 2.0f : ((h >= 70.0f) ? 10.0f : 8.5f);
    if (tc && CGAffineTransformIsIdentity(tc.contentView.transform)) {
        tc.contentView.frame = CGRectMake(8.0f, textTopPad, innerW, MAX(40.0f, h - textTopPad));
        tc.contentView.clipsToBounds = YES;
        for (UIView *sub in tc.contentView.subviews) {
            if (sub == card || sub.tag == 180901 || sub.tag == 180902 || sub.tag == 180903 || sub.tag == 180904 || sub.hidden) continue;
            if ([sub isKindOfClass:[UILabel class]] || [sub isKindOfClass:[UIImageView class]]) continue;
            CGRect sf = sub.frame;
            BOOL mod = NO;
            if (sf.origin.x + sf.size.width > innerW + 0.5f) {
                sf.size.width = MAX(60.0f, innerW - sf.origin.x);
                mod = YES;
            }
            if (sf.size.height > h - textTopPad + 0.5f) {
                sf.size.height = MAX(40.0f, h - textTopPad);
                mod = YES;
            }
            if (mod) {
                sub.frame = sf;
                [sub setNeedsLayout];
                [sub setNeedsDisplay];
            }
        }
    }
    for (UIView *sub in cell.subviews) {
        if (sub == card || sub.tag == 180901 || sub.tag == 180902 || sub.tag == 180903 || sub.tag == 180904 || sub == tc.contentView || sub.hidden) continue;
        if (!CGAffineTransformIsIdentity(sub.transform)) continue;
        if ([sub isKindOfClass:[UILabel class]] || [sub isKindOfClass:[UIImageView class]]) continue;
        CGRect sf = sub.frame;
        BOOL mod = NO;
        if (sf.origin.x + sf.size.width > (w - 16.0f) + 0.5f) {
            if (sf.origin.x < 8.0f) sf.origin.x = 8.0f;
            sf.size.width = MAX(60.0f, (w - 16.0f) - sf.origin.x);
            mod = YES;
        }
        if (sf.size.height >= h - 4.0f && sf.origin.y < 4.0f) {
            sf.origin.y = textTopPad;
            sf.size.height = MAX(40.0f, h - textTopPad);
            mod = YES;
        }
        if (mod) {
            sub.frame = sf;
            [sub setNeedsLayout];
            [sub setNeedsDisplay];
        }
    }
    LM18CenterAppIconsInCell(cell, cell, 0);
    LM18CenterNotificationContentInCell(cell);
    LM18EnsureNotifCellGestures(cell);

    // Re-apply contentView vertical centering & app icon centering after inner SBBulletinCellContentViewBase finishes layoutSubviews
    __weak UIView *weakCell = cell;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIView *sc = weakCell;
        if (sc && !LM18IsCellSliding(sc) && sc.superview && sc.bounds.size.width >= 100.0f) {
            UIView *keep = [sc viewWithTag:180901];
            Class fc = NSClassFromString(@"SBAwayBulletinFloatingCell");
            BOOL isFl = (fc && [sc isKindOfClass:fc]);
            if ([sc isKindOfClass:[UITableViewCell class]]) {
                UITableViewCell *stc = (UITableViewCell *)sc;
                if (CGAffineTransformIsIdentity(stc.contentView.transform)) {
                    CGFloat sh = sc.bounds.size.height;
                    CGFloat sw = isFl ? (sc.bounds.size.width - 86.0f) : (sc.bounds.size.width - 24.0f);
                    CGFloat sp = isFl ? 2.0f : ((sh >= 70.0f) ? 10.0f : 8.5f);
                    stc.contentView.frame = CGRectMake(8.0f, sp, sw, MAX(40.0f, sh - sp));
                }
            }
            LM18CleanStockNotificationChromeInView(sc, keep, 0);
            LM18CenterAppIconsInCell(sc, sc, 0);
            LM18CenterNotificationContentInCell(sc);
        }
    });
}

static void LM18CleanBulletinListHierarchy(UIView *root, int depth) {
    if (!root || depth > 4) return;
    if (root.tag == 180901 || root.tag == 180902) return;

    NSString *rCls = NSStringFromClass([root class]);
    if ([root isKindOfClass:[UITableViewCell class]] ||
        (rCls && [rCls rangeOfString:@"Cell" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
        LM18StyleNotificationCell(root);
        return;
    }

    root.backgroundColor = [UIColor clearColor];
    root.opaque = NO;
    if (root.layer.mask) {
        root.layer.mask = nil;
    }

    if ([root isKindOfClass:[UITableView class]]) {
        UITableView *tv = (UITableView *)root;
        tv.backgroundColor = [UIColor clearColor];
        tv.opaque = NO;
        tv.separatorStyle = UITableViewCellSeparatorStyleNone;
        tv.separatorColor = [UIColor clearColor];
        tv.showsVerticalScrollIndicator = NO;
        tv.scrollEnabled = YES;
        tv.alwaysBounceVertical = YES;
        tv.bounces = YES;
        if (tv.backgroundView) {
            tv.backgroundView.hidden = YES;
            tv.backgroundView.alpha = 0.0f;
            tv.backgroundView.backgroundColor = [UIColor clearColor];
        }
        if (tv.tableHeaderView) {
            UIView *hdr = tv.tableHeaderView;
            hdr.hidden = YES;
            hdr.alpha = 0.0f;
            hdr.backgroundColor = [UIColor clearColor];
            if (hdr.frame.size.height > 0.5f) {
                CGRect hf = hdr.frame;
                hf.size.height = 0.0f;
                hdr.frame = hf;
                tv.tableHeaderView = hdr;
            }
        }
        if (tv.tableFooterView) {
            UIView *ftr = tv.tableFooterView;
            ftr.hidden = YES;
            ftr.alpha = 0.0f;
            ftr.backgroundColor = [UIColor clearColor];
            if (ftr.frame.size.height > 0.5f) {
                CGRect ff = ftr.frame;
                ff.size.height = 0.0f;
                ftr.frame = ff;
                tv.tableFooterView = ftr;
            }
        }
        tv.sectionHeaderHeight = 0.0f;
        tv.sectionFooterHeight = 0.0f;
    }

    CGFloat maxH = root.bounds.size.height;
    UITableView *descTable = nil;
    if (depth <= 1 && ![root isKindOfClass:[UITableView class]]) {
        for (UIView *s in root.subviews) {
            if ([s isKindOfClass:[UITableView class]]) {
                descTable = (UITableView *)s;
                break;
            }
            for (UIView *ss in s.subviews) {
                if ([ss isKindOfClass:[UITableView class]]) {
                    descTable = (UITableView *)ss;
                    break;
                }
            }
            if (descTable) break;
        }
    }
    for (UIView *sub in root.subviews) {
        if (sub.tag == 180901 || sub.tag == 180902) continue;
        NSString *sCls = NSStringFromClass([sub class]);
        if ([sub isKindOfClass:[UITableViewCell class]] ||
            (sCls && [sCls rangeOfString:@"Cell" options:NSCaseInsensitiveSearch].location != NSNotFound)) {
            LM18StyleNotificationCell(sub);
            continue;
        }
        BOOL isBlackChrome = [sub isKindOfClass:[UIImageView class]] ||
            (sCls && ([sCls rangeOfString:@"Background" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Shadow" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Mask" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Fade" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Gloss" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Gradient" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                      [sCls rangeOfString:@"Separator" options:NSCaseInsensitiveSearch].location != NSNotFound));
        if (isBlackChrome) {
            sub.hidden = YES;
            sub.alpha = 0.0f;
            continue;
        }
        // Only expand the table container & UITableView itself to full scrollable height (not floating alert wrappers!)
        if (depth <= 1 && maxH >= 140.0f && ![root isKindOfClass:[UITableView class]] &&
            descTable && (sub == descTable || [descTable isDescendantOfView:sub])) {
            CGRect fullRect = root.bounds;
            if (!CGRectEqualToRect(sub.frame, fullRect)) {
                sub.frame = fullRect;
            }
        }
        LM18CleanBulletinListHierarchy(sub, depth + 1);
    }
}

%hook SBAwayListItemCell

- (void)layoutSubviews {
    if (LM18IsCellSliding(self)) return;
    %orig;
    LM18StyleNotificationCell(self);
}

- (void)didMoveToSuperview {
    %orig;
    LM18StyleNotificationCell(self);
}

%end

%hook SBAwayBulletinCell

- (void)layoutSubviews {
    if (LM18IsCellSliding(self)) return;
    %orig;
    LM18StyleNotificationCell(self);
}

- (void)didMoveToSuperview {
    %orig;
    LM18StyleNotificationCell(self);
}

%end

%hook SBAwayBulletinFloatingCell

- (void)drawRect:(CGRect)rect {
    // Suppress stock iOS 6 glossy 2012 black/white gradient background
}

- (void)setBackgroundView:(UIView *)bgView {
    %orig;
    if (bgView) {
        bgView.hidden = YES;
        bgView.alpha = 0.0f;
    }
}

- (void)layoutSubviews {
    if (LM18IsCellSliding(self)) return;
    %orig;
    LM18StyleNotificationCell(self);
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.awayView && !ctrl.isExpanded && !ctrl.passcodeActive && ![ctrl isUnlockSuppressed]) {
        UIView *bv = [ctrl bulletinListViewInAwayView:ctrl.awayView];
        if (bv) [ctrl enforceBulletinTableLayoutInView:bv];
    }
}

- (void)didMoveToSuperview {
    %orig;
    LM18StyleNotificationCell(self);
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.awayView && !ctrl.isExpanded && !ctrl.passcodeActive && ![ctrl isUnlockSuppressed]) {
        UIView *bv = [ctrl bulletinListViewInAwayView:ctrl.awayView];
        if (bv) [ctrl enforceBulletinTableLayoutInView:bv];
    }
}

%end

static int gLM18DetectedListViewStyle = -1;
static CFAbsoluteTime gLM18LastStyleFlipTime = 0.0;

static int LM18ReadBulletinViewStyle(SBAwayBulletinListController *blc, SBAwayBulletinListView *bv) {
    if (bv && [bv respondsToSelector:@selector(viewStyle)]) {
        return [bv viewStyle];
    }
    if (bv) {
        @try {
            id v = [bv valueForKey:@"_viewStyle"];
            if ([v isKindOfClass:[NSNumber class]]) return [(NSNumber *)v intValue];
        } @catch (NSException *e) {
        }
    }
    if (blc && [blc respondsToSelector:@selector(viewStyle)]) {
        return [blc viewStyle];
    }
    if (blc) {
        @try {
            id v = [blc valueForKey:@"_viewStyle"];
            if ([v isKindOfClass:[NSNumber class]]) return [(NSNumber *)v intValue];
        } @catch (NSException *e) {
        }
    }
    return -1;
}

static void LM18ApplyListStyleToBulletinController(SBAwayBulletinListController *blc, SBAwayBulletinListView *bv, int listStyle) {
    if (blc && [blc respondsToSelector:@selector(_killFloatingAlert)]) {
        @try { [blc _killFloatingAlert]; } @catch (NSException *e) {}
    }
    if (blc && [blc respondsToSelector:@selector(clearFloatingAlert)]) {
        @try { [blc clearFloatingAlert]; } @catch (NSException *e) {}
    }
    if (bv && [bv respondsToSelector:@selector(setViewStyle:withFloatingAlert:)]) {
        @try { [bv setViewStyle:listStyle withFloatingAlert:NO]; } @catch (NSException *e) {}
    } else if (bv && [bv respondsToSelector:@selector(setViewStyle:)]) {
        @try { [bv setViewStyle:listStyle]; } @catch (NSException *e) {}
    }
    if (blc && [blc respondsToSelector:@selector(_setViewStyle:)]) {
        @try { [blc _setViewStyle:listStyle]; } @catch (NSException *e) {}
    } else if (blc && [blc respondsToSelector:@selector(setViewStyle:)]) {
        @try { [blc setViewStyle:listStyle]; } @catch (NSException *e) {}
    }
}

static void LM18EnsureListModeForBulletinCell(SBAwayBulletinListController *blc, UITableView *tableView, UITableViewCell *cell) {
    if (!blc || !cell) return;
    SBAwayBulletinListView *bv = nil;
    if ([blc respondsToSelector:@selector(view)]) {
        id v = [blc view];
        if ([v isKindOfClass:[UIView class]]) bv = (SBAwayBulletinListView *)v;
    }
    if (!bv) {
        @try {
            id v = [blc valueForKey:@"_view"];
            if ([v isKindOfClass:[UIView class]]) bv = (SBAwayBulletinListView *)v;
        } @catch (NSException *e) {
        }
    }
    if (!bv && tableView) {
        UIView *p = tableView.superview;
        int guard = 0;
        while (p && guard < 4) {
            NSString *cn = NSStringFromClass([p class]);
            if (cn && [cn rangeOfString:@"BulletinList" options:NSCaseInsensitiveSearch].location != NSNotFound) {
                bv = (SBAwayBulletinListView *)p;
                break;
            }
            p = p.superview;
            guard++;
        }
    }

    Class floatCls = NSClassFromString(@"SBAwayBulletinFloatingCell");
    BOOL isFloating = (floatCls && [cell isKindOfClass:floatCls]);
    int curStyle = LM18ReadBulletinViewStyle(blc, bv);

    if (!isFloating) {
        if (curStyle >= 0) {
            gLM18DetectedListViewStyle = curStyle;
        }
        return;
    }

    // Only flip viewStyle once the true List Mode enum value has been observed (or if curStyle == 0 -> 1);
    // never blindly pass an invalid style!
    int listStyle = (gLM18DetectedListViewStyle >= 0)
        ? gLM18DetectedListViewStyle
        : ((curStyle == 0) ? 1 : -1);
    if (listStyle < 0) return;

    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - gLM18LastStyleFlipTime < 0.35) return;
    gLM18LastStyleFlipTime = now;

    __weak SBAwayBulletinListController *weakBlc = blc;
    __weak SBAwayBulletinListView *weakBv = bv;
    __weak UITableView *weakTv = tableView;
    dispatch_async(dispatch_get_main_queue(), ^{
        SBAwayBulletinListController *sBlc = weakBlc;
        SBAwayBulletinListView *sBv = weakBv;
        UITableView *sTv = weakTv;
        if (!sBlc) return;
        LM18ApplyListStyleToBulletinController(sBlc, sBv, listStyle);
        if (sTv) {
            [sTv reloadData];
        }
        [[LM18LockController sharedController] handleBulletinLayoutChanged];
    });
}

%hook SBAwayBulletinListView

- (void)setViewStyle:(int)style {
    if (gLM18DetectedListViewStyle >= 0) {
        %orig(gLM18DetectedListViewStyle);
        return;
    }
    %orig(style);
}

- (void)setViewStyle:(int)style withFloatingAlert:(BOOL)floating {
    if (gLM18DetectedListViewStyle >= 0) {
        %orig(gLM18DetectedListViewStyle, NO);
        return;
    }
    %orig(style, floating);
}

- (void)setFrame:(CGRect)frame {
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.isAdjustingLayout || !CGAffineTransformIsIdentity(self.transform)) {
        %orig(frame);
        return;
    }
    CGRect adj = [ctrl adjustedFrameForBulletinListView:self proposedFrame:frame];
    %orig(adj);
    self.clipsToBounds = YES;
}

- (void)layoutSubviews {
    LM18LockController *ctrl = [LM18LockController sharedController];
    ctrl.inBulletinOrigLayout = YES;
    %orig;
    ctrl.inBulletinOrigLayout = NO;
    self.backgroundColor = [UIColor clearColor];
    self.opaque = NO;
    if (!ctrl.passcodeActive && ![ctrl isUnlockSuppressed]) {
        self.clipsToBounds = YES;
        // Skip expensive recursive hierarchy walks while user is actively scrolling at 60fps!
        if (!ctrl.isNotifScrollRasterized) {
            LM18CleanBulletinListHierarchy(self, 0);
            [ctrl enforceBulletinTableLayoutInView:self];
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

- (id)init {
    id r = %orig;
    if (r) gLM18BulletinListController = r;
    return r;
}

- (id)unlockActionContext {
    if (!gLM18OpeningNotification) return nil;
    return %orig;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    gLM18BulletinListController = self;
    CGFloat origH = %orig;
    // Uniform 64pt iOS 18 notification pill height for both 1st floating alert & list cards
    // (only expand slightly for very long 3+ line messages where origH > 84pt!)
    if (origH > 84.0f) {
        return MIN(82.0f, origH);
    }
    return 64.0f;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    gLM18BulletinListController = self;
    UITableViewCell *cell = %orig;
    if (cell) {
        LM18EnsureListModeForBulletinCell(self, tableView, cell);
        LM18StyleNotificationCell(cell);
    }
    return cell;
}

- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed {
    gLM18BulletinListController = self;
    if (!gLM18ReplayingPersistent && bulletin) {
        LM18StorePersistentBulletin(bulletin, feed, NO);
    }
    %orig;
    if (gLM18DetectedListViewStyle >= 0) {
        SBAwayBulletinListView *bv = ([self respondsToSelector:@selector(view)] && [[self view] isKindOfClass:[UIView class]])
            ? (SBAwayBulletinListView *)[self view] : nil;
        LM18ApplyListStyleToBulletinController(self, bv, gLM18DetectedListViewStyle);
    }
    if (!gLM18ReplayingPersistent) {
        [[LM18LockController sharedController] handleNewNotificationOrAlert];
    }
}

- (void)observer:(id)observer removeBulletin:(id)bulletin {
    gLM18BulletinListController = self;
    // Keep unread bulletins persistent across unlocks! Only remove from persistent store
    // when user explicitly deletes on Lock Screen (swipe/clear-all) or reads/clears in NC/app.
    if (gLM18UserExplicitlyRemoving && bulletin) {
        LM18RemovePersistentBulletin(bulletin);
    }
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

- (void)observer:(id)observer modifyBulletin:(id)bulletin {
    gLM18BulletinListController = self;
    if (bulletin) {
        LM18StorePersistentBulletin(bulletin, 8, NO);
    }
    %orig;
    [[LM18LockController sharedController] handleBulletinLayoutChanged];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    gLM18BulletinListController = self;
    LM18LockController *ctrl = [LM18LockController sharedController];
    ctrl.userHasScrolledNotifs = YES;
    [ctrl setNotifScrollPerformanceMode:YES];
    %orig;
}

%end

%hook SBBulletinListController

- (void)observer:(id)observer addBulletin:(id)bulletin forFeed:(unsigned)feed {
    %orig;
    // Also capture lockscreen-enabled notifications (feed & 8) that arrived while unlocked
    // so they appear on the Lock Screen if still unread when the user locks the phone!
    if (bulletin && (feed & 8) != 0) {
        NSString *secID = nil;
        NSString *title = nil;
        NSString *msg = nil;
        @try {
            if ([bulletin respondsToSelector:@selector(sectionID)]) secID = [(LM18BulletinStub *)bulletin sectionID];
            if ([bulletin respondsToSelector:@selector(title)]) title = [(LM18BulletinStub *)bulletin title];
            if ([bulletin respondsToSelector:@selector(message)]) msg = [(LM18BulletinStub *)bulletin message];
        } @catch (NSException *e) {
        }
        if (secID.length > 0 && (title.length > 0 || msg.length > 0)) {
            LM18StorePersistentBulletin(bulletin, feed, NO);
        }
    }
}

- (void)observer:(id)observer removeBulletin:(id)bulletin {
    %orig;
    // When user reads/clears the notification in the app or Notification Center, remove from Lock Screen too!
    if (bulletin) {
        LM18RemovePersistentBulletin(bulletin);
    }
}

- (void)observer:(id)observer modifyBulletin:(id)bulletin {
    %orig;
    if (bulletin) {
        LM18StorePersistentBulletin(bulletin, 8, YES);
    }
}

%end

%hook SBAlertItemsController

- (void)activateAlertItem:(id)item {
    [[LM18LockController sharedController] handleNewNotificationOrAlert];
    %orig;
}

%end

%hook SBBulletinSoundController

- (BOOL)_shouldHonorPlaySoundRequestForBulletin:(id)bulletin {
    if (gLM18ReplayingPersistent) return NO;
    return %orig;
}

- (BOOL)playSoundForBulletin:(id)bulletin {
    if (gLM18ReplayingPersistent) return NO;
    return %orig;
}

%end

%hook SBBacklightController

- (void)turnOnScreenFullyWithBacklightSource:(int)source {
    if (gLM18ReplayingPersistent) return;
    %orig;
    if (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt < 0.40) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        Class acCls = NSClassFromString(@"SBAwayController");
        SBAwayController *ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
            ? [acCls sharedAwayControllerIfExists] : nil;
        if (ac && [ac respondsToSelector:@selector(isLocked)] && [ac isLocked]) {
            LM18LockController *ctrl = [LM18LockController sharedController];
            if (![ctrl isUnlockSuppressed]) {
                SBAwayView *av = [ac respondsToSelector:@selector(awayView)] ? [ac awayView] : nil;
                if (av && ctrl.awayView != av) {
                    [ctrl attachToAwayView:av];
                }
                [ctrl handleScreenWake];
            }
        }
    });
}

- (void)_animateBacklightToFactor:(float)factor duration:(double)duration source:(int)source silently:(BOOL)silently completion:(id)completion {
    if (factor > 0.05f && gLM18ReplayingPersistent) return;
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (factor <= 0.05f) {
        gLM18LockInitiatedAt = CFAbsoluteTimeGetCurrent();
        [ctrl handleScreenDim];
    } else if (factor > 0.05f) {
        if (CFAbsoluteTimeGetCurrent() - gLM18LockInitiatedAt < 0.40) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            Class acCls = NSClassFromString(@"SBAwayController");
            SBAwayController *ac = (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)])
                ? [acCls sharedAwayControllerIfExists] : nil;
            if (ac && [ac respondsToSelector:@selector(isLocked)] && [ac isLocked] && ![ctrl isUnlockSuppressed]) {
                SBAwayView *av = [ac respondsToSelector:@selector(awayView)] ? [ac awayView] : nil;
                if (av && ctrl.awayView != av) {
                    [ctrl attachToAwayView:av];
                }
                [ctrl handleScreenWake];
            }
        });
    }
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

%hook SBAwayView

- (void)lockBarUnlocked:(id)lockBar {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig;
}

- (BOOL)shouldShowChargingView {
    return NO;
}

- (void)showChargingView {
    [[LM18LockController sharedController] hideStockClutterInAwayView:self];
}

- (void)setShowingChargingView:(BOOL)showing {
    %orig(NO);
    [[LM18LockController sharedController] hideStockClutterInAwayView:self];
}

- (void)updateChargingView {
    [[LM18LockController sharedController] hideStockClutterInAwayView:self];
}

- (void)addSubview:(UIView *)view {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if ([ctrl isStockClutterView:view]) {
        view.hidden = YES;
        view.alpha = 0.0f;
        view.userInteractionEnabled = NO;
    } else if ([ctrl isPasscodeView:view]) {
        [ctrl hideStockClutterInAwayView:self];
    } else if (view) {
        NSString *clsName = NSStringFromClass([view class]);
        if (clsName && [clsName rangeOfString:@"BulletinList" options:NSCaseInsensitiveSearch].location != NSNotFound) {
            [ctrl handleBulletinLayoutChanged];
        }
    }
}

- (void)didMoveToWindow {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (self.window && ![ctrl isUnlockSuppressed]) {
        [ctrl attachToAwayView:self];
    }
}

- (void)layoutSubviews {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (ctrl.isAdjustingLayout) return;
    if (ctrl.awayView == nil && self.window && ![ctrl isUnlockSuppressed]) {
        [ctrl attachToAwayView:self];
    }
    if (ctrl.awayView == self) {
        [ctrl hideStockClutterInAwayView:self];
        if (![ctrl isUnlockSuppressed]) {
            [ctrl layoutForAwayView:self];
        }
    }
}

- (void)showNowPlayingArt:(BOOL)show {
    %orig(NO);
    [[LM18LockController sharedController] hideStockClutterInAwayView:self];
}

- (void)updateNowPlayingArt {
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    [ctrl hideStockClutterInAwayView:self];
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

- (id)unlockActionContext {
    if (!gLM18OpeningNotification) return nil;
    return %orig;
}

- (void)lock {
    gLM18LockInitiatedAt = CFAbsoluteTimeGetCurrent();
    gLM18ScreenWasFullyOff = NO;
    [[LM18LockController sharedController] handleScreenDim];
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
        if (av) {
            [[LM18LockController sharedController] attachToAwayView:av];
        }
        [[LM18LockController sharedController] handleScreenDim];
    });
}

- (void)frontLocked:(BOOL)locked animate:(BOOL)animate automatically:(BOOL)automatically {
    if (locked) {
        gLM18LockInitiatedAt = CFAbsoluteTimeGetCurrent();
        gLM18ScreenWasFullyOff = NO;
        [[LM18LockController sharedController] handleScreenDim];
    }
    %orig;
    if (locked) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.10 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
            if (av) {
                [[LM18LockController sharedController] attachToAwayView:av];
            }
            [[LM18LockController sharedController] handleScreenDim];
        });
    }
}

- (void)_undimScreen {
    if (gLM18ReplayingPersistent) return;
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if ([ctrl isUnlockSuppressed]) return;
    if ([self respondsToSelector:@selector(isLocked)] && ![self isLocked]) return;
    [ctrl syncClockAndWidgetsNow];
    SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
    if (av) {
        [ctrl attachToAwayView:av];
    }
    [ctrl handleScreenWake];
}

- (void)undimScreen {
    if (gLM18ReplayingPersistent) return;
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if ([ctrl isUnlockSuppressed]) return;
    if ([self respondsToSelector:@selector(isLocked)] && ![self isLocked]) return;
    [ctrl syncClockAndWidgetsNow];
    SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
    if (av) {
        [ctrl attachToAwayView:av];
    }
    [ctrl handleScreenWake];
}

- (void)undimScreenWithDuration:(float)duration {
    if (gLM18ReplayingPersistent) return;
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if ([ctrl isUnlockSuppressed]) return;
    if ([self respondsToSelector:@selector(isLocked)] && ![self isLocked]) return;
    [ctrl syncClockAndWidgetsNow];
    SBAwayView *av = [self respondsToSelector:@selector(awayView)] ? [self awayView] : nil;
    if (av) {
        [ctrl attachToAwayView:av];
    }
    [ctrl handleScreenWake];
}

- (void)dimScreen:(BOOL)dim {
    if (!dim && gLM18ReplayingPersistent) return;
    %orig;
    LM18LockController *ctrl = [LM18LockController sharedController];
    if (dim) {
        gLM18LockInitiatedAt = CFAbsoluteTimeGetCurrent();
        [ctrl handleScreenDim];
    } else {
        if ([ctrl isUnlockSuppressed]) return;
        if ([self respondsToSelector:@selector(isLocked)] && ![self isLocked]) return;
        [ctrl handleScreenWake];
    }
}

- (void)restartDimTimer:(float)duration {
    if (gLM18ReplayingPersistent) return;
    %orig;
}

- (void)unlockWithSound:(BOOL)sound {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound);
}

- (void)unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound, autoUnlock);
}

- (void)unlockWithSound:(BOOL)sound alertDisplay:(id)alert {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound, alert);
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound, autoUnlock);
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockType:(int)type {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound, autoUnlock, type);
}

- (void)_unlockWithSound:(BOOL)sound isAutoUnlock:(BOOL)autoUnlock unlockSource:(int)source {
    [[LM18LockController sharedController] handleUnlockStarting];
    %orig(gLM18SuppressUnlockSound ? NO : sound, autoUnlock, source);
}

- (void)_finishedUnlockAttemptWithStatus:(BOOL)status {
    %orig;
    if (status) {
        [[LM18LockController sharedController] handleUnlocked];
    } else {
        [[LM18LockController sharedController] handleUnlockCancelled];
    }
}

- (void)deviceLockViewCancelButtonPressed:(id)lockView {
    %orig;
    [[LM18LockController sharedController] handleUnlockCancelled];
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

// ============================================================================
// Integrated Passcode18 Module (iOS 18 Blurred Circular Frosted-Glass Keypad)
// Hooks SBDeviceLockView + SBDeviceLockViewWithKeypad + SBDeviceLockViewWithKeypadPhone
// ============================================================================
@interface SBDeviceLockEntryField : UIView
- (NSString *)stringValue;
- (void)setStringValue:(NSString *)value;
- (void)appendString:(NSString *)str;
- (void)deleteLastCharacter;
@end

@interface SBDeviceLockTitle : UIView
- (NSString *)title;
- (void)setTitle:(NSString *)title;
- (NSString *)subtitle;
- (void)setSubtitle:(NSString *)subtitle;
@end

@interface SBDeviceLockView : UIView
+ (id)newWithStyle:(int)style interfaceOrientation:(int)orientation showsEmergencyCall:(BOOL)showsEmergency;
- (int)style;
- (id)delegate;
- (NSString *)passcode;
- (void)setPasscode:(NSString *)passcode;
- (BOOL)showsEmergencyCallButton;
- (void)setShowsEmergencyCallButton:(BOOL)shows;
- (BOOL)playsKeyboardClicks;
- (void)notifyDelegateThatPasscodeDidChange;
- (void)notifyDelegateThatPasscodeWasEntered;
- (void)notifyDelegateThatCancelButtonWasPressed;
- (void)notifyDelegateThatEmergencyCallButtonWasPressed;
- (void)deviceLockEntryFieldDidAcceptEntry:(id)field;
- (void)deviceLockEntryFieldDidCancelEntry:(id)field;
- (void)deviceLockEntryFieldTextDidChange:(id)field;
- (SBDeviceLockTitle *)statusView;
- (SBDeviceLockEntryField *)entryView;
- (NSString *)statusTitle;
- (void)setStatusTitle:(NSString *)title;
- (NSString *)statusSubtitle;
- (void)setStatusSubtitle:(NSString *)subtitle;
@end

@interface SBDeviceLockViewWithKeypad : SBDeviceLockView
- (void)phonePad:(id)pad appendString:(NSString *)str;
- (void)phonePadDeleteLastCharacter:(id)pad;
@end

@interface SBDeviceLockViewWithKeypadPhone : SBDeviceLockViewWithKeypad
@end

@protocol P18DeviceLockDelegateFallback <NSObject>
@optional
- (void)deviceLockViewCancelButtonPressed:(id)view;
- (void)deviceLockViewEmergencyCallButtonPressed:(id)view;
- (void)deviceLockViewPasscodeEntered:(id)view;
@end

static BOOL P18IsNumericPasscodeLockView(UIView *v) {
    if (!v) return NO;
    NSString *cls = NSStringFromClass([v class]);
    if (!cls || [cls hasPrefix:@"P18"] || [cls hasPrefix:@"LM18"]) return NO;
    if ([cls rangeOfString:@"Keyboard" options:NSCaseInsensitiveSearch].location != NSNotFound) return NO;
    if ([cls rangeOfString:@"Keypad" options:NSCaseInsensitiveSearch].location != NSNotFound) return YES;
    if ([v respondsToSelector:@selector(phonePad:appendString:)]) return YES;
    if ([cls rangeOfString:@"DeviceLockView" options:NSCaseInsensitiveSearch].location != NSNotFound &&
        [v respondsToSelector:@selector(style)]) {
        if ([(SBDeviceLockView *)v style] == 0) return YES;
    }
    return NO;
}

static NSString *P18DefaultTitleText(void) {
    return LM18IsVietnamese() ? @"Nh\u1eadp m\u1eadt m\u00e3" : @"Enter Passcode";
}

static NSString *P18EmergencyText(void) {
    return LM18IsVietnamese() ? @"Kh\u1ea9n c\u1ea5p" : @"Emergency";
}

static NSString *P18CancelText(void) {
    return LM18IsVietnamese() ? @"H\u1ee7y" : @"Cancel";
}

static NSString *P18DeleteText(void) {
    return LM18IsVietnamese() ? @"X\u00f3a" : @"Delete";
}

static UIImage *P18PadlockIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(16.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];

    CGContextSetLineWidth(ctx, 2.1f);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGMutablePathRef shackle = CGPathCreateMutable();
    CGPathMoveToPoint(shackle, NULL, 4.5f, 9.5f);
    CGPathAddLineToPoint(shackle, NULL, 4.5f, 6.2f);
    CGPathAddArc(shackle, NULL, 8.0f, 6.2f, 3.5f, (CGFloat)M_PI, 0.0f, false);
    CGPathAddLineToPoint(shackle, NULL, 11.5f, 9.5f);
    CGContextAddPath(ctx, shackle);
    CGContextStrokePath(ctx);
    CGPathRelease(shackle);

    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.5f, 8.8f, 11.0f, 9.2f) cornerRadius:2.2f] fill];

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

static UIImage *P18CaptureBlurredLockWallpaper(UIView *lockView) {
    // 1. Reuse LockMusic18's already-blurred wallpaper if available (instant & 0% freeze risk!)
    LM18LockController *lm = [LM18LockController sharedController];
    if (lm && lm.cachedWallpaperBlur) {
        return lm.cachedWallpaperBlur;
    }

    // 2. Otherwise render ONLY raw SBUIController wallpaperView (NEVER av.window & NEVER toggle hidden!)
    UIView *sourceView = nil;
    Class uiCls = NSClassFromString(@"SBUIController");
    if (uiCls && [uiCls respondsToSelector:@selector(sharedInstance)]) {
        SBUIController *uic = [uiCls sharedInstance];
        if (uic && [uic respondsToSelector:@selector(wallpaperView)]) {
            sourceView = [uic wallpaperView];
        }
    }
    if (!sourceView) return nil;

    CGSize srcSize = sourceView.bounds.size;
    if (srcSize.width < 100.0f || srcSize.height < 100.0f) return nil;

    size_t width = 56;
    size_t height = (size_t)MAX(56.0f, floorf((float)(56.0f * (srcSize.height / srcSize.width))));
    size_t bytesPerRow = width * 4;
    size_t bufSize = bytesPerRow * height;

    void *inBuf = calloc(1, bufSize);
    void *outBuf = malloc(bufSize);
    UIImage *result = nil;

    if (inBuf && outBuf) {
        CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
        if (cs) {
            CGContextRef ctx = CGBitmapContextCreate(inBuf, width, height, 8, bytesPerRow, cs,
                                                     kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
            if (ctx) {
                CGContextSetRGBFillColor(ctx, 0.08f, 0.08f, 0.11f, 1.0f);
                CGContextFillRect(ctx, CGRectMake(0.0f, 0.0f, (CGFloat)width, (CGFloat)height));
                CGContextTranslateCTM(ctx, 0.0f, (CGFloat)height);
                CGContextScaleCTM(ctx, (CGFloat)width / srcSize.width, -((CGFloat)height / srcSize.height));
                [sourceView.layer renderInContext:ctx];
                CGContextRelease(ctx);

                vImage_Buffer src = { inBuf, height, width, bytesPerRow };
                vImage_Buffer dst = { outBuf, height, width, bytesPerRow };
                uint32_t k = 15;
                vImage_Error err = vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, k, k, NULL, kvImageEdgeExtend);
                if (err == kvImageNoError) {
                    err = vImageBoxConvolve_ARGB8888(&dst, &src, NULL, 0, 0, k, k, NULL, kvImageEdgeExtend);
                }
                if (err == kvImageNoError) {
                    err = vImageBoxConvolve_ARGB8888(&src, &dst, NULL, 0, 0, k, k, NULL, kvImageEdgeExtend);
                }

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
            }
            CGColorSpaceRelease(cs);
        }
    }

    if (inBuf) free(inBuf);
    if (outBuf) free(outBuf);
    return result;
}

@interface P18CircleKeyButton : UIButton
@property (nonatomic, copy) NSString *digitString;
@property (nonatomic, strong) UIView *circleBgView;
@property (nonatomic, strong) UILabel *digitLabel;
@property (nonatomic, strong) UILabel *lettersLabel;
- (id)initWithDigit:(NSString *)digit letters:(NSString *)letters;
- (void)flashHighlightDown;
- (void)fadeHighlightUp;
@end

@implementation P18CircleKeyButton

- (id)initWithDigit:(NSString *)digit letters:(NSString *)letters {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.digitString = digit;
        self.backgroundColor = [UIColor clearColor];
        self.exclusiveTouch = NO;
        self.adjustsImageWhenHighlighted = NO;

        self.circleBgView = [[UIView alloc] initWithFrame:CGRectZero];
        self.circleBgView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.17f];
        self.circleBgView.layer.borderWidth = 0.5f;
        self.circleBgView.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.16f].CGColor;
        self.circleBgView.userInteractionEnabled = NO;
        [self addSubview:self.circleBgView];

        self.digitLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.digitLabel.backgroundColor = [UIColor clearColor];
        self.digitLabel.textColor = [UIColor whiteColor];
        self.digitLabel.textAlignment = NSTextAlignmentCenter;
        self.digitLabel.text = digit;
        self.digitLabel.userInteractionEnabled = NO;
        [self addSubview:self.digitLabel];

        if (letters.length > 0) {
            self.lettersLabel = [[UILabel alloc] initWithFrame:CGRectZero];
            self.lettersLabel.backgroundColor = [UIColor clearColor];
            self.lettersLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.90f];
            self.lettersLabel.textAlignment = NSTextAlignmentCenter;
            self.lettersLabel.text = letters;
            self.lettersLabel.userInteractionEnabled = NO;
            [self addSubview:self.lettersLabel];
        }
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    CGFloat d = MIN(w, h);
    self.circleBgView.frame = CGRectMake((w - d) * 0.5f, (h - d) * 0.5f, d, d);
    self.circleBgView.layer.cornerRadius = d * 0.5f;

    CGFloat digitSize = (d >= 70.0f) ? 31.0f : 29.0f;
    UIFont *digitFont = [UIFont fontWithName:@"HelveticaNeue-Medium" size:digitSize];
    if (!digitFont) digitFont = [UIFont boldSystemFontOfSize:digitSize];
    self.digitLabel.font = digitFont;

    if (self.lettersLabel) {
        UIFont *letFont = [UIFont fontWithName:@"HelveticaNeue-Bold" size:8.5f];
        if (!letFont) letFont = [UIFont boldSystemFontOfSize:8.5f];
        self.lettersLabel.font = letFont;

        CGFloat digitH = ceilf((float)(digitSize * 1.10f));
        CGFloat letH = 11.0f;
        CGFloat topY = floorf((float)((h - (digitH + letH - 2.0f)) * 0.5f)) - 1.0f;
        self.digitLabel.frame = CGRectMake(0.0f, topY, w, digitH);
        self.lettersLabel.frame = CGRectMake(0.0f, topY + digitH - 3.0f, w, letH);
    } else {
        self.digitLabel.frame = CGRectMake(0.0f, 0.0f, w, h);
    }
}

- (void)flashHighlightDown {
    [self.circleBgView.layer removeAllAnimations];
    self.circleBgView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.54f];
}

- (void)fadeHighlightUp {
    [UIView animateWithDuration:0.34
                          delay:0.0
                        options:(UIViewAnimationOptionCurveEaseOut | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionBeginFromCurrentState)
                     animations:^{
        self.circleBgView.backgroundColor = [UIColor colorWithWhite:1.0f alpha:0.17f];
    } completion:nil];
}

@end

@interface P18PasscodeOverlayView : UIView
@property (nonatomic, weak) SBDeviceLockView *hostLockView;
@property (nonatomic, strong) UIImageView *backdropImageView;
@property (nonatomic, strong) UIView *darkVeilView;
@property (nonatomic, strong) UIImageView *padlockView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIView *dotsContainer;
@property (nonatomic, strong) NSMutableArray *dotViews;
@property (nonatomic, strong) NSMutableArray *keyButtons;
@property (nonatomic, strong) UIButton *emergencyButton;
@property (nonatomic, strong) UIButton *cancelDeleteButton;
@property (nonatomic, assign) NSUInteger displayedCount;
@property (nonatomic, assign) BOOL isSubmitting;
- (id)initWithHostLockView:(SBDeviceLockView *)lockView;
- (void)refreshWallpaperBlur;
- (void)syncFromHostLockViewAnimated:(BOOL)animated;
- (void)syncStatusTextsFromHost;
- (void)playWrongPasscodeShake;
@end

@implementation P18PasscodeOverlayView

- (id)initWithHostLockView:(SBDeviceLockView *)lockView {
    self = [super initWithFrame:lockView.bounds];
    if (self) {
        self.hostLockView = lockView;
        self.backgroundColor = [UIColor clearColor];
        self.clipsToBounds = NO;
        self.autoresizingMask = (UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight);

        self.backdropImageView = [[UIImageView alloc] initWithFrame:self.bounds];
        self.backdropImageView.backgroundColor = [UIColor colorWithRed:0.07f green:0.07f blue:0.10f alpha:1.0f];
        self.backdropImageView.contentMode = UIViewContentModeScaleAspectFill;
        self.backdropImageView.userInteractionEnabled = NO;
        [self addSubview:self.backdropImageView];

        self.darkVeilView = [[UIView alloc] initWithFrame:self.bounds];
        self.darkVeilView.backgroundColor = [UIColor colorWithRed:0.04f green:0.04f blue:0.07f alpha:0.36f];
        self.darkVeilView.userInteractionEnabled = NO;
        [self addSubview:self.darkVeilView];

        self.padlockView = [[UIImageView alloc] initWithImage:P18PadlockIconImage()];
        self.padlockView.contentMode = UIViewContentModeCenter;
        self.padlockView.userInteractionEnabled = NO;
        [self addSubview:self.padlockView];

        self.titleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.titleLabel.backgroundColor = [UIColor clearColor];
        self.titleLabel.textColor = [UIColor whiteColor];
        self.titleLabel.textAlignment = NSTextAlignmentCenter;
        self.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:17.5f];
        if (!self.titleLabel.font) self.titleLabel.font = [UIFont systemFontOfSize:17.5f];
        self.titleLabel.text = P18DefaultTitleText();
        self.titleLabel.adjustsFontSizeToFitWidth = YES;
        self.titleLabel.minimumScaleFactor = 0.72f;
        [self addSubview:self.titleLabel];

        self.subtitleLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        self.subtitleLabel.backgroundColor = [UIColor clearColor];
        self.subtitleLabel.textColor = [UIColor colorWithWhite:1.0f alpha:0.75f];
        self.subtitleLabel.textAlignment = NSTextAlignmentCenter;
        self.subtitleLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:12.5f];
        if (!self.subtitleLabel.font) self.subtitleLabel.font = [UIFont systemFontOfSize:12.5f];
        self.subtitleLabel.hidden = YES;
        [self addSubview:self.subtitleLabel];

        self.dotsContainer = [[UIView alloc] initWithFrame:CGRectZero];
        self.dotsContainer.backgroundColor = [UIColor clearColor];
        self.dotsContainer.userInteractionEnabled = NO;
        [self addSubview:self.dotsContainer];

        self.dotViews = [NSMutableArray arrayWithCapacity:4];
        for (int i = 0; i < 4; i++) {
            UIView *dot = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, 12.0f, 12.0f)];
            dot.backgroundColor = [UIColor clearColor];
            dot.layer.cornerRadius = 6.0f;
            dot.layer.borderWidth = 1.4f;
            dot.layer.borderColor = [UIColor whiteColor].CGColor;
            [self.dotsContainer addSubview:dot];
            [self.dotViews addObject:dot];
        }

        NSArray *digits = [NSArray arrayWithObjects:@"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"0", nil];
        NSArray *letters = [NSArray arrayWithObjects:@"", @"A B C", @"D E F", @"G H I", @"J K L", @"M N O", @"P Q R S", @"T U V", @"W X Y Z", @"", nil];
        self.keyButtons = [NSMutableArray arrayWithCapacity:10];
        for (NSUInteger i = 0; i < 10; i++) {
            NSString *d = [digits objectAtIndex:i];
            NSString *l = [letters objectAtIndex:i];
            P18CircleKeyButton *btn = [[P18CircleKeyButton alloc] initWithDigit:d letters:l];
            [btn addTarget:self action:@selector(onKeyDown:) forControlEvents:UIControlEventTouchDown];
            [btn addTarget:self action:@selector(onKeyUp:) forControlEvents:(UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel)];
            [self addSubview:btn];
            [self.keyButtons addObject:btn];
        }

        self.emergencyButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.emergencyButton.backgroundColor = [UIColor clearColor];
        self.emergencyButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
        self.emergencyButton.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:15.5f];
        if (!self.emergencyButton.titleLabel.font) self.emergencyButton.titleLabel.font = [UIFont systemFontOfSize:15.5f];
        [self.emergencyButton setTitle:P18EmergencyText() forState:UIControlStateNormal];
        [self.emergencyButton setTitleColor:[UIColor colorWithWhite:1.0f alpha:0.94f] forState:UIControlStateNormal];
        [self.emergencyButton setTitleColor:[UIColor colorWithWhite:1.0f alpha:0.45f] forState:UIControlStateHighlighted];
        [self.emergencyButton addTarget:self action:@selector(onEmergencyTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:self.emergencyButton];

        self.cancelDeleteButton = [UIButton buttonWithType:UIButtonTypeCustom];
        self.cancelDeleteButton.backgroundColor = [UIColor clearColor];
        self.cancelDeleteButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentRight;
        self.cancelDeleteButton.titleLabel.font = [UIFont fontWithName:@"HelveticaNeue" size:15.5f];
        if (!self.cancelDeleteButton.titleLabel.font) self.cancelDeleteButton.titleLabel.font = [UIFont systemFontOfSize:15.5f];
        [self.cancelDeleteButton setTitle:P18CancelText() forState:UIControlStateNormal];
        [self.cancelDeleteButton setTitleColor:[UIColor colorWithWhite:1.0f alpha:0.94f] forState:UIControlStateNormal];
        [self.cancelDeleteButton setTitleColor:[UIColor colorWithWhite:1.0f alpha:0.45f] forState:UIControlStateHighlighted];
        [self.cancelDeleteButton addTarget:self action:@selector(onCancelOrDeleteTapped) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:self.cancelDeleteButton];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    if (w < 100.0f || h < 200.0f) return;

    CGRect sb = [UIScreen mainScreen].bounds;
    CGFloat hostOriginY = self.hostLockView ? self.hostLockView.frame.origin.y : 0.0f;
    CGRect fullBgFrame = CGRectMake(0.0f, -hostOriginY, sb.size.width, sb.size.height);
    self.backdropImageView.frame = fullBgFrame;
    self.darkVeilView.frame = fullBgFrame;

    BOOL isTall = (h >= 500.0f);
    BOOL includesStatusBar = (hostOriginY < 10.0f);
    CGFloat statusPad = includesStatusBar ? 20.0f : 0.0f;

    CGFloat lockY = statusPad + (isTall ? 20.0f : 8.0f);
    self.padlockView.frame = CGRectMake((w - 20.0f) * 0.5f, lockY, 20.0f, 20.0f);

    CGFloat titleY = lockY + (isTall ? 34.0f : 24.0f);
    self.titleLabel.frame = CGRectMake(20.0f, titleY, w - 40.0f, 24.0f);
    self.subtitleLabel.frame = CGRectMake(20.0f, titleY + 23.0f, w - 40.0f, 16.0f);

    CGFloat dotsY = titleY + (self.subtitleLabel.hidden ? (isTall ? 36.0f : 30.0f) : (isTall ? 46.0f : 40.0f));
    CGFloat dotD = 12.0f;
    CGFloat dotGap = 20.0f;
    CGFloat dotsW = 4.0f * dotD + 3.0f * dotGap;
    self.dotsContainer.frame = CGRectMake(floorf((float)((w - dotsW) * 0.5f)), dotsY, dotsW, dotD);
    for (NSUInteger i = 0; i < self.dotViews.count; i++) {
        UIView *dot = [self.dotViews objectAtIndex:i];
        dot.frame = CGRectMake((CGFloat)i * (dotD + dotGap), 0.0f, dotD, dotD);
        dot.layer.cornerRadius = dotD * 0.5f;
    }

    CGFloat keyD = isTall ? 72.0f : 66.0f;
    CGFloat hGap = isTall ? 22.0f : 20.0f;
    CGFloat vGap = isTall ? 15.0f : 12.0f;
    CGFloat gridW = 3.0f * keyD + 2.0f * hGap;
    CGFloat gridH = 4.0f * keyD + 3.0f * vGap;
    CGFloat startX = floorf((float)((w - gridW) * 0.5f));

    CGFloat bottomBarH = 40.0f;
    CGFloat availTop = dotsY + dotD + 14.0f;
    CGFloat availBottom = h - bottomBarH - (isTall ? 14.0f : 6.0f);
    CGFloat startY = floorf((float)(availTop + MAX(0.0f, (availBottom - availTop - gridH) * 0.45f)));

    for (NSUInteger i = 0; i < 9 && i < self.keyButtons.count; i++) {
        NSUInteger row = i / 3;
        NSUInteger col = i % 3;
        P18CircleKeyButton *btn = [self.keyButtons objectAtIndex:i];
        btn.frame = CGRectMake(startX + (CGFloat)col * (keyD + hGap),
                               startY + (CGFloat)row * (keyD + vGap),
                               keyD, keyD);
    }
    if (self.keyButtons.count >= 10) {
        P18CircleKeyButton *zeroBtn = [self.keyButtons objectAtIndex:9];
        zeroBtn.frame = CGRectMake(startX + (keyD + hGap),
                                   startY + 3.0f * (keyD + vGap),
                                   keyD, keyD);
    }

    CGFloat bottomY = h - bottomBarH - (isTall ? 12.0f : 4.0f);
    self.emergencyButton.frame = CGRectMake(26.0f, bottomY, 120.0f, bottomBarH);
    self.cancelDeleteButton.frame = CGRectMake(w - 26.0f - 100.0f, bottomY, 100.0f, bottomBarH);
}

- (void)refreshWallpaperBlur {
    UIImage *blur = P18CaptureBlurredLockWallpaper(self.hostLockView);
    if (blur) {
        self.backdropImageView.image = blur;
    }
}

- (id)keypadFromHost {
    if (!self.hostLockView) return nil;
    @try {
        return [self.hostLockView valueForKey:@"_keypad"];
    } @catch (NSException *e) {
    }
    return nil;
}

- (SBDeviceLockEntryField *)entryFieldFromHost {
    if (!self.hostLockView) return nil;
    if ([self.hostLockView respondsToSelector:@selector(entryView)]) {
        SBDeviceLockEntryField *ef = [self.hostLockView entryView];
        if (ef) return ef;
    }
    @try {
        id v = [self.hostLockView valueForKey:@"_entryView"];
        if ([v isKindOfClass:[UIView class]]) return (SBDeviceLockEntryField *)v;
    } @catch (NSException *e) {
    }
    return nil;
}

- (NSString *)currentHostPasscode {
    if (!self.hostLockView) return @"";
    if ([self.hostLockView respondsToSelector:@selector(passcode)]) {
        NSString *p = [self.hostLockView passcode];
        if (p) return p;
    }
    SBDeviceLockEntryField *ef = [self entryFieldFromHost];
    if (ef && [ef respondsToSelector:@selector(stringValue)]) {
        NSString *p = [ef stringValue];
        if (p) return p;
    }
    return @"";
}

- (void)applyDotCount:(NSUInteger)count animated:(BOOL)animated {
    if (count > 4) count = 4;
    NSUInteger prev = self.displayedCount;
    self.displayedCount = count;

    for (NSUInteger i = 0; i < self.dotViews.count; i++) {
        UIView *dot = [self.dotViews objectAtIndex:i];
        BOOL filled = (i < count);
        dot.backgroundColor = filled ? [UIColor whiteColor] : [UIColor clearColor];
        if (animated && filled && i == count - 1 && count > prev) {
            dot.transform = CGAffineTransformMakeScale(1.22f, 1.22f);
            [UIView animateWithDuration:0.16 animations:^{
                dot.transform = CGAffineTransformIdentity;
            }];
        } else {
            dot.transform = CGAffineTransformIdentity;
        }
    }

    NSString *rightTitle = (count > 0) ? P18DeleteText() : P18CancelText();
    [self.cancelDeleteButton setTitle:rightTitle forState:UIControlStateNormal];
}

- (void)syncFromHostLockViewAnimated:(BOOL)animated {
    if (!self.hostLockView) return;
    NSString *p = [self currentHostPasscode];
    NSUInteger len = p.length;

    if (self.displayedCount >= 4 && len == 0 && self.window != nil) {
        self.isSubmitting = NO;
        [self applyDotCount:0 animated:NO];
        [self playWrongPasscodeShake];
    } else {
        if (len < 4) self.isSubmitting = NO;
        [self applyDotCount:len animated:animated];
    }

    BOOL showEmergency = YES;
    if ([self.hostLockView respondsToSelector:@selector(showsEmergencyCallButton)]) {
        showEmergency = [self.hostLockView showsEmergencyCallButton];
    }
    self.emergencyButton.hidden = !showEmergency;
    [self syncStatusTextsFromHost];
}

- (void)syncStatusTextsFromHost {
    if (!self.hostLockView) return;
    NSString *title = nil;
    NSString *subtitle = nil;

    if ([self.hostLockView respondsToSelector:@selector(statusTitle)]) {
        title = [self.hostLockView statusTitle];
    }
    if ([self.hostLockView respondsToSelector:@selector(statusSubtitle)]) {
        subtitle = [self.hostLockView statusSubtitle];
    }

    if (title.length == 0 && [self.hostLockView respondsToSelector:@selector(statusView)]) {
        SBDeviceLockTitle *sv = [self.hostLockView statusView];
        if (sv && [sv respondsToSelector:@selector(title)]) title = [sv title];
        if (sv && [sv respondsToSelector:@selector(subtitle)] && subtitle.length == 0) subtitle = [sv subtitle];
    }

    NSString *finalTitle = nil;
    if (title.length == 0 ||
        [title isEqualToString:@"Nh\u1eadp M\u1eadt kh\u1ea9u"] ||
        [title isEqualToString:@"Enter Passcode"]) {
        finalTitle = P18DefaultTitleText();
    } else {
        finalTitle = title;
    }
    if (![self.titleLabel.text isEqualToString:finalTitle]) {
        self.titleLabel.text = finalTitle;
    }

    BOOL wantSubHidden = (subtitle.length == 0);
    NSString *finalSub = wantSubHidden ? @"" : subtitle;
    BOOL subVisChanged = (self.subtitleLabel.hidden != wantSubHidden);
    if (![self.subtitleLabel.text isEqualToString:finalSub]) {
        self.subtitleLabel.text = finalSub;
    }
    if (subVisChanged) {
        self.subtitleLabel.hidden = wantSubHidden;
        [self setNeedsLayout];
    }
}

- (void)playWrongPasscodeShake {
    CAKeyframeAnimation *shake = [CAKeyframeAnimation animationWithKeyPath:@"transform.translation.x"];
    shake.timingFunction = [CAMediaTimingFunction functionWithName:kCAMediaTimingFunctionLinear];
    shake.duration = 0.42;
    shake.values = [NSArray arrayWithObjects:
                    [NSNumber numberWithFloat:0.0f],
                    [NSNumber numberWithFloat:-14.0f],
                    [NSNumber numberWithFloat:14.0f],
                    [NSNumber numberWithFloat:-10.0f],
                    [NSNumber numberWithFloat:10.0f],
                    [NSNumber numberWithFloat:-5.0f],
                    [NSNumber numberWithFloat:5.0f],
                    [NSNumber numberWithFloat:0.0f],
                    nil];
    [self.dotsContainer.layer addAnimation:shake forKey:@"p18Shake"];
}

- (id)delegateFromHost {
    SBDeviceLockView *lv = self.hostLockView;
    if (!lv) return nil;
    if ([lv respondsToSelector:@selector(delegate)]) {
        id d = [lv delegate];
        if (d) return d;
    }
    @try {
        return [lv valueForKey:@"_delegate"];
    } @catch (NSException *e) {
    }
    return nil;
}

- (void)submitPasscodeIfStillPending {
    SBDeviceLockView *lv = self.hostLockView;
    if (!lv || !self.window) return;
    if ([self currentHostPasscode].length < 4) return;

    SBDeviceLockEntryField *ef = [self entryFieldFromHost];
    if ([lv respondsToSelector:@selector(deviceLockEntryFieldDidAcceptEntry:)]) {
        [lv deviceLockEntryFieldDidAcceptEntry:ef];
    }
    if (!self.window || [self currentHostPasscode].length < 4) return;

    if ([lv respondsToSelector:@selector(notifyDelegateThatPasscodeWasEntered)]) {
        [lv notifyDelegateThatPasscodeWasEntered];
    }
    if (!self.window || [self currentHostPasscode].length < 4) return;

    id del = [self delegateFromHost];
    if (del && [del respondsToSelector:@selector(deviceLockViewPasscodeEntered:)]) {
        [(id<P18DeviceLockDelegateFallback>)del deviceLockViewPasscodeEntered:lv];
    }
}

- (void)forwardDigitToHost:(NSString *)digit {
    SBDeviceLockView *lv = self.hostLockView;
    if (!lv || digit.length == 0) return;

    NSString *before = [self currentHostPasscode];
    NSUInteger beforeLen = before.length;
    id keypad = [self keypadFromHost];
    SBDeviceLockEntryField *ef = [self entryFieldFromHost];

    BOOL appended = NO;
    if ([lv respondsToSelector:@selector(phonePad:appendString:)]) {
        [(SBDeviceLockViewWithKeypad *)lv phonePad:keypad appendString:digit];
        if ([self currentHostPasscode].length != beforeLen || !self.window) {
            appended = YES;
        }
    }

    if (!appended && ef && [ef respondsToSelector:@selector(appendString:)]) {
        [ef appendString:digit];
        if ([self currentHostPasscode].length != beforeLen || !self.window) {
            appended = YES;
        }
    }

    if (!appended) {
        NSString *next = [before stringByAppendingString:digit];
        if ([lv respondsToSelector:@selector(setPasscode:)]) {
            [lv setPasscode:next];
        } else if (ef && [ef respondsToSelector:@selector(setStringValue:)]) {
            [ef setStringValue:next];
        }
        if ([lv respondsToSelector:@selector(notifyDelegateThatPasscodeDidChange)]) {
            [lv notifyDelegateThatPasscodeDidChange];
        }
    }

    // If we now have 4 digits (and stock didn't auto-submit yet), explicitly trigger Enter!
    if (self.window && (beforeLen >= 3 || [self currentHostPasscode].length >= 4)) {
        __weak P18PasscodeOverlayView *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.04 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            P18PasscodeOverlayView *ss = weakSelf;
            if (ss) {
                [ss submitPasscodeIfStillPending];
            }
        });
    }
}

- (void)onKeyDown:(P18CircleKeyButton *)btn {
    [btn flashHighlightDown];
    if (self.isSubmitting || !self.hostLockView) return;

    BOOL playClick = YES;
    if ([self.hostLockView respondsToSelector:@selector(playsKeyboardClicks)]) {
        playClick = [self.hostLockView playsKeyboardClicks];
    }
    if (playClick) {
        AudioServicesPlaySystemSound(1104);
    }

    NSString *digit = btn.digitString;
    if (digit.length == 0) return;

    NSUInteger curLen = [self currentHostPasscode].length;
    if (curLen >= 3) {
        self.isSubmitting = YES;
        [self applyDotCount:4 animated:YES];
        __weak P18PasscodeOverlayView *weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.05 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            P18PasscodeOverlayView *ss = weakSelf;
            if (!ss) return;
            [ss forwardDigitToHost:digit];
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.60 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                P18PasscodeOverlayView *ss2 = weakSelf;
                if (ss2 && ss2.isSubmitting) {
                    ss2.isSubmitting = NO;
                    [ss2 syncFromHostLockViewAnimated:NO];
                }
            });
        });
    } else {
        [self forwardDigitToHost:digit];
        [self applyDotCount:MIN(4, curLen + 1) animated:YES];
    }
}

- (void)onKeyUp:(P18CircleKeyButton *)btn {
    [btn fadeHighlightUp];
}

- (void)onCancelOrDeleteTapped {
    SBDeviceLockView *lv = self.hostLockView;
    if (!lv) return;

    if (self.displayedCount > 0 && !self.isSubmitting) {
        NSUInteger beforeLen = [self currentHostPasscode].length;
        id keypad = [self keypadFromHost];
        SBDeviceLockEntryField *ef = [self entryFieldFromHost];
        if ([lv respondsToSelector:@selector(phonePadDeleteLastCharacter:)]) {
            [(SBDeviceLockViewWithKeypad *)lv phonePadDeleteLastCharacter:keypad];
        }
        if ([self currentHostPasscode].length == beforeLen && ef && [ef respondsToSelector:@selector(deleteLastCharacter)]) {
            [ef deleteLastCharacter];
        }
        if ([self currentHostPasscode].length == beforeLen && beforeLen > 0) {
            NSString *cur = [self currentHostPasscode];
            NSString *trimmed = [cur substringToIndex:(cur.length - 1)];
            if ([lv respondsToSelector:@selector(setPasscode:)]) {
                [lv setPasscode:trimmed];
            } else if (ef && [ef respondsToSelector:@selector(setStringValue:)]) {
                [ef setStringValue:trimmed];
            }
            if ([lv respondsToSelector:@selector(notifyDelegateThatPasscodeDidChange)]) {
                [lv notifyDelegateThatPasscodeDidChange];
            }
        }
        [self syncFromHostLockViewAnimated:NO];
    } else {
        if ([lv respondsToSelector:@selector(notifyDelegateThatCancelButtonWasPressed)]) {
            [lv notifyDelegateThatCancelButtonWasPressed];
        } else if ([lv respondsToSelector:@selector(deviceLockEntryFieldDidCancelEntry:)]) {
            [lv deviceLockEntryFieldDidCancelEntry:[self entryFieldFromHost]];
        } else {
            id del = [lv respondsToSelector:@selector(delegate)] ? [lv delegate] : nil;
            if (del && [del respondsToSelector:@selector(deviceLockViewCancelButtonPressed:)]) {
                [(id<P18DeviceLockDelegateFallback>)del deviceLockViewCancelButtonPressed:lv];
            }
        }
    }
}

- (void)onEmergencyTapped {
    SBDeviceLockView *lv = self.hostLockView;
    if (!lv) return;
    if ([lv respondsToSelector:@selector(notifyDelegateThatEmergencyCallButtonWasPressed)]) {
        [lv notifyDelegateThatEmergencyCallButtonWasPressed];
    } else {
        id del = [lv respondsToSelector:@selector(delegate)] ? [lv delegate] : nil;
        if (del && [del respondsToSelector:@selector(deviceLockViewEmergencyCallButtonPressed:)]) {
            [(id<P18DeviceLockDelegateFallback>)del deviceLockViewEmergencyCallButtonPressed:lv];
        }
    }
}

@end

static char kP18OverlayAssocKey;
static BOOL gP18InLayout = NO;

static P18PasscodeOverlayView *P18OverlayForLockView(UIView *lv, BOOL createIfMissing) {
    if (!lv || !P18IsNumericPasscodeLockView(lv)) return nil;
    P18PasscodeOverlayView *ov = objc_getAssociatedObject(lv, &kP18OverlayAssocKey);
    if (!ov && createIfMissing) {
        ov = [[P18PasscodeOverlayView alloc] initWithHostLockView:(SBDeviceLockView *)lv];
        objc_setAssociatedObject(lv, &kP18OverlayAssocKey, ov, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [lv addSubview:ov];
    }
    return ov;
}

static void P18StyleStockSubviewsAndBringOverlayFront(UIView *lv) {
    if (gP18InLayout || !lv) return;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(lv, YES);
    if (!ov) return;
    gP18InLayout = YES;
    lv.clipsToBounds = NO;
    lv.backgroundColor = [UIColor clearColor];
    for (UIView *sub in lv.subviews) {
        if (sub != ov) {
            if (sub.alpha != 0.0f) sub.alpha = 0.0f;
            if (sub.userInteractionEnabled) sub.userInteractionEnabled = NO;
        }
    }
    if (!CGRectEqualToRect(ov.frame, lv.bounds)) {
        ov.frame = lv.bounds;
    }
    if (ov.alpha != 1.0f) ov.alpha = 1.0f;
    if (ov.hidden) ov.hidden = NO;
    if (lv.subviews.lastObject != ov) {
        [lv bringSubviewToFront:ov];
    }
    gP18InLayout = NO;
}

static void P18AttachAndActivateOverlayIfNeeded(UIView *lv) {
    if (!lv || !P18IsNumericPasscodeLockView(lv)) return;
    P18StyleStockSubviewsAndBringOverlayFront(lv);
    P18PasscodeOverlayView *ov = P18OverlayForLockView(lv, NO);
    if (ov) {
        [ov syncFromHostLockViewAnimated:NO];
        __weak P18PasscodeOverlayView *weakOv = ov;
        dispatch_async(dispatch_get_main_queue(), ^{
            P18PasscodeOverlayView *ss = weakOv;
            if (ss && ss.window) {
                [ss refreshWallpaperBlur];
            }
        });
    }
}

static void P18NotifyDismissedIfStillLocked(void) {
    Class acCls = NSClassFromString(@"SBAwayController");
    if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
        SBAwayController *ac = [acCls sharedAwayControllerIfExists];
        if (ac && [ac respondsToSelector:@selector(isLocked)] && [ac isLocked]) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"LM18PasscodeDismissedNotification" object:nil];
        }
    }
}

// Hook ONLY the single base class SBDeviceLockView (NEVER duplicate hooks on parent + subclass!)
%hook SBDeviceLockView

- (void)didMoveToWindow {
    %orig;
    if (!P18IsNumericPasscodeLockView(self)) return;
    if (self.window) {
        __weak UIView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIView *ss = weakSelf;
            if (ss && ss.window) {
                P18AttachAndActivateOverlayIfNeeded(ss);
            }
        });
    } else {
        P18NotifyDismissedIfStillLocked();
    }
}

- (void)setHidden:(BOOL)hidden {
    %orig;
    if (!P18IsNumericPasscodeLockView(self)) return;
    if (!hidden && self.window) {
        __weak UIView *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIView *ss = weakSelf;
            if (ss && ss.window && !ss.hidden) {
                P18AttachAndActivateOverlayIfNeeded(ss);
            }
        });
    } else if (hidden) {
        P18NotifyDismissedIfStillLocked();
    }
}

- (void)layoutSubviews {
    %orig;
    if (!P18IsNumericPasscodeLockView(self) || !self.window) return;
    P18StyleStockSubviewsAndBringOverlayFront(self);
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        [ov syncStatusTextsFromHost];
    }
}

- (void)setPasscode:(NSString *)passcode {
    %orig;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        [ov syncFromHostLockViewAnimated:NO];
    }
}

- (void)setShowsEmergencyCallButton:(BOOL)shows {
    %orig;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        ov.emergencyButton.hidden = !shows;
    }
}

- (void)setStatusTitle:(NSString *)title {
    %orig;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        [ov syncStatusTextsFromHost];
    }
}

- (void)setStatusSubtitle:(NSString *)subtitle {
    %orig;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        [ov syncStatusTextsFromHost];
    }
}

- (void)deviceLockEntryFieldTextDidChange:(id)field {
    %orig;
    P18PasscodeOverlayView *ov = P18OverlayForLockView(self, NO);
    if (ov) {
        [ov syncFromHostLockViewAnimated:NO];
    }
}

%end
