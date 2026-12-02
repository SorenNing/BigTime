//
//  AxsSupport.h
//  BigTime
//
//  Shared runtime helpers used across the whole tweak. Every declaration here
//  corresponds to a real routine recovered from the original binary; the
//  original addresses are noted so the two can be diffed.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <os/lock.h>

NS_ASSUME_NONNULL_BEGIN

/// Preference key for the master switch.                 (0x2cf78 "BigTime.Enabled")
extern NSString *const kAxsKeyEnabled;
/// Preference key for the lock-screen clock.             (0x2cf98 "BigTime.Clock.Enabled")
extern NSString *const kAxsKeyClockEnabled;

/// Darwin notification posted after any setting changes.
extern NSString *const kAxsPrefsChangedNotification;

/// Cached preference lookup (0x9438). Returns nil when the key was never read.
FOUNDATION_EXPORT id _Nullable AxsCachedValue(NSString *key);
/// Stores a value into the preference cache (0x9578 path).
FOUNDATION_EXPORT void AxsCacheValue(NSString *key, id _Nullable value);

/// Reads a BOOL from the preference domain, falling back to @c fallback (0x9514).
FOUNDATION_EXPORT BOOL AxsGetBool(NSString *key, BOOL fallback);
/// Reads a double from the preference domain (0x9578).
FOUNDATION_EXPORT double AxsGetDouble(NSString *key, double fallback);

/// The dictionary of registered defaults (0x207fc).
FOUNDATION_EXPORT NSDictionary *AxsDefaultValues(void);
/// The array of {key, default} entries backing the defaults (0x1f744).
FOUNDATION_EXPORT NSArray *AxsDefaultEntries(void);

/// Applies defaults + notifies observers when running inside Preferences (0x9f2c).
FOUNDATION_EXPORT void AxsApplyDefaultsIfNeeded(id _Nullable payload);

/// YES when the current process is Preferences.app.
FOUNDATION_EXPORT BOOL AxsIsPreferencesProcess(void);

/// Serial queue used for preference I/O (0x99dc).
FOUNDATION_EXPORT dispatch_queue_t AxsPrefsQueue(void);

/// Main-thread hop helper; runs immediately when already on the main thread (0xa440).
FOUNDATION_EXPORT void AxsRunOnMain(dispatch_block_t block);

/// YES when the OS version is at least the given major.minor (0xa25c).
FOUNDATION_EXPORT BOOL AxsIsOperatingSystemAtLeast(double version);

/// Reads a hex colour string from preferences, falling back to @c fallback (0x9678).
FOUNDATION_EXPORT NSString *AxsHexColorForKey(NSString *key, NSString *fallback);
/// Parses "#RRGGBB"/"#RRGGBBAA"/"#RGB" into a UIColor (0xfe1c).
FOUNDATION_EXPORT UIColor *AxsColorFromHexString(NSString *hex);

/// Retained singleton accessor used by every call site in the original (0x9710).
FOUNDATION_EXPORT id AxsSharedConfig(void);

/// Convenience: master clock switch, mirrors -[AxsConfig isEnabled].
static inline BOOL AxsClockSwitchOn(void) {
    return AxsGetBool(kAxsKeyEnabled, NO);
}

NS_ASSUME_NONNULL_END
