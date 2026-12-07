// Passcode18 module (integrated into LockMusic18 v2.3.0)
// Modern iOS 18 Blurred Circular Frosted-Glass Passcode Screen for iOS 6
// Target: iOS 6.0+ (armv7 / iPhone 4S & 5) | SpringBoard only | ARC | Zero Obj-C literals
// Drives native SBDeviceLockViewWithKeypad methods directly for 100% stock security & safety.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <Accelerate/Accelerate.h>
#import <AudioToolbox/AudioToolbox.h>
#import <objc/runtime.h>
#import <math.h>

// ============================================================================
// Private iOS 6 SpringBoard Declarations (guarded at runtime)
// ============================================================================
@interface P18SBUIController : NSObject
+ (id)sharedInstance;
- (UIView *)wallpaperView;
@end

@interface P18SBAwayView : UIView
- (UIView *)lockBar;
@end

@interface P18SBAwayController : NSObject
+ (id)sharedAwayControllerIfExists;
- (P18SBAwayView *)awayView;
- (BOOL)isLocked;
@end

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

@protocol P18DeviceLockDelegateFallback <NSObject>
@optional
- (void)deviceLockViewCancelButtonPressed:(id)view;
- (void)deviceLockViewEmergencyCallButtonPressed:(id)view;
- (void)deviceLockViewPasscodeEntered:(id)view;
@end

// ============================================================================
// Localization & Visual Helpers
// ============================================================================
static BOOL P18IsVietnamese(void) {
    static int cached = -1;
    if (cached == -1) {
        NSArray *langs = [NSLocale preferredLanguages];
        NSString *first = (langs.count > 0) ? [langs objectAtIndex:0] : @"en";
        cached = [first hasPrefix:@"vi"] ? 1 : 0;
    }
    return (cached == 1);
}

static NSString *P18DefaultTitleText(void) {
    return P18IsVietnamese() ? @"Nh\u1eadp m\u1eadt m\u00e3" : @"Enter Passcode";
}

static NSString *P18EmergencyText(void) {
    return P18IsVietnamese() ? @"Kh\u1ea9n c\u1ea5p" : @"Emergency";
}

static NSString *P18CancelText(void) {
    return P18IsVietnamese() ? @"H\u1ee7y" : @"Cancel";
}

static NSString *P18DeleteText(void) {
    return P18IsVietnamese() ? @"X\u00f3a" : @"Delete";
}

static UIImage *P18PadlockIconImage(void) {
    static UIImage *img = nil;
    if (img) return img;
    CGSize sz = CGSizeMake(16.0f, 20.0f);
    UIGraphicsBeginImageContextWithOptions(sz, NO, 0.0f);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor whiteColor] setFill];
    [[UIColor whiteColor] setStroke];

    // Rounded shackle arc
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

    // Lock body
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(2.5f, 8.8f, 11.0f, 9.2f) cornerRadius:2.2f] fill];

    img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

// ============================================================================
// Lush Dreamy Bokeh Lock Screen Wallpaper Blur (3-Pass vImage Box Convolve)
// Hides LockMusic18 clock/widgets/notifications & keypad so blur is pure wallpaper!
// ============================================================================
static UIImage *P18CaptureBlurredLockWallpaper(UIView *lockView) {
    UIView *sourceView = nil;
    NSMutableArray *hiddenViews = [NSMutableArray array];
    NSMutableArray *prevStates = [NSMutableArray array];

    Class acCls = NSClassFromString(@"SBAwayController");
    if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
        P18SBAwayController *ac = [acCls sharedAwayControllerIfExists];
        P18SBAwayView *av = (ac && [ac respondsToSelector:@selector(awayView)]) ? [ac awayView] : nil;
        if (av) {
            sourceView = av.window ? av.window : av;
            for (UIView *sub in av.subviews) {
                NSString *cls = NSStringFromClass([sub class]);
                BOOL isOverlay = (sub == lockView) ||
                    (cls && ([cls rangeOfString:@"LM18" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cls rangeOfString:@"DeviceLock" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cls rangeOfString:@"Passcode" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cls rangeOfString:@"Bulletin" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cls rangeOfString:@"AwayDate" options:NSCaseInsensitiveSearch].location != NSNotFound ||
                             [cls rangeOfString:@"LockBar" options:NSCaseInsensitiveSearch].location != NSNotFound));
                if (isOverlay && !sub.hidden) {
                    [hiddenViews addObject:sub];
                    [prevStates addObject:[NSNumber numberWithBool:sub.hidden]];
                    sub.hidden = YES;
                }
            }
        }
    }

    if (lockView && !lockView.hidden && ![hiddenViews containsObject:lockView]) {
        [hiddenViews addObject:lockView];
        [prevStates addObject:[NSNumber numberWithBool:lockView.hidden]];
        lockView.hidden = YES;
    }

    if (!sourceView && lockView && lockView.window) {
        sourceView = lockView.window;
    }
    if (!sourceView) {
        Class uiCls = NSClassFromString(@"SBUIController");
        if (uiCls && [uiCls respondsToSelector:@selector(sharedInstance)]) {
            P18SBUIController *uic = [uiCls sharedInstance];
            if (uic && [uic respondsToSelector:@selector(wallpaperView)]) {
                sourceView = [uic wallpaperView];
            }
        }
    }

    UIImage *result = nil;
    if (sourceView) {
        CGSize srcSize = sourceView.bounds.size;
        if (srcSize.width >= 100.0f && srcSize.height >= 100.0f) {
            size_t width = 64;
            size_t height = (size_t)MAX(64.0f, floorf((float)(64.0f * (srcSize.height / srcSize.width))));
            size_t bytesPerRow = width * 4;
            size_t bufSize = bytesPerRow * height;

            void *inBuf = calloc(1, bufSize);
            void *outBuf = malloc(bufSize);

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
                        uint32_t k = 19;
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
        }
    }

    for (NSUInteger i = 0; i < hiddenViews.count; i++) {
        UIView *v = [hiddenViews objectAtIndex:i];
        BOOL prev = [[prevStates objectAtIndex:i] boolValue];
        v.hidden = prev;
    }

    return result;
}

// ============================================================================
// Translucent Circular Frosted-Glass Keypad Button
// ============================================================================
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

// ============================================================================
// Modern iOS 18 Passcode Overlay View
// ============================================================================
@interface P18PasscodeOverlayView : UIView
@property (nonatomic, weak) SBDeviceLockViewWithKeypad *hostLockView;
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
- (id)initWithHostLockView:(SBDeviceLockViewWithKeypad *)lockView;
- (void)refreshWallpaperBlur;
- (void)syncFromHostLockViewAnimated:(BOOL)animated;
- (void)syncStatusTextsFromHost;
- (void)playWrongPasscodeShake;
@end

@implementation P18PasscodeOverlayView

- (id)initWithHostLockView:(SBDeviceLockViewWithKeypad *)lockView {
    self = [super initWithFrame:lockView.bounds];
    if (self) {
        self.hostLockView = lockView;
        self.backgroundColor = [UIColor clearColor];
        // Allow blurred backdrop to extend smoothly behind the transparent iOS 18 Status Bar!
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

        // Padlock icon
        self.padlockView = [[UIImageView alloc] initWithImage:P18PadlockIconImage()];
        self.padlockView.contentMode = UIViewContentModeCenter;
        self.padlockView.userInteractionEnabled = NO;
        [self addSubview:self.padlockView];

        // Title & Subtitle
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

        // 4 Circular Passcode Dots (iOS 6 numeric passcode = 4 digits)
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

        // 10 Circular Keypad Buttons (1..9, 0)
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

        // Bottom-left Emergency button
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

        // Bottom-right Cancel / Delete button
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

    // Top padlock + title + dots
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

    // Circular 3x3 + 0 Keypad Geometry (tuned for both 320x480 4S and 320x568 5)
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

    // Bottom Emergency & Cancel/Delete actions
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

    if (title.length == 0 ||
        [title isEqualToString:@"Nh\u1eadp M\u1eadt kh\u1ea9u"] ||
        [title isEqualToString:@"Enter Passcode"]) {
        self.titleLabel.text = P18DefaultTitleText();
    } else {
        self.titleLabel.text = title;
    }

    if (subtitle.length > 0) {
        self.subtitleLabel.text = subtitle;
        self.subtitleLabel.hidden = NO;
    } else {
        self.subtitleLabel.text = @"";
        self.subtitleLabel.hidden = YES;
    }
    [self setNeedsLayout];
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

#pragma mark - Keypad & Button Actions (Native iOS 6 Forwarding)

- (void)forwardDigitToHost:(NSString *)digit {
    SBDeviceLockViewWithKeypad *lv = self.hostLockView;
    if (!lv || digit.length == 0) return;

    NSString *before = [self currentHostPasscode];
    NSUInteger beforeLen = before.length;
    id keypad = [self keypadFromHost];
    SBDeviceLockEntryField *ef = [self entryFieldFromHost];

    if ([lv respondsToSelector:@selector(phonePad:appendString:)]) {
        [lv phonePad:keypad appendString:digit];
        if (beforeLen >= 3 || [self currentHostPasscode].length != beforeLen) {
            return;
        }
    }

    if (ef && [ef respondsToSelector:@selector(appendString:)]) {
        [ef appendString:digit];
        if (beforeLen >= 3 || [self currentHostPasscode].length != beforeLen) {
            return;
        }
    }

    NSString *next = [before stringByAppendingString:digit];
    if ([lv respondsToSelector:@selector(setPasscode:)]) {
        [lv setPasscode:next];
    } else if (ef && [ef respondsToSelector:@selector(setStringValue:)]) {
        [ef setStringValue:next];
    }
    if ([lv respondsToSelector:@selector(notifyDelegateThatPasscodeDidChange)]) {
        [lv notifyDelegateThatPasscodeDidChange];
    }
    if (next.length >= 4) {
        if ([lv respondsToSelector:@selector(notifyDelegateThatPasscodeWasEntered)]) {
            [lv notifyDelegateThatPasscodeWasEntered];
        } else if ([lv respondsToSelector:@selector(deviceLockEntryFieldDidAcceptEntry:)]) {
            [lv deviceLockEntryFieldDidAcceptEntry:ef];
        }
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
    SBDeviceLockViewWithKeypad *lv = self.hostLockView;
    if (!lv) return;

    if (self.displayedCount > 0 && !self.isSubmitting) {
        NSUInteger beforeLen = [self currentHostPasscode].length;
        id keypad = [self keypadFromHost];
        SBDeviceLockEntryField *ef = [self entryFieldFromHost];
        if ([lv respondsToSelector:@selector(phonePadDeleteLastCharacter:)]) {
            [lv phonePadDeleteLastCharacter:keypad];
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
        // Cancel -> dismiss passcode screen back to Lock Screen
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
    SBDeviceLockViewWithKeypad *lv = self.hostLockView;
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

// ============================================================================
// Associated Overlay Storage & Hooks on SBDeviceLockViewWithKeypad
// ============================================================================
static char kP18OverlayAssocKey;

static P18PasscodeOverlayView *P18OverlayForLockView(SBDeviceLockViewWithKeypad *lv, BOOL createIfMissing) {
    if (!lv) return nil;
    P18PasscodeOverlayView *ov = objc_getAssociatedObject(lv, &kP18OverlayAssocKey);
    if (!ov && createIfMissing) {
        ov = [[P18PasscodeOverlayView alloc] initWithHostLockView:lv];
        objc_setAssociatedObject(lv, &kP18OverlayAssocKey, ov, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [lv addSubview:ov];
    }
    return ov;
}

static void P18StyleStockSubviewsAndBringOverlayFront(SBDeviceLockViewWithKeypad *lv) {
    P18PasscodeOverlayView *ov = P18OverlayForLockView(lv, YES);
    if (!ov) return;
    lv.clipsToBounds = NO;
    lv.backgroundColor = [UIColor clearColor];
    for (UIView *sub in lv.subviews) {
        if (sub != ov) {
            sub.alpha = 0.0f;
            sub.userInteractionEnabled = NO;
        }
    }
    ov.frame = lv.bounds;
    ov.alpha = 1.0f;
    ov.hidden = NO;
    [lv bringSubviewToFront:ov];
}

%hook SBDeviceLockViewWithKeypad

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        P18PasscodeOverlayView *ov = P18OverlayForLockView(self, YES);
        P18StyleStockSubviewsAndBringOverlayFront(self);
        [ov refreshWallpaperBlur];
        [ov syncFromHostLockViewAnimated:NO];
    } else {
        // If passcode screen was dismissed while still locked, notify LockMusic18 to restore Lock Screen
        Class acCls = NSClassFromString(@"SBAwayController");
        if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
            P18SBAwayController *ac = [acCls sharedAwayControllerIfExists];
            if (ac && [ac respondsToSelector:@selector(isLocked)] && [ac isLocked]) {
                [[NSNotificationCenter defaultCenter] postNotificationName:@"LM18PasscodeDismissedNotification" object:nil];
            }
        }
    }
}

- (void)setHidden:(BOOL)hidden {
    %orig;
    if (!hidden && self.window) {
        P18PasscodeOverlayView *ov = P18OverlayForLockView(self, YES);
        P18StyleStockSubviewsAndBringOverlayFront(self);
        [ov refreshWallpaperBlur];
        [ov syncFromHostLockViewAnimated:NO];
    } else if (hidden) {
        Class acCls = NSClassFromString(@"SBAwayController");
        if (acCls && [acCls respondsToSelector:@selector(sharedAwayControllerIfExists)]) {
            P18SBAwayController *ac = [acCls sharedAwayControllerIfExists];
            if (ac && [ac respondsToSelector:@selector(isLocked)] && [ac isLocked]) {
                [[NSNotificationCenter defaultCenter] postNotificationName:@"LM18PasscodeDismissedNotification" object:nil];
            }
        }
    }
}

- (void)layoutSubviews {
    %orig;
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
