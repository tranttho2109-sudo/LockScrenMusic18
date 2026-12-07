// LockMusic18Prefs - Native iOS 6 Settings PreferenceBundle with Live Color Preview
// Target: iOS 6.0+ (armv7) | ARC | Zero Obj-C literals

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>

@interface PSSpecifier : NSObject
- (id)propertyForKey:(NSString *)key;
@end

@interface PSViewController : UIViewController
@end

@interface PSListController : PSViewController {
    NSArray *_specifiers;
}
- (NSArray *)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
- (id)readPreferenceValue:(PSSpecifier *)specifier;
- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier;
- (void)reloadSpecifiers;
- (UITableView *)table;
@end

static NSString *const kLM18PrefsPath = @"/var/mobile/Library/Preferences/com.solidglass.lockmusic18.plist";

static UIColor *LM18PrefsColorFromHex(NSString *hex) {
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
    return [UIColor colorWithRed:((CGFloat)((rgb >> 16) & 0xFF) / 255.0f)
                           green:((CGFloat)((rgb >> 8) & 0xFF) / 255.0f)
                            blue:((CGFloat)(rgb & 0xFF) / 255.0f)
                           alpha:1.0f];
}

static void LM18PrefsNotifySpringBoard(void) {
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         CFSTR("com.solidglass.lockmusic18/prefsChanged"),
                                         NULL,
                                         NULL,
                                         true);
}

@interface LM18RootListController : PSListController
@property (nonatomic, strong) UIView *previewHeader;
@property (nonatomic, strong) UILabel *previewDateLabel;
@property (nonatomic, strong) UILabel *previewTimeLabel;
@property (nonatomic, strong) UILabel *previewWidgetLabel;
- (void)updateLivePreview;
@end

@implementation LM18RootListController

- (NSArray *)specifiers {
    if (!_specifiers) {
        _specifiers = [self loadSpecifiersFromPlistName:@"Root" target:self];
    }
    return _specifiers;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setupPreviewHeader];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self setupPreviewHeader];
    [self updateLivePreview];
}

- (void)setupPreviewHeader {
    UITableView *tv = [self respondsToSelector:@selector(table)] ? [self table] : nil;
    if (!tv) return;
    if (!self.previewHeader) {
        CGFloat w = MAX(320.0f, self.view.bounds.size.width);
        UIView *wrap = [[UIView alloc] initWithFrame:CGRectMake(0.0f, 0.0f, w, 126.0f)];
        wrap.backgroundColor = [UIColor clearColor];

        UIView *card = [[UIView alloc] initWithFrame:CGRectMake(12.0f, 10.0f, w - 24.0f, 108.0f)];
        card.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        card.backgroundColor = [UIColor colorWithRed:0.13f green:0.15f blue:0.20f alpha:1.0f];
        card.layer.cornerRadius = 16.0f;
        card.layer.borderWidth = 0.5f;
        card.layer.borderColor = [UIColor colorWithWhite:1.0f alpha:0.22f].CGColor;
        [wrap addSubview:card];

        self.previewDateLabel = [[UILabel alloc] initWithFrame:CGRectMake(10.0f, 10.0f, card.bounds.size.width - 20.0f, 18.0f)];
        self.previewDateLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.previewDateLabel.backgroundColor = [UIColor clearColor];
        self.previewDateLabel.textAlignment = NSTextAlignmentCenter;
        self.previewDateLabel.font = [UIFont fontWithName:@"HelveticaNeue-Medium" size:13.0f];
        if (!self.previewDateLabel.font) self.previewDateLabel.font = [UIFont boldSystemFontOfSize:13.0f];
        self.previewDateLabel.text = @"Th\u1ee9 Hai, 7 th\u00e1ng 12";
        [card addSubview:self.previewDateLabel];

        self.previewTimeLabel = [[UILabel alloc] initWithFrame:CGRectMake(10.0f, 26.0f, card.bounds.size.width - 20.0f, 48.0f)];
        self.previewTimeLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.previewTimeLabel.backgroundColor = [UIColor clearColor];
        self.previewTimeLabel.textAlignment = NSTextAlignmentCenter;
        self.previewTimeLabel.font = [UIFont fontWithName:@"AvenirNext-DemiBold" size:44.0f];
        if (!self.previewTimeLabel.font) self.previewTimeLabel.font = [UIFont boldSystemFontOfSize:44.0f];
        self.previewTimeLabel.text = @"11:41";
        [card addSubview:self.previewTimeLabel];

        self.previewWidgetLabel = [[UILabel alloc] initWithFrame:CGRectMake(10.0f, 78.0f, card.bounds.size.width - 20.0f, 18.0f)];
        self.previewWidgetLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        self.previewWidgetLabel.backgroundColor = [UIColor clearColor];
        self.previewWidgetLabel.textAlignment = NSTextAlignmentCenter;
        self.previewWidgetLabel.font = [UIFont fontWithName:@"HelveticaNeue-Bold" size:12.5f];
        if (!self.previewWidgetLabel.font) self.previewWidgetLabel.font = [UIFont boldSystemFontOfSize:12.5f];
        self.previewWidgetLabel.text = @"79%   \u2022   T2   \u2022   28\u00b0";
        [card addSubview:self.previewWidgetLabel];

        self.previewHeader = wrap;
    }
    if (tv.tableHeaderView != self.previewHeader) {
        tv.tableHeaderView = self.previewHeader;
    }
}

- (NSMutableDictionary *)loadPrefsDict {
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:kLM18PrefsPath];
    return d ? [d mutableCopy] : [NSMutableDictionary dictionary];
}

- (void)updateLivePreview {
    NSDictionary *prefs = [self loadPrefsDict];

    NSString *clkPreset = [prefs objectForKey:@"clockColorPreset"];
    NSString *clkHex = [prefs objectForKey:@"clockCustomHex"];
    UIColor *clkColor = nil;
    if ([clkPreset isKindOfClass:[NSString class]] && [clkPreset isEqualToString:@"custom"]) {
        clkColor = LM18PrefsColorFromHex(clkHex);
    } else if ([clkPreset isKindOfClass:[NSString class]] && clkPreset.length > 0) {
        clkColor = LM18PrefsColorFromHex(clkPreset);
    }
    if (!clkColor) clkColor = [UIColor whiteColor];

    id alphaObj = [prefs objectForKey:@"clockAlpha"];
    CGFloat alpha = [alphaObj isKindOfClass:[NSNumber class]] ? [(NSNumber *)alphaObj floatValue] : 0.97f;
    alpha = MAX(0.50f, MIN(1.0f, alpha));

    NSString *widPreset = [prefs objectForKey:@"widgetColorPreset"];
    NSString *widHex = [prefs objectForKey:@"widgetCustomHex"];
    UIColor *widColor = nil;
    if (![widPreset isKindOfClass:[NSString class]] || widPreset.length == 0 || [widPreset isEqualToString:@"sync"]) {
        widColor = clkColor;
    } else if ([widPreset isEqualToString:@"custom"]) {
        widColor = LM18PrefsColorFromHex(widHex);
    } else {
        widColor = LM18PrefsColorFromHex(widPreset);
    }
    if (!widColor) widColor = clkColor;

    self.previewDateLabel.textColor = [clkColor colorWithAlphaComponent:alpha * 0.96f];
    self.previewTimeLabel.textColor = [clkColor colorWithAlphaComponent:alpha];
    self.previewWidgetLabel.textColor = widColor;
}

- (id)readPreferenceValue:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (key.length > 0) {
        NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:kLM18PrefsPath];
        id val = [prefs objectForKey:key];
        if (val != nil) return val;
    }
    return [specifier propertyForKey:@"default"];
}

- (void)setPreferenceValue:(id)value specifier:(PSSpecifier *)specifier {
    NSString *key = [specifier propertyForKey:@"key"];
    if (key.length > 0) {
        NSMutableDictionary *prefs = [self loadPrefsDict];
        if (value) {
            [prefs setObject:value forKey:key];
        } else {
            [prefs removeObjectForKey:key];
        }
        [prefs writeToFile:kLM18PrefsPath atomically:YES];
    }
    [self updateLivePreview];
    LM18PrefsNotifySpringBoard();
}

- (void)resetDefaults {
    NSMutableDictionary *prefs = [NSMutableDictionary dictionary];
    [prefs setObject:@"#FFFFFF" forKey:@"clockColorPreset"];
    [prefs setObject:@"#FFFFFF" forKey:@"clockCustomHex"];
    [prefs setObject:[NSNumber numberWithFloat:0.97f] forKey:@"clockAlpha"];
    [prefs setObject:@"sync" forKey:@"widgetColorPreset"];
    [prefs setObject:@"#FFFFFF" forKey:@"widgetCustomHex"];
    [prefs writeToFile:kLM18PrefsPath atomically:YES];

    [self reloadSpecifiers];
    [self updateLivePreview];
    LM18PrefsNotifySpringBoard();
}

@end
