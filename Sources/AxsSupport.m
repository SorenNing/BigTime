//
//  AxsSupport.m
//  BigTime
//
//  Recovered runtime helpers. Each function is annotated with the original
//  virtual address so behaviour can be diffed against reference/binaries.
//

#import "AxsSupport.h"
#import "AxsConfig.h"
#import <objc/message.h>

NSString *const kAxsKeyEnabled = @"BigTime.Enabled";
NSString *const kAxsKeyClockEnabled = @"BigTime.Clock.Enabled";
NSString *const kAxsPrefsChangedNotification = @"com.axs.bigtime/prefsChanged";

static NSMutableDictionary *gCache = nil;      // 0x32730 region
static os_unfair_lock gCacheLock = OS_UNFAIR_LOCK_INIT;   // 0x32720
static dispatch_once_t gCacheOnce;             // 0x32738

#pragma mark - Defaults table  (recovered from 0x1f798)

NSArray *AxsDefaultEntries(void) {
    static NSArray *entries = nil;
    static dispatch_once_t once;               // 0x32750 -> 0x32758
    dispatch_once(&once, ^{
        entries = @[
          @{@"key": @"BigTime.Enabled", @"default": @NO},
          @{@"key": @"BigTime.Clock.HideStockTime", @"default": @YES},
          @{@"key": @"BigTime.Clock.FPS", @"default": @30.0, @"min": @10.0, @"max": @120.0},
          @{@"key": @"BigTime.Clock.VerticalOffset", @"default": @25.0, @"min": @0.0, @"max": @120.0},
          @{@"key": @"BigTime.Clock.DateVerticalOffset", @"default": @9.0, @"min": @0.0, @"max": @10.0},
          @{@"key": @"BigTime.Clock.Enabled", @"default": @YES},
          @{@"key": @"BigTime.Clock.BezelWidth", @"default": @24.0, @"min": @0.0, @"max": @50.0},
          @{@"key": @"BigTime.Clock.Blur", @"default": @5.0, @"min": @0.0, @"max": @50.0},
          @{@"key": @"BigTime.Clock.LightTintAlpha", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.DarkTintAlpha", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.GlassThickness", @"default": @200.0, @"min": @0.0, @"max": @200.0},
          @{@"key": @"BigTime.Clock.RefractiveIndex", @"default": @5.0, @"min": @1.0, @"max": @5.0},
          @{@"key": @"BigTime.Clock.RefractionScale", @"default": @5.0, @"min": @0.0, @"max": @5.0},
          @{@"key": @"BigTime.Clock.TintOverrideMode",
            @"default": @"system",
            @"values": @[@"system", @"light", @"dark"]},
          @{@"key": @"BigTime.Clock.VariableFont.Enabled", @"default": @YES},
          @{@"key": @"BigTime.Clock.LegacyFontStyle",
            @"default": @"current",
            @"values": @[@"current", @"_UIAnimatingLabel"]},
          @{@"key": @"BigTime.Clock.VariableFont.Weight", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.VariableFont.SizeScale", @"default": @1.25, @"min": @1.0, @"max": @4.0},
          @{@"key": @"BigTime.Clock.VariableFont.Width", @"default": @100.0, @"min": @100.0, @"max": @100.0},
          @{@"key": @"BigTime.Clock.VariableFont.Height", @"default": @240.0, @"min": @100.0, @"max": @240.0},
          @{@"key": @"BigTime.Clock.VariableFont.Softness", @"default": @0.0, @"min": @0.0, @"max": @30.0},
          @{@"key": @"BigTime.Clock.LegacyFontWeight", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.LegacySizeBoost", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.LegacyEmbolden", @"default": @0.0, @"min": @0.0, @"max": @1.0},
          @{@"key": @"BigTime.Clock.Gradient.Enabled", @"default": @YES},
          @{@"key": @"BigTime.Clock.Gradient.DateEnabled", @"default": @NO},
          @{@"key": @"BigTime.Clock.Gradient.Random", @"default": @NO},
          @{@"key": @"BigTime.Clock.Gradient.Outline", @"default": @NO},
          @{@"key": @"BigTime.Clock.Gradient.Outline.InnerWidth", @"default": @1.0, @"min": @0.0, @"max": @6.0},
          @{@"key": @"BigTime.Clock.Gradient.Outline.OuterWidth", @"default": @1.5, @"min": @0.0, @"max": @6.0},
        ];
    });
    return entries;
}

/// 0x2068c - finds the {key, default, min, max} entry for a key.
static NSDictionary *AxsDefaultEntryForKey(NSString *key) {
    for (NSDictionary *entry in AxsDefaultEntries()) {
        if ([entry[@"key"] isEqual:key]) {
            return entry;
        }
    }
    return nil;
}

NSDictionary *AxsDefaultValues(void) {
    NSMutableDictionary *values = [NSMutableDictionary dictionary];
    for (NSDictionary *entry in AxsDefaultEntries()) {
        id key = entry[@"key"];
        id def = entry[@"default"];
        if (key && def) {
            values[key] = def;
        }
    }
    return values;
}

#pragma mark - Cache  (0x9438 / 0x9578 write path)

static void AxsEnsureCache(void) {
    dispatch_once(&gCacheOnce, ^{
        gCache = [NSMutableDictionary dictionary];
        gCacheLock = OS_UNFAIR_LOCK_INIT;
    });
}

id AxsCachedValue(NSString *key) {
    AxsEnsureCache();
    os_unfair_lock_lock(&gCacheLock);
    id value = gCache[key];
    os_unfair_lock_unlock(&gCacheLock);
    return value;
}

void AxsCacheValue(NSString *key, id value) {
    if (!key) return;
    AxsEnsureCache();
    os_unfair_lock_lock(&gCacheLock);
    if (value) {
        gCache[key] = value;
    } else {
        [gCache removeObjectForKey:key];
    }
    os_unfair_lock_unlock(&gCacheLock);
}

#pragma mark - Typed readers

BOOL AxsGetBool(NSString *key, BOOL fallback) {
    id cached = AxsCachedValue(key);
    BOOL result = fallback;
    if ([cached isKindOfClass:[NSNumber class]]) {
        result = [cached boolValue];
    }
    return result;
}

/// 0x209a8 - clamps a default against the entry's min/max.
static double AxsClampedDefault(NSDictionary *entry) {
    double value = [entry[@"default"] doubleValue];
    NSNumber *minValue = entry[@"min"];
    if (minValue) {
        double lo = [minValue doubleValue];
        if (value < lo) value = lo;
    }
    NSNumber *maxValue = entry[@"max"];
    if (maxValue) {
        double hi = [maxValue doubleValue];
        if (value > hi) value = hi;
    }
    return value;
}

double AxsGetDouble(NSString *key, double fallback) {
    id cached = AxsCachedValue(key);
    if (cached) {
        return [cached doubleValue];
    }
    NSDictionary *entry = AxsDefaultEntryForKey(key);
    double result = fallback;
    id def = entry[@"default"];
    if ([def isKindOfClass:[NSNumber class]]) {
        result = AxsClampedDefault(entry);
    }
    AxsCacheValue(key, @(result));
    return result;
}

#pragma mark - Process / queue helpers

BOOL AxsIsPreferencesProcess(void) {
    static BOOL isPrefs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier];
        isPrefs = [bundleID isEqualToString:@"com.apple.Preferences"];
    });
    return isPrefs;
}

static dispatch_queue_t gPrefsQueue = nil;      // 0x32760
static dispatch_once_t gPrefsQueueOnce;

dispatch_queue_t AxsPrefsQueue(void) {
    dispatch_once(&gPrefsQueueOnce, ^{
        gPrefsQueue = dispatch_queue_create("com.axs.bigtime.prefs",
                                            DISPATCH_QUEUE_SERIAL);
    });
    return gPrefsQueue;
}

void AxsRunOnMain(dispatch_block_t block) {
    if (!block) return;
    if ([NSThread isMainThread]) {
        block();
    } else {
        dispatch_async(dispatch_get_main_queue(), block);
    }
}

BOOL AxsIsOperatingSystemAtLeast(double version) {
    NSOperatingSystemVersion v;
    v.majorVersion = (NSInteger)version;
    v.minorVersion = (NSInteger)((version - v.majorVersion) * 100.0);
    v.patchVersion = 0;
    return [[NSProcessInfo processInfo] isOperatingSystemAtLeastVersion:v];
}

/// 0x9f2c - in Preferences the change is pushed to the running clock on its queue.
void AxsApplyDefaultsIfNeeded(id payload) {
    if (!AxsIsPreferencesProcess()) {
        return;
    }
    dispatch_async(AxsPrefsQueue(), ^{
        if ([payload respondsToSelector:NSSelectorFromString(@"updateSpecular")]) {
            ((void (*)(id, SEL))objc_msgSend)(payload, NSSelectorFromString(@"updateSpecular"));
        }
    });
}

NSString *AxsHexColorForKey(NSString *key, NSString *fallback) {
    id cached = AxsCachedValue(key);
    if ([cached isKindOfClass:[NSString class]] && [(NSString *)cached length] > 0) {
        return cached;
    }
    return fallback;
}

UIColor *AxsColorFromHexString(NSString *hex) {
    if (![hex isKindOfClass:[NSString class]]) {
        return nil;
    }
    NSString *trimmed = [hex stringByTrimmingCharactersInSet:
                         [NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (![trimmed hasPrefix:@"#"]) {
        // Named colours fall back to a lookup so "system" style values still work.
        if ([trimmed isEqualToString:@"system"]) return nil;
        return nil;
    }
    NSString *digits = [trimmed substringFromIndex:1];
    NSCharacterSet *valid = [NSCharacterSet characterSetWithCharactersInString:
                             @"0123456789abcdefABCDEF"];
    if ([[valid invertedSet] characterIsMember:0] == NO) { /* keep going */ }
    if ([digits rangeOfCharacterFromSet:[valid invertedSet]].location != NSNotFound) {
        return nil;
    }
    unsigned long long value = 0;
    if (![[NSScanner scannerWithString:digits] scanHexLongLong:&value]) {
        return nil;
    }
    CGFloat r, g, b, a = 1.0;
    switch (digits.length) {
        case 3: {
            int v = (int)value;
            r = ((v >> 8) & 0xF) / 15.0;
            g = ((v >> 4) & 0xF) / 15.0;
            b = (v & 0xF) / 15.0;
            break;
        }
        case 6:
            r = ((value >> 16) & 0xFF) / 255.0;
            g = ((value >> 8) & 0xFF) / 255.0;
            b = (value & 0xFF) / 255.0;
            break;
        case 8:
            r = ((value >> 24) & 0xFF) / 255.0;
            g = ((value >> 16) & 0xFF) / 255.0;
            b = ((value >> 8) & 0xFF) / 255.0;
            a = (value & 0xFF) / 255.0;
            break;
        default:
            return nil;
    }
    return [UIColor colorWithRed:r green:g blue:b alpha:a];
}

id AxsSharedConfig(void) {
    return [NSClassFromString(@"AxsConfig") performSelector:@selector(shared)];
}
